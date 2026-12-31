import AppKit
import ServiceManagement

final class Reminder: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    enum Mode { case ready, running, paused, finished }

    private let plan: Plan
    private let isSmokeTest: Bool
    private var smokeTestSuiteName: String?
    private var prefs: PreferencesStore
    private let guideController: GuideWindowController

    private var mode: Mode = .ready
    private var routineIndex = 0
    private var routine: Routine { plan.routines[routineIndex] }
    private var languageSetting: LanguageSetting = .system
    private var resolvedLanguage: ResolvedLanguage { ResolvedLanguage.resolve(languageSetting) }
    private var l10n: L10n { L10n(lang: resolvedLanguage) }

    // Reminder card UI
    private var panel: NSPanel!
    private var badge: NSTextField!
    private var headline: NSTextField!
    private var clock: NSTextField!
    private var phase: NSTextField!
    private var footer: NSTextField!
    private var safetyLabel: NSTextField!
    private var progress: NSProgressIndicator!
    private var primaryButton: NSButton!
    private var secondaryButton: NSButton!
    private var snoozePopup: NSPopUpButton!
    private var stopButton: NSButton!
    private var scroll: NSScrollView!
    private var stepRows: [StepRowView] = []

    // Break countdown state
    private var timer: Timer?
    private var startedAt: Date?
    private var accumulated: TimeInterval = 0
    private var shownStep: Int?
    private var hasCard = false

    // Schedule & sleep state
    private var scheduleTimer: Timer?
    private var uiRefreshTimer: Timer?
    private var schedule = ReminderSchedule(paused: false, next: Date())
    private var lastAwayAt: Date?
    private var showMenuCountdown = false

    // Status bar & menu items
    private var statusItem: NSStatusItem!
    private var nextMenuItem: NSMenuItem!
    private var controlsMenuItem: NSMenuItem!
    private var restartMenuItem: NSMenuItem!
    private var pauseMenuItem: NSMenuItem!
    private var delayRootMenuItem: NSMenuItem!
    private var delayMenuItems: [NSMenuItem] = []
    private var remindNowMenuItem: NSMenuItem!
    private var reopenMenuItem: NSMenuItem!
    private var intervalRootMenuItem: NSMenuItem!
    private var intervalMenuItems: [NSMenuItem] = []
    private var countdownMenuItem: NSMenuItem!
    private var languageRootMenuItem: NSMenuItem!
    private var languageMenuItems: [LanguageSetting: NSMenuItem] = [:]
    private var guideMenuItem: NSMenuItem!
    private var loginMenuItem: NSMenuItem!
    private var quitMenuItem: NSMenuItem!

    // Control panel UI
    private var controls: NSPanel?
    private var controlsHeading: NSTextField?
    private var controlsStatus: NSTextField?
    private var controlsRestartButton: NSButton?
    private var controlsPauseButton: NSButton?
    private var controlsNowButton: NSButton?
    private var controlsDelayButton: NSButton?
    private var controlsIntervalLabel: NSTextField?
    private var controlsIntervalPopup: NSPopUpButton?
    private var controlsLanguageLabel: NSTextField?
    private var controlsLanguagePopup: NSPopUpButton?
    private var controlsCountdownCheckbox: NSButton?
    private var controlsLoginCheckbox: NSButton?
    private var controlsGuideButton: NSButton?
    private var controlsHint: NSTextField?

    private let clockFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    init(plan: Plan, isSmokeTest: Bool) {
        self.plan = plan
        self.isSmokeTest = isSmokeTest
        if isSmokeTest {
            let suite = "org.movebreak.smoketest.\(UUID().uuidString)"
            self.smokeTestSuiteName = suite
            self.prefs = PreferencesStore(defaults: UserDefaults(suiteName: suite) ?? .standard)
        } else {
            self.prefs = PreferencesStore(defaults: .standard)
        }
        self.guideController = GuideWindowController(plan: plan)
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        languageSetting = prefs.languageSetting
        showMenuCountdown = prefs.showMenuCountdown
        routineIndex = prefs.nextRoutineIndex(count: plan.routines.count)

        buildCardPanel()
        installMenu()

        if isSmokeTest {
            runSmokeChecks()
            return
        }

        schedule = prefs.loadSchedule(at: Date())
        saveSchedule()
        armSchedule()
        updateUIRefreshTimer()

        let wsCenter = NSWorkspace.shared.notificationCenter
        wsCenter.addObserver(self, selector: #selector(wentAway),
                             name: NSWorkspace.willSleepNotification, object: nil)
        wsCenter.addObserver(self, selector: #selector(wentAway),
                             name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        wsCenter.addObserver(self, selector: #selector(woke),
                             name: NSWorkspace.didWakeNotification, object: nil)
        wsCenter.addObserver(self, selector: #selector(woke),
                             name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showControls()
        return false
    }

    func windowWillClose(_ notification: Notification) {
        if let closed = notification.object as? NSWindow, closed == controls {
            updateUIRefreshTimer()
        }
    }

    // MARK: - Smoke Test

    private func runSmokeChecks() {
        schedule = ReminderSchedule(paused: false, next: Date().addingTimeInterval(3600), intervalMinutes: 60)
        for lang in [LanguageSetting.english, LanguageSetting.simplifiedChinese] {
            languageSetting = lang
            applyLanguage()
            panel.contentView?.layoutSubtreeIfNeeded()
            ensureControlsPanel()
            updateControlsContent()
            controls?.contentView?.layoutSubtreeIfNeeded()
            guideController.prepareOffscreen(language: resolvedLanguage)
        }
        if let suite = smokeTestSuiteName {
            UserDefaults.standard.removePersistentDomain(forName: suite)
        }
        print("PASS: initialized native menu, bilingual card, control panel, and guide window off-screen")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { NSApp.terminate(nil) }
    }

    // MARK: - Reminder Card Construction

    private func buildCardPanel() {
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 720, height: 740),
            styleMask: [.titled, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.isReleasedWhenClosed = false
        panel.isMovableByWindowBackground = true

        let root = ThemedSurfaceView(fillColor: Theme.panelBackground, strokeColor: nil, cornerRadius: 0)
        root.frame = panel.contentLayoutRect
        root.autoresizingMask = [.width, .height]
        panel.contentView = root

        badge = makeLabel("", size: 14, weight: .semibold, color: Theme.accentText, alignment: .center)
        headline = makeLabel("", size: 28, weight: .bold, color: Theme.primaryText, alignment: .center)

        clock = makeLabel("10:00", size: 34, weight: .semibold, color: Theme.primaryText, alignment: .center)
        clock.font = .monospacedDigitSystemFont(ofSize: 34, weight: .semibold)

        phase = makeLabel("", size: 14, weight: .medium, color: Theme.secondaryText, alignment: .center)

        progress = NSProgressIndicator()
        progress.translatesAutoresizingMaskIntoConstraints = false
        progress.isIndeterminate = false
        progress.minValue = 0
        progress.maxValue = Double(routine.duration)

        scroll = NSScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false

        footer = makeLabel("", size: 12.5, weight: .regular, color: Theme.secondaryText, alignment: .center)

        primaryButton = makeActionButton("", action: #selector(primaryAction), emphasized: true)
        secondaryButton = makeActionButton("", action: #selector(secondaryAction))

        snoozePopup = NSPopUpButton(frame: .zero, pullsDown: true)
        snoozePopup.translatesAutoresizingMaskIntoConstraints = false
        snoozePopup.controlSize = .large
        snoozePopup.font = .systemFont(ofSize: 14, weight: .semibold)

        stopButton = makeActionButton("", action: #selector(stopAction))

        let buttonRow = NSStackView(views: [primaryButton, secondaryButton, snoozePopup, stopButton])
        buttonRow.orientation = .horizontal
        buttonRow.alignment = .centerY
        buttonRow.spacing = 10
        buttonRow.translatesAutoresizingMaskIntoConstraints = false

        safetyLabel = makeLabel("", size: 12, weight: .regular, color: Theme.secondaryText, alignment: .center)

        for sub in [badge!, headline!, clock!, phase!, progress!, scroll!, footer!, buttonRow, safetyLabel!] as [NSView] {
            root.addSubview(sub)
        }

        NSLayoutConstraint.activate([
            badge.topAnchor.constraint(equalTo: root.topAnchor, constant: 18),
            badge.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 24),
            badge.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -24),

            headline.topAnchor.constraint(equalTo: badge.bottomAnchor, constant: 4),
            headline.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 24),
            headline.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -24),

            clock.topAnchor.constraint(equalTo: headline.bottomAnchor, constant: 4),
            clock.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 24),
            clock.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -24),

            phase.topAnchor.constraint(equalTo: clock.bottomAnchor, constant: 2),
            phase.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 24),
            phase.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -24),

            progress.topAnchor.constraint(equalTo: phase.bottomAnchor, constant: 10),
            progress.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 28),
            progress.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -28),

            scroll.topAnchor.constraint(equalTo: progress.bottomAnchor, constant: 12),
            scroll.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 22),
            scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -22),

            footer.topAnchor.constraint(equalTo: scroll.bottomAnchor, constant: 10),
            footer.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 24),
            footer.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -24),

            buttonRow.topAnchor.constraint(equalTo: footer.bottomAnchor, constant: 12),
            buttonRow.centerXAnchor.constraint(equalTo: root.centerXAnchor),
            buttonRow.leadingAnchor.constraint(greaterThanOrEqualTo: root.leadingAnchor, constant: 20),
            buttonRow.trailingAnchor.constraint(lessThanOrEqualTo: root.trailingAnchor, constant: -20),

            safetyLabel.topAnchor.constraint(equalTo: buttonRow.bottomAnchor, constant: 10),
            safetyLabel.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 24),
            safetyLabel.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -24),
            safetyLabel.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -14),
        ])

        renderCardTextsAndSteps()
    }

    private func makeActionButton(_ title: String, action: Selector, emphasized: Bool = false) -> NSButton {
        let button = NSButton(title: title, target: self, action: action)
        button.bezelStyle = .rounded
        button.controlSize = .large
        button.font = .systemFont(ofSize: 14, weight: .semibold)
        button.translatesAutoresizingMaskIntoConstraints = false
        if emphasized {
            button.keyEquivalent = "\r"
        }
        return button
    }

    private func rebuildSnoozePopup() {
        let text = l10n
        snoozePopup.removeAllItems()
        snoozePopup.addItem(withTitle: text.cardSnoozeButton)
        for minutes in ReminderSchedule.snoozeOptions {
            let item = NSMenuItem(
                title: text.cardSnoozeOption(minutes: minutes),
                action: #selector(snoozeFromCard(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.tag = minutes
            snoozePopup.menu?.addItem(item)
        }
    }

    private func renderCardTextsAndSteps() {
        let text = l10n
        let lang = resolvedLanguage

        panel.title = text.cardWindowTitle
        badge.stringValue = text.cardBadge(index: routineIndex, total: plan.routines.count)
        safetyLabel.stringValue = text.cardSafety
        progress.maxValue = Double(routine.duration)
        rebuildSnoozePopup()

        let document = FlippedView()
        document.translatesAutoresizingMaskIntoConstraints = false

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        document.addSubview(stack)

        stepRows.removeAll()
        var elapsed = 0
        for step in routine.steps {
            let rowTitle = "\(formatClock(elapsed))–\(formatClock(elapsed + step.seconds))  \(step.title.text(for: lang))"
            let row = StepRowView(title: rowTitle, instruction: step.instruction.text(for: lang))
            stack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
            stepRows.append(row)
            elapsed += step.seconds
        }

        scroll.documentView = document

        NSLayoutConstraint.activate([
            document.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            document.trailingAnchor.constraint(equalTo: scroll.contentView.trailingAnchor),
            document.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor),

            stack.topAnchor.constraint(equalTo: document.topAnchor, constant: 2),
            stack.leadingAnchor.constraint(equalTo: document.leadingAnchor, constant: 2),
            stack.trailingAnchor.constraint(equalTo: document.trailingAnchor, constant: -2),
            stack.bottomAnchor.constraint(equalTo: document.bottomAnchor, constant: -4),
        ])
        document.layoutSubtreeIfNeeded()
        scroll.contentView.scroll(to: .zero)
        scroll.reflectScrolledClipView(scroll.contentView)

        syncCardStateForMode()
    }

    private func syncCardStateForMode() {
        let text = l10n
        let lang = resolvedLanguage

        switch mode {
        case .ready:
            headline.stringValue = routine.title.text(for: lang)
            clock.stringValue = formatClock(routine.duration)
            progress.doubleValue = 0
            phase.stringValue = text.cardReadyPhase
            footer.stringValue = text.cardFooterSummary
            primaryButton.title = text.cardStartButton
            secondaryButton.title = text.cardSwitchButton
            secondaryButton.isHidden = false
            snoozePopup.isHidden = false
            stopButton.title = text.cardSkipButton
            stopButton.isHidden = false
            shownStep = nil
            for row in stepRows { row.isActive = false }

        case .running:
            headline.stringValue = routine.title.text(for: lang)
            footer.stringValue = text.cardFooterSummary
            primaryButton.title = text.cardPauseButton
            secondaryButton.title = text.cardHideButton
            secondaryButton.isHidden = false
            snoozePopup.isHidden = true
            stopButton.title = text.cardStopButton
            stopButton.isHidden = false
            shownStep = nil
            tick()

        case .paused:
            let elapsed = min(routine.duration, max(0, Int(accumulated)))
            headline.stringValue = routine.title.text(for: lang)
            clock.stringValue = formatClock(routine.duration - elapsed)
            progress.doubleValue = Double(elapsed)
            phase.stringValue = text.cardPausedPhase
            footer.stringValue = text.cardFooterSummary
            primaryButton.title = text.cardResumeButton
            secondaryButton.title = text.cardHideButton
            secondaryButton.isHidden = false
            snoozePopup.isHidden = true
            stopButton.title = text.cardStopButton
            stopButton.isHidden = false
            let active = routine.stepIndex(at: elapsed)
            shownStep = active
            for (i, row) in stepRows.enumerated() {
                row.isActive = (i == active)
            }

        case .finished:
            let nextIdx = (routineIndex + 1) % plan.routines.count
            let nextTitle = plan.routines[nextIdx].title.text(for: lang)
            headline.stringValue = text.cardFinishedHeadline
            phase.stringValue = text.cardFinishedPhase
            clock.stringValue = text.cardFinishedClock(durationMinutes: max(1, routine.duration / 60))
            progress.doubleValue = Double(routine.duration)
            footer.stringValue = text.cardFinishedFooter(nextTitle: nextTitle, intervalMinutes: schedule.intervalMinutes)
            primaryButton.title = text.cardDoneButton
            secondaryButton.isHidden = true
            snoozePopup.isHidden = true
            stopButton.isHidden = true
            for row in stepRows { row.isActive = false }
        }
    }

    // MARK: - Menu Bar

    private func installMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(systemSymbolName: "figure.walk", accessibilityDescription: l10n.statusAccessibility)
        statusItem.button?.imagePosition = .imageLeading

        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self

        nextMenuItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        nextMenuItem.isEnabled = false
        menu.addItem(nextMenuItem)
        menu.addItem(.separator())

        controlsMenuItem = makeMenuItem(action: #selector(showControls))
        menu.addItem(controlsMenuItem)

        restartMenuItem = makeMenuItem(action: #selector(restartInterval))
        menu.addItem(restartMenuItem)

        pauseMenuItem = makeMenuItem(action: #selector(toggleReminders))
        menu.addItem(pauseMenuItem)

        delayRootMenuItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        let delaySubmenu = NSMenu()
        delayMenuItems = ReminderSchedule.delayOptions.map { minutes in
            let item = NSMenuItem(title: "", action: #selector(delayFromMenu(_:)), keyEquivalent: "")
            item.target = self
            item.tag = minutes
            delaySubmenu.addItem(item)
            return item
        }
        delayRootMenuItem.submenu = delaySubmenu
        menu.addItem(delayRootMenuItem)

        remindNowMenuItem = makeMenuItem(action: #selector(remindNow))
        menu.addItem(remindNowMenuItem)

        reopenMenuItem = makeMenuItem(action: #selector(reopenCard))
        menu.addItem(reopenMenuItem)

        menu.addItem(.separator())

        intervalRootMenuItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        let intervalSubmenu = NSMenu()
        intervalMenuItems = ReminderSchedule.presetIntervals.map { minutes in
            let item = NSMenuItem(title: "", action: #selector(selectIntervalFromMenu(_:)), keyEquivalent: "")
            item.target = self
            item.tag = minutes
            intervalSubmenu.addItem(item)
            return item
        }
        intervalRootMenuItem.submenu = intervalSubmenu
        menu.addItem(intervalRootMenuItem)

        countdownMenuItem = makeMenuItem(action: #selector(toggleShowCountdown))
        menu.addItem(countdownMenuItem)

        languageRootMenuItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        let langSubmenu = NSMenu()
        for setting in LanguageSetting.allCases {
            let item = NSMenuItem(title: "", action: #selector(selectLanguageFromMenu(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = setting.rawValue
            langSubmenu.addItem(item)
            languageMenuItems[setting] = item
        }
        languageRootMenuItem.submenu = langSubmenu
        menu.addItem(languageRootMenuItem)

        menu.addItem(.separator())

        guideMenuItem = makeMenuItem(action: #selector(openGuide))
        menu.addItem(guideMenuItem)

        loginMenuItem = makeMenuItem(action: #selector(toggleLogin))
        menu.addItem(loginMenuItem)

        quitMenuItem = makeMenuItem(action: #selector(quitApp))
        menu.addItem(quitMenuItem)

        statusItem.menu = menu
        updateMenuAndStatusBar()
    }

    private func makeMenuItem(action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: "", action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    func menuWillOpen(_ menu: NSMenu) {
        updateMenuAndStatusBar()
    }

    private func activeBreakRemainingSeconds() -> Int? {
        guard hasCard else { return nil }
        switch mode {
        case .running:
            guard let startedAt = startedAt else { return nil }
            let elapsed = min(routine.duration, max(0, Int(accumulated + Date().timeIntervalSince(startedAt))))
            return max(0, routine.duration - elapsed)
        case .paused:
            let elapsed = min(routine.duration, max(0, Int(accumulated)))
            return max(0, routine.duration - elapsed)
        case .ready, .finished:
            return nil
        }
    }

    private func updateMenuAndStatusBar() {
        let text = l10n
        statusItem.button?.setAccessibilityLabel(text.statusAccessibility)

        let statusLine: String
        if let breakRemaining = activeBreakRemainingSeconds() {
            let clockText = formatClock(breakRemaining)
            statusLine = (mode == .paused)
                ? text.menuBreakPaused(clock: clockText)
                : text.menuBreakInProgress(clock: clockText)
            statusItem.button?.title = text.statusTitleBreakRunning(clock: clockText)
        } else if schedule.paused {
            statusLine = text.menuPausedStatus
            statusItem.button?.title = text.statusTitlePaused
        } else {
            let minutes = max(0, Int(ceil(schedule.next.timeIntervalSinceNow / 60)))
            let timeText = clockFormatter.string(from: schedule.next)
            statusLine = text.menuNextStatus(timeText: timeText, minutes: minutes)
            statusItem.button?.title = showMenuCountdown
                ? text.statusTitleCountdown(minutes: minutes)
                : text.statusTitleActive
        }

        nextMenuItem.title = statusLine
        statusItem.button?.toolTip = statusLine

        controlsMenuItem.title = text.menuOpenControls
        restartMenuItem.title = text.menuRestart(minutes: schedule.intervalMinutes)
        pauseMenuItem.title = schedule.paused
            ? text.menuResumeReminders(minutes: schedule.intervalMinutes)
            : text.menuPauseReminders

        delayRootMenuItem.title = text.menuDelaySubmenu
        for item in delayMenuItems {
            item.title = text.menuDelayOption(minutes: item.tag)
        }

        remindNowMenuItem.title = text.menuRemindNow
        reopenMenuItem.title = text.menuReopenCard
        reopenMenuItem.isEnabled = hasCard

        intervalRootMenuItem.title = text.menuIntervalSubmenu
        for item in intervalMenuItems {
            item.title = text.menuIntervalOption(minutes: item.tag)
            item.state = (item.tag == schedule.intervalMinutes) ? .on : .off
        }

        countdownMenuItem.title = text.menuShowCountdown
        countdownMenuItem.state = showMenuCountdown ? .on : .off

        languageRootMenuItem.title = text.menuLanguageSubmenu
        languageMenuItems[.system]?.title = text.menuLanguageSystem
        languageMenuItems[.english]?.title = text.menuLanguageEnglish
        languageMenuItems[.simplifiedChinese]?.title = text.menuLanguageChinese
        for (setting, item) in languageMenuItems {
            item.state = (setting == languageSetting) ? .on : .off
        }

        guideMenuItem.title = text.menuOpenGuide
        loginMenuItem.title = text.menuLaunchAtLogin
        quitMenuItem.title = text.menuQuit

        let loginStatus = SMAppService.mainApp.status
        switch loginStatus {
        case .enabled: loginMenuItem.state = .on
        case .requiresApproval: loginMenuItem.state = .mixed
        default: loginMenuItem.state = .off
        }

        updateControlsContent()
    }

    // MARK: - Control Panel

    private func ensureControlsPanel() {
        if controls != nil { return }

        let window = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 420),
            styleMask: [.titled, .closable, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.delegate = self

        let root = ThemedSurfaceView(fillColor: .windowBackgroundColor, strokeColor: nil, cornerRadius: 0)
        root.frame = window.contentLayoutRect
        root.autoresizingMask = [.width, .height]
        window.contentView = root

        let heading = makeLabel("", size: 22, weight: .bold)

        let banner = ThemedSurfaceView(
            fillColor: Theme.statusBannerBackground,
            strokeColor: Theme.rowBorder,
            cornerRadius: 10
        )
        banner.translatesAutoresizingMaskIntoConstraints = false
        let status = makeLabel("", size: 14, weight: .medium)
        banner.addSubview(status)
        NSLayoutConstraint.activate([
            status.topAnchor.constraint(equalTo: banner.topAnchor, constant: 12),
            status.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 14),
            status.trailingAnchor.constraint(equalTo: banner.trailingAnchor, constant: -14),
            status.bottomAnchor.constraint(equalTo: banner.bottomAnchor, constant: -12),
        ])

        let restartBtn = makeActionButton("", action: #selector(restartInterval), emphasized: true)
        let pauseBtn = makeActionButton("", action: #selector(toggleReminders))
        let nowBtn = makeActionButton("", action: #selector(remindNow))
        let delayBtn = makeActionButton("", action: #selector(delay10FromControls))

        let topBtnRow = NSStackView(views: [restartBtn, pauseBtn])
        topBtnRow.orientation = .horizontal
        topBtnRow.distribution = .fillEqually
        topBtnRow.spacing = 10
        topBtnRow.translatesAutoresizingMaskIntoConstraints = false

        let midBtnRow = NSStackView(views: [nowBtn, delayBtn])
        midBtnRow.orientation = .horizontal
        midBtnRow.distribution = .fillEqually
        midBtnRow.spacing = 10
        midBtnRow.translatesAutoresizingMaskIntoConstraints = false

        let separator = NSBox()
        separator.boxType = .separator
        separator.translatesAutoresizingMaskIntoConstraints = false

        let intervalLbl = makeLabel("", size: 13, weight: .semibold)
        let intervalPop = NSPopUpButton(frame: .zero, pullsDown: false)
        intervalPop.translatesAutoresizingMaskIntoConstraints = false
        intervalPop.target = self
        intervalPop.action = #selector(selectIntervalFromControls(_:))

        let languageLbl = makeLabel("", size: 13, weight: .semibold)
        let languagePop = NSPopUpButton(frame: .zero, pullsDown: false)
        languagePop.translatesAutoresizingMaskIntoConstraints = false
        languagePop.target = self
        languagePop.action = #selector(selectLanguageFromControls(_:))

        let intervalRow = NSStackView(views: [intervalLbl, intervalPop])
        intervalRow.orientation = .horizontal
        intervalRow.alignment = .centerY
        intervalRow.spacing = 12
        intervalRow.translatesAutoresizingMaskIntoConstraints = false

        let languageRow = NSStackView(views: [languageLbl, languagePop])
        languageRow.orientation = .horizontal
        languageRow.alignment = .centerY
        languageRow.spacing = 12
        languageRow.translatesAutoresizingMaskIntoConstraints = false

        intervalLbl.widthAnchor.constraint(equalToConstant: 96).isActive = true
        languageLbl.widthAnchor.constraint(equalToConstant: 96).isActive = true
        intervalPop.widthAnchor.constraint(greaterThanOrEqualToConstant: 210).isActive = true
        languagePop.widthAnchor.constraint(greaterThanOrEqualToConstant: 210).isActive = true

        let countdownCheck = NSButton(checkboxWithTitle: "", target: self, action: #selector(toggleShowCountdown))
        countdownCheck.translatesAutoresizingMaskIntoConstraints = false

        let loginCheck = NSButton(checkboxWithTitle: "", target: self, action: #selector(toggleLogin))
        loginCheck.translatesAutoresizingMaskIntoConstraints = false

        let guideBtn = NSButton(title: "", target: self, action: #selector(openGuide))
        guideBtn.bezelStyle = .rounded
        guideBtn.translatesAutoresizingMaskIntoConstraints = false

        let hint = makeLabel("", size: 11.5, color: Theme.secondaryText)

        let stack = NSStackView(views: [
            heading, banner, topBtnRow, midBtnRow, separator,
            intervalRow, languageRow, countdownCheck, loginCheck, guideBtn, hint
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.setCustomSpacing(14, after: midBtnRow)
        stack.setCustomSpacing(12, after: separator)
        stack.setCustomSpacing(12, after: loginCheck)
        stack.translatesAutoresizingMaskIntoConstraints = false

        root.addSubview(stack)

        for fullWidth in [heading, banner, topBtnRow, midBtnRow, separator, intervalRow, languageRow, hint] as [NSView] {
            fullWidth.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: root.topAnchor, constant: 18),
            stack.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -22),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: root.bottomAnchor, constant: -18),
        ])

        controls = window
        controlsHeading = heading
        controlsStatus = status
        controlsRestartButton = restartBtn
        controlsPauseButton = pauseBtn
        controlsNowButton = nowBtn
        controlsDelayButton = delayBtn
        controlsIntervalLabel = intervalLbl
        controlsIntervalPopup = intervalPop
        controlsLanguageLabel = languageLbl
        controlsLanguagePopup = languagePop
        controlsCountdownCheckbox = countdownCheck
        controlsLoginCheckbox = loginCheck
        controlsGuideButton = guideBtn
        controlsHint = hint
    }

    private func updateControlsContent() {
        guard let controls = controls else { return }
        let text = l10n

        controls.title = text.controlsWindowTitle
        controlsHeading?.stringValue = text.controlsHeading

        if schedule.paused {
            controlsStatus?.stringValue = text.controlsPausedBody(intervalMinutes: schedule.intervalMinutes)
        } else {
            controlsStatus?.stringValue = text.controlsActiveBody(
                nextLine: nextMenuItem.title,
                intervalMinutes: schedule.intervalMinutes
            )
        }

        controlsRestartButton?.title = text.menuRestart(minutes: schedule.intervalMinutes)
        controlsPauseButton?.title = text.controlsPauseButton(paused: schedule.paused, intervalMinutes: schedule.intervalMinutes)
        controlsNowButton?.title = text.menuRemindNow
        controlsDelayButton?.title = text.controlsDelay10Button

        controlsIntervalLabel?.stringValue = text.controlsIntervalLabel
        if let pop = controlsIntervalPopup {
            pop.removeAllItems()
            for minutes in ReminderSchedule.presetIntervals {
                pop.addItem(withTitle: text.menuIntervalOption(minutes: minutes))
                pop.lastItem?.tag = minutes
            }
            if !pop.selectItem(withTag: schedule.intervalMinutes) {
                pop.addItem(withTitle: text.menuIntervalOption(minutes: schedule.intervalMinutes))
                pop.lastItem?.tag = schedule.intervalMinutes
                pop.selectItem(withTag: schedule.intervalMinutes)
            }
        }

        controlsLanguageLabel?.stringValue = text.controlsLanguageLabel
        if let pop = controlsLanguagePopup {
            pop.removeAllItems()
            let options: [(LanguageSetting, String)] = [
                (.system, text.menuLanguageSystem),
                (.english, text.menuLanguageEnglish),
                (.simplifiedChinese, text.menuLanguageChinese),
            ]
            for (setting, title) in options {
                pop.addItem(withTitle: title)
                pop.lastItem?.representedObject = setting.rawValue
            }
            if let idx = options.firstIndex(where: { $0.0 == languageSetting }) {
                pop.selectItem(at: idx)
            }
        }

        controlsCountdownCheckbox?.title = text.controlsCountdownCheckbox
        controlsCountdownCheckbox?.state = showMenuCountdown ? .on : .off

        controlsLoginCheckbox?.title = text.controlsLoginCheckbox
        switch SMAppService.mainApp.status {
        case .enabled: controlsLoginCheckbox?.state = .on
        case .requiresApproval: controlsLoginCheckbox?.state = .mixed
        default: controlsLoginCheckbox?.state = .off
        }

        controlsGuideButton?.title = text.controlsGuideButton
        controlsHint?.stringValue = text.controlsHint
    }

    @objc private func showControls() {
        ensureControlsPanel()
        updateMenuAndStatusBar()
        guard let controls = controls else { return }
        if !controls.isVisible {
            positionWindow(controls, on: activeUserScreen(), maxWidth: 520, maxHeight: 450, minWidth: 480, minHeight: 420)
        }
        controls.orderFrontRegardless()
        updateUIRefreshTimer()
    }

    // MARK: - Language & Refresh

    private func applyLanguage() {
        renderCardTextsAndSteps()
        updateMenuAndStatusBar()
        if guideController.isVisible {
            guideController.refresh(language: resolvedLanguage)
        }
    }

    private func updateUIRefreshTimer() {
        uiRefreshTimer?.invalidate()
        uiRefreshTimer = nil
        let needsPeriodicRefresh = showMenuCountdown || (controls?.isVisible ?? false)
        guard needsPeriodicRefresh, !isSmokeTest else { return }
        uiRefreshTimer = Timer.scheduledTimer(
            timeInterval: 15,
            target: self,
            selector: #selector(refreshPeriodicUI),
            userInfo: nil,
            repeats: true
        )
        uiRefreshTimer?.tolerance = 3
    }

    @objc private func refreshPeriodicUI() {
        updateMenuAndStatusBar()
    }

    // MARK: - Scheduling & Sleep Recovery

    private func saveSchedule() {
        prefs.saveSchedule(schedule)
        updateMenuAndStatusBar()
    }

    private func armSchedule() {
        scheduleTimer?.invalidate()
        scheduleTimer = nil
        guard !schedule.paused else { return }
        scheduleTimer = Timer.scheduledTimer(
            timeInterval: max(0.2, schedule.next.timeIntervalSinceNow),
            target: self,
            selector: #selector(scheduleFired),
            userInfo: nil,
            repeats: false
        )
        scheduleTimer?.tolerance = 1
    }

    @objc private func scheduleFired() {
        guard !schedule.paused else { return }
        let now = Date()
        if schedule.isDue(at: now) {
            schedule.restart(at: now)
            saveSchedule()
            if !hasCard { showNewCard() }
        }
        armSchedule()
    }

    @objc private func wentAway() {
        if lastAwayAt == nil {
            lastAwayAt = Date()
        }
    }

    @objc private func woke() {
        let now = Date()
        let sleptAt = lastAwayAt
        lastAwayAt = nil
        if schedule.handleWake(sleptAt: sleptAt, at: now) {
            if hasCard { closeCard() }
            saveSchedule()
            armSchedule()
            return
        }
        if !schedule.paused && hasCard {
            panel.orderFrontRegardless()
        }
        scheduleFired()
    }

    // MARK: - Card Lifecycle

    private func closeCard() {
        timer?.invalidate()
        timer = nil
        startedAt = nil
        accumulated = 0
        hasCard = false
        mode = .ready
        panel.orderOut(nil)
        updateMenuAndStatusBar()
    }

    private func showNewCard() {
        timer?.invalidate()
        timer = nil
        startedAt = nil
        accumulated = 0
        mode = .ready
        hasCard = true
        routineIndex = prefs.nextRoutineIndex(count: plan.routines.count)
        renderCardTextsAndSteps()
        positionWindow(panel, on: activeUserScreen(), maxWidth: 750, maxHeight: 840, minWidth: 560, minHeight: 520)
        panel.orderFrontRegardless()
        updateMenuAndStatusBar()
    }

    private func rememberNextRoutine() {
        prefs.saveNextRoutineIndex(routineIndex + 1, count: plan.routines.count)
    }

    // MARK: - Menu & Control Actions

    @objc private func restartInterval() {
        closeCard()
        schedule.restart(at: Date())
        saveSchedule()
        armSchedule()
    }

    @objc private func toggleReminders() {
        if schedule.paused {
            restartInterval()
            return
        }
        closeCard()
        schedule.pause()
        saveSchedule()
        armSchedule()
    }

    @objc private func delayFromMenu(_ sender: NSMenuItem) {
        applyDelay(minutes: sender.tag)
    }

    @objc private func delay10FromControls() {
        applyDelay(minutes: 10)
    }

    private func applyDelay(minutes: Int) {
        let now = Date()
        if hasCard && mode == .ready {
            closeCard()
            schedule.snooze(minutes: minutes, at: now)
        } else {
            schedule.delay(minutes: minutes, at: now)
        }
        saveSchedule()
        armSchedule()
    }

    @objc private func snoozeFromCard(_ sender: NSMenuItem) {
        let minutes = sender.tag
        guard minutes > 0 else { return }
        closeCard()
        schedule.snooze(minutes: minutes, at: Date())
        saveSchedule()
        armSchedule()
    }

    @objc private func remindNow() {
        schedule.restart(at: Date())
        saveSchedule()
        armSchedule()
        if hasCard {
            panel.orderFrontRegardless()
        } else {
            showNewCard()
        }
    }

    @objc private func reopenCard() {
        guard hasCard else { return }
        if !panel.isVisible {
            positionWindow(panel, on: activeUserScreen(), maxWidth: 750, maxHeight: 840, minWidth: 560, minHeight: 520)
        }
        panel.orderFrontRegardless()
    }

    @objc private func selectIntervalFromMenu(_ sender: NSMenuItem) {
        updateInterval(minutes: sender.tag)
    }

    @objc private func selectIntervalFromControls(_ sender: NSPopUpButton) {
        guard let tag = sender.selectedItem?.tag, tag > 0 else { return }
        updateInterval(minutes: tag)
    }

    private func updateInterval(minutes: Int) {
        schedule.setInterval(minutes: minutes, at: Date())
        saveSchedule()
        armSchedule()
    }

    @objc private func toggleShowCountdown() {
        showMenuCountdown.toggle()
        prefs.showMenuCountdown = showMenuCountdown
        updateMenuAndStatusBar()
        updateUIRefreshTimer()
    }

    @objc private func selectLanguageFromMenu(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let setting = LanguageSetting(rawValue: raw) else {
            return
        }
        setLanguage(setting)
    }

    @objc private func selectLanguageFromControls(_ sender: NSPopUpButton) {
        guard let raw = sender.selectedItem?.representedObject as? String,
              let setting = LanguageSetting(rawValue: raw) else {
            return
        }
        setLanguage(setting)
    }

    private func setLanguage(_ setting: LanguageSetting) {
        languageSetting = setting
        prefs.languageSetting = setting
        applyLanguage()
    }

    @objc private func openGuide() {
        guideController.show(language: resolvedLanguage)
    }

    @objc private func toggleLogin() {
        do {
            switch SMAppService.mainApp.status {
            case .enabled:
                try SMAppService.mainApp.unregister()
            case .requiresApproval:
                SMAppService.openSystemSettingsLoginItems()
            default:
                try SMAppService.mainApp.register()
                if SMAppService.mainApp.status == .requiresApproval {
                    SMAppService.openSystemSettingsLoginItems()
                }
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = l10n.loginAlertTitle
            alert.informativeText = l10n.loginAlertBody
            alert.runModal()
        }
        updateMenuAndStatusBar()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    // MARK: - Break Card Actions

    @objc private func primaryAction() {
        switch mode {
        case .ready:
            rememberNextRoutine()
            mode = .running
            startedAt = Date()
            primaryButton.title = l10n.cardPauseButton
            secondaryButton.title = l10n.cardHideButton
            snoozePopup.isHidden = true
            stopButton.title = l10n.cardStopButton
            timer = Timer.scheduledTimer(
                timeInterval: 0.5,
                target: self,
                selector: #selector(tick),
                userInfo: nil,
                repeats: true
            )
            timer?.tolerance = 0.1
            tick()

        case .running:
            if let startedAt = startedAt {
                accumulated += Date().timeIntervalSince(startedAt)
            }
            startedAt = nil
            timer?.invalidate()
            timer = nil
            mode = .paused
            primaryButton.title = l10n.cardResumeButton
            phase.stringValue = l10n.cardPausedPhase
            updateMenuAndStatusBar()

        case .paused:
            mode = .running
            startedAt = Date()
            primaryButton.title = l10n.cardPauseButton
            timer = Timer.scheduledTimer(
                timeInterval: 0.5,
                target: self,
                selector: #selector(tick),
                userInfo: nil,
                repeats: true
            )
            timer?.tolerance = 0.1
            tick()

        case .finished:
            closeCard()
        }
    }

    @objc private func secondaryAction() {
        if mode == .ready {
            routineIndex = (routineIndex + 1) % plan.routines.count
            renderCardTextsAndSteps()
        } else {
            panel.orderOut(nil)
        }
    }

    @objc private func stopAction() {
        let now = Date()
        switch mode {
        case .ready:
            rememberNextRoutine()
            schedule.restart(at: now)
            saveSchedule()
            armSchedule()
        case .running, .paused:
            let totalElapsed = accumulated + (startedAt.map { now.timeIntervalSince($0) } ?? 0)
            if totalElapsed >= 60 {
                schedule.restart(at: now)
                saveSchedule()
                armSchedule()
            }
        case .finished:
            break
        }
        closeCard()
    }

    @objc private func tick() {
        guard mode == .running, let startedAt = startedAt else { return }
        let total = routine.duration
        let elapsed = min(total, max(0, Int(accumulated + Date().timeIntervalSince(startedAt))))
        progress.doubleValue = Double(elapsed)
        clock.stringValue = formatClock(total - elapsed)

        guard let index = routine.stepIndex(at: elapsed) else {
            timer?.invalidate()
            timer = nil
            self.startedAt = nil
            mode = .finished
            schedule.restart(at: Date())
            saveSchedule()
            armSchedule()
            syncCardStateForMode()
            panel.orderFrontRegardless()
            return
        }

        let stepEnd = routine.stepEnd(at: index)
        let stepTitle = routine.steps[index].title.text(for: resolvedLanguage)
        phase.stringValue = l10n.cardRunningPhase(
            stepIndex: index,
            stepCount: routine.steps.count,
            title: stepTitle,
            remaining: formatClock(stepEnd - elapsed)
        )

        if shownStep != index {
            shownStep = index
            for (i, row) in stepRows.enumerated() {
                row.isActive = (i == index)
            }
            if let document = scroll.documentView {
                document.layoutSubtreeIfNeeded()
                let targetRect = stepRows[index].convert(stepRows[index].bounds, to: document)
                document.scrollToVisible(targetRect)
            }
        }

        updateMenuAndStatusBar()
    }
}
