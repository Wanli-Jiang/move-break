import AppKit
import ServiceManagement

struct Step: Decodable {
    let seconds: Int
    let title: String
    let instruction: String
}
struct Routine: Decodable {
    let id: String
    let title: String
    let steps: [Step]
    var duration: Int { steps.reduce(0) { $0 + $1.seconds } }
    func stepIndex(at elapsed: Int) -> Int? {
        guard elapsed >= 0, elapsed < duration else { return nil }
        var end = 0
        for (index, step) in steps.enumerated() {
            end += step.seconds
            if elapsed < end { return index }
        }
        return nil
    }
}
struct Plan: Decodable { let routines: [Routine] }
struct ReminderSchedule {
    var paused: Bool
    var next: Date
    mutating func restart(at now: Date) {
        paused = false
        next = now.addingTimeInterval(3600)
    }
    func isDue(at now: Date) -> Bool { !paused && now >= next }
}

guard let planURL = Bundle.main.url(forResource: "routines", withExtension: "json") else {
    fputs("MoveBreak: missing bundled routine definitions.\n", stderr)
    exit(1)
}
let plan = try JSONDecoder().decode(Plan.self, from: Data(contentsOf: planURL))
precondition(plan.routines.count == 4)
for routine in plan.routines {
    precondition(routine.duration == 600 && routine.steps.count == 6)
    precondition(routine.steps.allSatisfy { $0.seconds > 0 && !$0.instruction.isEmpty })
}
if CommandLine.arguments.contains("--self-test") {
    for routine in plan.routines {
        precondition(routine.stepIndex(at: 0) == 0)
        precondition(routine.stepIndex(at: 119) == 0)
        precondition(routine.stepIndex(at: 120) == 1)
        precondition(routine.stepIndex(at: 179) == 1)
        precondition(routine.stepIndex(at: 180) == 2)
        precondition(routine.stepIndex(at: 599) == 5)
        precondition(routine.stepIndex(at: 600) == nil)
        precondition(routine.stepIndex(at: -1) == nil)
    }
    let now = Date(timeIntervalSince1970: 100000)
    var schedule = ReminderSchedule(paused: false, next: now)
    schedule.restart(at: now)
    precondition(!schedule.isDue(at: now.addingTimeInterval(3599)))
    precondition(schedule.isDue(at: now.addingTimeInterval(3600)))
    schedule.paused = true
    precondition(!schedule.isDue(at: now.addingTimeInterval(7200)))
    let returnedFromLunch = now.addingTimeInterval(7200)
    schedule.restart(at: returnedFromLunch)
    precondition(!schedule.paused)
    precondition(schedule.next == returnedFromLunch.addingTimeInterval(3600))
    precondition(!schedule.isDue(at: returnedFromLunch))
    print("PASS: four 10-minute routines; step boundaries; lunch pause; restart waits a fresh 60 minutes; silent")
    exit(0)
}

final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}
final class Reminder: NSObject, NSApplicationDelegate, NSMenuDelegate {
    enum Mode { case ready, running, paused, finished }
    private var mode: Mode = .ready
    private var panel: NSPanel!
    private var badge: NSTextField!
    private var headline: NSTextField!
    private var clock: NSTextField!
    private var phase: NSTextField!
    private var footer: NSTextField!
    private var progress: NSProgressIndicator!
    private var primary: NSButton!
    private var secondary: NSButton!
    private var stop: NSButton!
    private var scroll: NSScrollView!
    private var rows: [NSView] = []
    private var rowTitles: [NSTextField] = []
    private var timer: Timer?
    private var startedAt: Date?
    private var accumulated: TimeInterval = 0
    private var shownStep: Int?
    private let defaults = UserDefaults.standard
    private var routineIndex = 0
    private var routine: Routine { plan.routines[routineIndex] }
    private var statusItem: NSStatusItem!
    private var scheduleTimer: Timer?
    private var schedule = ReminderSchedule(paused: false, next: Date())
    private var hasCard = false
    private var nextMenuItem: NSMenuItem!
    private var pauseMenuItem: NSMenuItem!
    private var reopenMenuItem: NSMenuItem!
    private var controls: NSPanel?
    private var controlsStatus: NSTextField?
    private var controlsPause: NSButton?
    private var loginMenuItem: NSMenuItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        routineIndex = max(0, defaults.integer(forKey: "nextRoutine")) % plan.routines.count
        let screen = NSScreen.main ?? NSScreen.screens[0]
        let height = min(820, max(520, screen.visibleFrame.height - 70))
        let width: CGFloat = min(760, screen.visibleFrame.width - 60)
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                        styleMask: [.titled, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.title = "每小时活动提醒 · 10 分钟具体计划"
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.isReleasedWhenClosed = false
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = NSColor(calibratedRed: 1, green: 0.96, blue: 0.86, alpha: 1)
        panel.appearance = NSAppearance(named: .aqua)
        let view = panel.contentView!
        badge = label("", size: 15, weight: .semibold)
        badge.frame = NSRect(x: 25, y: height-46, width: width-50, height: 23)
        view.addSubview(badge)
        headline = label("", size: 29, weight: .bold)
        headline.frame = NSRect(x: 25, y: height-91, width: width-50, height: 40)
        view.addSubview(headline)
        clock = label("10:00", size: 33, weight: .semibold)
        clock.font = .monospacedDigitSystemFont(ofSize: 33, weight: .semibold)
        clock.frame = NSRect(x: 25, y: height-135, width: width-50, height: 42)
        view.addSubview(clock)
        phase = label("", size: 14)
        phase.frame = NSRect(x: 25, y: height-163, width: width-50, height: 24)
        view.addSubview(phase)
        progress = NSProgressIndicator(frame: NSRect(x: 30, y: height-181, width: width-60, height: 10))
        progress.isIndeterminate = false
        progress.minValue = 0
        progress.maxValue = 600
        view.addSubview(progress)
        scroll = NSScrollView(frame: NSRect(x: 24, y: 142, width: width-48, height: height-337))
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        view.addSubview(scroll)
        footer = label("", size: 12)
        footer.frame = NSRect(x: 24, y: 108, width: width-48, height: 26)
        view.addSubview(footer)
        primary = button("开始活动 · 10 分钟", action: #selector(primaryAction))
        primary.frame = NSRect(x: width/2-272, y: 58, width: 230, height: 40)
        view.addSubview(primary)
        secondary = button("换一组", action: #selector(secondaryAction))
        secondary.frame = NSRect(x: width/2-28, y: 58, width: 155, height: 40)
        view.addSubview(secondary)
        stop = button("本次跳过", action: #selector(stopAction))
        stop.frame = NSRect(x: width/2+141, y: 58, width: 132, height: 40)
        view.addSubview(stop)
        let safety = label("轻柔、无痛、不憋气；出现疼痛、麻木或头晕就停止。\n使用稳固椅子或桌沿；有医嘱限制时按医嘱调整。", size: 12)
        safety.frame = NSRect(x: 24, y: 10, width: width-48, height: 38)
        view.addSubview(safety)
        renderRoutine()
        panel.center()
        installMenu()
        if CommandLine.arguments.contains("--smoke-test") {
            updateMenu()
            print("PASS: initialized native menu and hidden reminder interface")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { NSApp.terminate(nil) }
            return
        }
        let stored = defaults.double(forKey: "nextReminderAt")
        schedule = ReminderSchedule(paused: defaults.bool(forKey: "remindersPaused"),
                                    next: stored > 0 ? Date(timeIntervalSince1970: stored) : Date().addingTimeInterval(3600))
        saveSchedule()
        armSchedule()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(woke),
            name: NSWorkspace.didWakeNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(woke),
            name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
    }

    private func installMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "活动"
        statusItem.button?.image = NSImage(systemSymbolName: "figure.walk", accessibilityDescription: "活动提醒")
        statusItem.button?.imagePosition = .imageLeading
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        nextMenuItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        nextMenuItem.isEnabled = false
        menu.addItem(nextMenuItem)
        menu.addItem(.separator())
        let settings = NSMenuItem(title: "打开控制面板", action: #selector(showControls), keyEquivalent: "")
        settings.target = self
        menu.addItem(settings)
        for (title, action) in [
            ("重新计时：60 分钟后提醒", #selector(restartHour)),
            ("午休 / 暂停提醒", #selector(toggleReminders)),
            ("现在活动 10 分钟", #selector(remindNow))
        ] {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self
            menu.addItem(item)
            if action == #selector(toggleReminders) { pauseMenuItem = item }
        }
        reopenMenuItem = NSMenuItem(title: "显示本次活动卡片", action: #selector(reopenCard), keyEquivalent: "")
        reopenMenuItem.target = self
        menu.addItem(reopenMenuItem)
        menu.addItem(.separator())
        let guide = NSMenuItem(title: "查看完整活动计划", action: #selector(openGuide), keyEquivalent: "")
        guide.target = self
        menu.addItem(guide)
        loginMenuItem = NSMenuItem(title: "登录后启动", action: #selector(toggleLogin), keyEquivalent: "")
        loginMenuItem.target = self
        menu.addItem(loginMenuItem)
        let quit = NSMenuItem(title: "退出 MoveBreak", action: #selector(quitApp), keyEquivalent: "")
        quit.target = self
        menu.addItem(quit)
        statusItem.menu = menu
    }
    func menuWillOpen(_ menu: NSMenu) { updateMenu() }
    private func updateMenu() {
        if schedule.paused {
            nextMenuItem.title = "提醒已暂停：回来后点“重新计时”"
            pauseMenuItem.title = "继续提醒：从现在计 60 分钟"
            statusItem.button?.title = "活动·暂停"
        } else {
            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm"
            let minutes = max(0, Int(ceil(schedule.next.timeIntervalSinceNow / 60)))
            nextMenuItem.title = "下次提醒 \(formatter.string(from: schedule.next))（约 \(minutes) 分钟后）"
            pauseMenuItem.title = "午休 / 暂停提醒"
            statusItem.button?.title = "活动"
        }
        statusItem.button?.toolTip = nextMenuItem.title
        reopenMenuItem.isEnabled = hasCard
        loginMenuItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        if SMAppService.mainApp.status == .requiresApproval { loginMenuItem.state = .mixed }
        controlsStatus?.stringValue = schedule.paused
            ? "提醒已暂停\n回来后点“重新计时”，再完整等 60 分钟。"
            : nextMenuItem.title + "\n每小时活动 10 分钟 · 全程静音"
        controlsPause?.title = schedule.paused ? "继续提醒（60 分钟后）" : "午休 / 暂停提醒"
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showControls()
        return false
    }
    @objc private func showControls() {
        if controls == nil {
            let window = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 540, height: 340),
                styleMask: [.titled, .closable, .nonactivatingPanel], backing: .buffered, defer: false)
            window.title = "活动提醒 · 暂停与重新计时"
            window.isReleasedWhenClosed = false
            let heading = label("活动提醒", size: 26, weight: .bold)
            heading.frame = NSRect(x: 24, y: 278, width: 492, height: 38)
            window.contentView!.addSubview(heading)
            let status = label("", size: 16)
            status.frame = NSRect(x: 24, y: 216, width: 492, height: 52)
            window.contentView!.addSubview(status)
            controlsStatus = status
            let reset = button("重新计时：60 分钟后提醒", action: #selector(restartHour))
            reset.frame = NSRect(x: 36, y: 158, width: 468, height: 44)
            window.contentView!.addSubview(reset)
            let pause = button("午休 / 暂停提醒", action: #selector(toggleReminders))
            pause.frame = NSRect(x: 36, y: 104, width: 225, height: 42)
            window.contentView!.addSubview(pause)
            controlsPause = pause
            let now = button("现在活动 10 分钟", action: #selector(remindNow))
            now.frame = NSRect(x: 279, y: 104, width: 225, height: 42)
            window.contentView!.addSubview(now)
            let hint = label("吃饭前暂停，回来后重新计时。\n关闭此面板仍会继续提醒；活动卡片内的暂停只控制本轮 10 分钟。", size: 12)
            hint.frame = NSRect(x: 24, y: 35, width: 492, height: 52)
            window.contentView!.addSubview(hint)
            window.center()
            controls = window
        }
        updateMenu()
        controls?.orderFrontRegardless()
    }
    private func saveSchedule() {
        defaults.set(schedule.paused, forKey: "remindersPaused")
        defaults.set(schedule.next.timeIntervalSince1970, forKey: "nextReminderAt")
        updateMenu()
    }
    private func armSchedule() {
        scheduleTimer?.invalidate()
        guard !schedule.paused else { return }
        scheduleTimer = Timer.scheduledTimer(timeInterval: max(0.2, schedule.next.timeIntervalSinceNow),
            target: self, selector: #selector(scheduleFired), userInfo: nil, repeats: false)
        scheduleTimer?.tolerance = 1
    }
    @objc private func scheduleFired() {
        guard !schedule.paused else { return }
        if schedule.isDue(at: Date()) {
            schedule.restart(at: Date())
            saveSchedule()
            if !hasCard { showNewCard() }
        }
        armSchedule()
    }
    @objc private func woke() {
        if !schedule.paused && hasCard { panel.orderFrontRegardless() }
        scheduleFired()
    }
    private func closeCard() {
        timer?.invalidate()
        timer = nil
        startedAt = nil
        accumulated = 0
        hasCard = false
        mode = .ready
        panel.orderOut(nil)
        updateMenu()
    }
    private func showNewCard() {
        timer?.invalidate()
        startedAt = nil
        accumulated = 0
        mode = .ready
        hasCard = true
        routineIndex = max(0, defaults.integer(forKey: "nextRoutine")) % plan.routines.count
        clock.stringValue = "10:00"
        progress.doubleValue = 0
        primary.title = "开始活动 · 10 分钟"
        secondary.title = "换一组"
        secondary.isHidden = false
        stop.title = "本次跳过"
        stop.isHidden = false
        renderRoutine()
        panel.orderFrontRegardless()
        updateMenu()
    }
    @objc private func restartHour() {
        closeCard()
        schedule.restart(at: Date())
        saveSchedule()
        armSchedule()
    }
    @objc private func toggleReminders() {
        if schedule.paused { restartHour(); return }
        closeCard()
        schedule.paused = true
        saveSchedule()
        armSchedule()
    }
    @objc private func remindNow() {
        schedule.restart(at: Date())
        saveSchedule()
        armSchedule()
        if hasCard { panel.orderFrontRegardless() }
        else { showNewCard() }
    }
    @objc private func reopenCard() {
        if hasCard { panel.orderFrontRegardless() }
    }
    @objc private func openGuide() {
        if let guide = Bundle.main.url(forResource: "GUIDE.zh-CN", withExtension: "md") {
            NSWorkspace.shared.open(guide)
        }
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
            alert.messageText = "无法更改登录启动设置"
            alert.informativeText = "请将 MoveBreak 放入 Applications 文件夹后重试，并检查系统设置中的登录项。"
            alert.runModal()
        }
        updateMenu()
    }
    @objc private func quitApp() { NSApp.terminate(nil) }

    private func label(_ text: String, size: CGFloat, weight: NSFont.Weight = .regular) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        field.font = .systemFont(ofSize: size, weight: weight)
        field.alignment = .center
        field.textColor = NSColor(calibratedRed: 0.20, green: 0.16, blue: 0.10, alpha: 1)
        return field
    }
    private func button(_ title: String, action: Selector) -> NSButton {
        let button = NSButton(title: title, target: self, action: action)
        button.bezelStyle = .rounded
        button.controlSize = .large
        button.font = .systemFont(ofSize: 15, weight: .semibold)
        return button
    }
    private func time(_ seconds: Int) -> String {
        String(format: "%02d:%02d", max(0, seconds)/60, max(0, seconds)%60)
    }
    private func renderRoutine() {
        badge.stringValue = "每小时活动 · 第 \(routineIndex+1) / \(plan.routines.count) 组 · 全程静音"
        headline.stringValue = routine.title
        phase.stringValue = "先看一遍步骤，再离开屏幕；动作做完即可休息，不必凑满次数。"
        footer.stringValue = "每组 10 分钟：6 分钟慢走 + 3 分钟分部位活动 + 1 分钟远眺"
        let width = scroll.contentSize.width
        let document = FlippedView(frame: NSRect(x: 0, y: 0, width: width, height: CGFloat(routine.steps.count)*80))
        rows.removeAll()
        rowTitles.removeAll()
        var elapsed = 0
        for (index, step) in routine.steps.enumerated() {
            let row = NSView(frame: NSRect(x: 0, y: CGFloat(index)*80, width: width-5, height: 73))
            row.wantsLayer = true
            row.layer?.cornerRadius = 9
            row.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.7).cgColor
            let title = label("\(time(elapsed))–\(time(elapsed+step.seconds))  \(step.title)", size: 15, weight: .semibold)
            title.alignment = .left
            title.frame = NSRect(x: 13, y: 45, width: width-36, height: 23)
            row.addSubview(title)
            let instructions = label(step.instruction, size: 13)
            instructions.alignment = .left
            instructions.maximumNumberOfLines = 3
            instructions.frame = NSRect(x: 13, y: 2, width: width-36, height: 41)
            row.addSubview(instructions)
            rows.append(row)
            rowTitles.append(title)
            document.addSubview(row)
            elapsed += step.seconds
        }
        scroll.documentView = document
        shownStep = nil
    }
    private func rememberNext() {
        defaults.set((routineIndex+1) % plan.routines.count, forKey: "nextRoutine")
    }
    @objc private func primaryAction() {
        switch mode {
        case .ready:
            rememberNext()
            mode = .running
            startedAt = Date()
            primary.title = "暂停计时"
            secondary.title = "收起卡片"
            stop.title = "停止本次"
            timer = Timer.scheduledTimer(timeInterval: 0.5, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
            timer?.tolerance = 0.1
            tick()
        case .running:
            accumulated += Date().timeIntervalSince(startedAt!)
            startedAt = nil
            mode = .paused
            primary.title = "继续计时"
            phase.stringValue = "已暂停；准备好后点“继续计时”。"
        case .paused:
            mode = .running
            startedAt = Date()
            primary.title = "暂停计时"
            tick()
        case .finished:
            closeCard()
        }
    }
    @objc private func secondaryAction() {
        if mode == .ready {
            routineIndex = (routineIndex+1) % plan.routines.count
            renderRoutine()
        } else {
            panel.orderOut(nil)
        }
    }
    @objc private func stopAction() {
        if mode == .ready { rememberNext() }
        closeCard()
    }
    @objc private func tick() {
        guard mode == .running, let startedAt = startedAt else { return }
        let elapsed = min(600, max(0, Int(accumulated + Date().timeIntervalSince(startedAt))))
        progress.doubleValue = Double(elapsed)
        clock.stringValue = time(600-elapsed)
        guard let index = routine.stepIndex(at: elapsed) else {
            timer?.invalidate()
            mode = .finished
            headline.stringValue = "本次活动完成"
            phase.stringValue = "肩膀放松，确认身体舒适后再继续工作。"
            clock.stringValue = "10 分钟 ✓"
            primary.title = "完成并关闭"
            secondary.isHidden = true
            stop.isHidden = true
            footer.stringValue = "下一次提醒会轮换到：\(plan.routines[(routineIndex+1) % plan.routines.count].title)"
            panel.orderFrontRegardless()
            return
        }
        let end = routine.steps.prefix(index+1).reduce(0) { $0 + $1.seconds }
        phase.stringValue = "当前：\(routine.steps[index].title) · 本步剩余 \(time(end-elapsed))"
        if shownStep != index {
            shownStep = index
            for (i, row) in rows.enumerated() {
                row.layer?.backgroundColor = (i == index ? NSColor(calibratedRed: 0.97, green: 0.81, blue: 0.39, alpha: 1) : NSColor.white.withAlphaComponent(0.7)).cgColor
                rowTitles[i].font = .systemFont(ofSize: 15, weight: i == index ? .bold : .semibold)
            }
            scroll.documentView?.scrollToVisible(rows[index].frame)
        }
    }
}

let app = NSApplication.shared
let delegate = Reminder()
app.delegate = delegate
app.run()
