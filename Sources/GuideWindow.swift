import AppKit

final class GuideWindowController: NSObject {
    private let plan: Plan
    private var window: NSWindow?
    private var scrollView: NSScrollView?
    private var headingLabel: NSTextField?
    private var openMarkdownButton: NSButton?
    private var currentLanguage: ResolvedLanguage = .english

    init(plan: Plan) {
        self.plan = plan
        super.init()
    }

    var isVisible: Bool {
        window?.isVisible ?? false
    }

    func prepareOffscreen(language: ResolvedLanguage) {
        ensureWindow()
        refresh(language: language)
        window?.contentView?.layoutSubtreeIfNeeded()
    }

    func show(language: ResolvedLanguage) {
        ensureWindow()
        refresh(language: language)
        guard let window = window else { return }
        if !window.isVisible {
            positionWindow(window, on: activeUserScreen(), maxWidth: 740, maxHeight: 720, minWidth: 560, minHeight: 480)
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func refresh(language: ResolvedLanguage) {
        currentLanguage = language
        guard let window = window, let scrollView = scrollView else { return }
        let l10n = L10n(lang: language)
        window.title = l10n.guideWindowTitle
        headingLabel?.stringValue = l10n.guideHeading
        openMarkdownButton?.title = l10n.guideOpenMarkdown
        rebuildContent(in: scrollView, language: language)
    }

    private func ensureWindow() {
        if window != nil { return }

        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 700, height: 660),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        win.minSize = NSSize(width: 560, height: 480)
        win.isReleasedWhenClosed = false

        let root = ThemedSurfaceView(fillColor: .windowBackgroundColor, strokeColor: nil, cornerRadius: 0)
        root.frame = win.contentLayoutRect
        root.autoresizingMask = [.width, .height]
        win.contentView = root

        let headerBar = NSView()
        headerBar.translatesAutoresizingMaskIntoConstraints = false

        let heading = makeLabel("", size: 22, weight: .bold)
        let markdownBtn = NSButton(title: "", target: self, action: #selector(openMarkdownFile))
        markdownBtn.bezelStyle = .rounded
        markdownBtn.translatesAutoresizingMaskIntoConstraints = false

        headerBar.addSubview(heading)
        headerBar.addSubview(markdownBtn)

        let scroll = NSScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false

        root.addSubview(headerBar)
        root.addSubview(scroll)

        NSLayoutConstraint.activate([
            headerBar.topAnchor.constraint(equalTo: root.topAnchor, constant: 16),
            headerBar.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 20),
            headerBar.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -20),

            heading.topAnchor.constraint(equalTo: headerBar.topAnchor),
            heading.bottomAnchor.constraint(equalTo: headerBar.bottomAnchor),
            heading.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor),
            heading.trailingAnchor.constraint(lessThanOrEqualTo: markdownBtn.leadingAnchor, constant: -12),

            markdownBtn.centerYAnchor.constraint(equalTo: heading.centerYAnchor),
            markdownBtn.trailingAnchor.constraint(equalTo: headerBar.trailingAnchor),

            scroll.topAnchor.constraint(equalTo: headerBar.bottomAnchor, constant: 12),
            scroll.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: root.bottomAnchor),
        ])

        self.window = win
        self.scrollView = scroll
        self.headingLabel = heading
        self.openMarkdownButton = markdownBtn
    }

    private func rebuildContent(in scroll: NSScrollView, language: ResolvedLanguage) {
        let l10n = L10n(lang: language)

        let document = FlippedView()
        document.translatesAutoresizingMaskIntoConstraints = false

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        document.addSubview(stack)

        let introBox = makeSectionBox(title: nil, body: l10n.guideIntro)
        stack.addArrangedSubview(introBox)
        introBox.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true

        let letters = ["A", "B", "C", "D"]
        for (idx, routine) in plan.routines.enumerated() {
            let prefix = idx < letters.count ? "\(letters[idx]) · " : "\(idx + 1) · "
            let box = makeRoutineBox(
                heading: "\(prefix)\(routine.title.text(for: language))",
                routine: routine,
                language: language
            )
            stack.addArrangedSubview(box)
            box.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }

        let eyeBox = makeSectionBox(title: l10n.guideEyeRestHeading, body: l10n.guideEyeRestBody)
        stack.addArrangedSubview(eyeBox)
        eyeBox.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true

        let refBox = makeReferencesBox(l10n: l10n, language: language)
        stack.addArrangedSubview(refBox)
        refBox.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true

        scroll.documentView = document

        NSLayoutConstraint.activate([
            document.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            document.trailingAnchor.constraint(equalTo: scroll.contentView.trailingAnchor),
            document.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor),

            stack.topAnchor.constraint(equalTo: document.topAnchor, constant: 6),
            stack.leadingAnchor.constraint(equalTo: document.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: document.trailingAnchor, constant: -20),
            stack.bottomAnchor.constraint(equalTo: document.bottomAnchor, constant: -24),
        ])
        document.layoutSubtreeIfNeeded()
        scroll.contentView.scroll(to: .zero)
        scroll.reflectScrolledClipView(scroll.contentView)
    }

    private func makeSectionBox(title: String?, body: String) -> NSView {
        let box = ThemedSurfaceView(
            fillColor: Theme.guideCardBackground,
            strokeColor: Theme.rowBorder,
            cornerRadius: 10
        )
        box.translatesAutoresizingMaskIntoConstraints = false

        let inner = NSStackView()
        inner.orientation = .vertical
        inner.alignment = .leading
        inner.spacing = 6
        inner.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(inner)

        if let title = title {
            let titleLabel = makeLabel(title, size: 15, weight: .bold)
            inner.addArrangedSubview(titleLabel)
            titleLabel.widthAnchor.constraint(equalTo: inner.widthAnchor).isActive = true
        }

        let bodyLabel = makeLabel(body, size: 13, color: Theme.secondaryText)
        inner.addArrangedSubview(bodyLabel)
        bodyLabel.widthAnchor.constraint(equalTo: inner.widthAnchor).isActive = true

        NSLayoutConstraint.activate([
            inner.topAnchor.constraint(equalTo: box.topAnchor, constant: 12),
            inner.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 14),
            inner.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -14),
            inner.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -12),
        ])
        return box
    }

    private func makeRoutineBox(heading: String, routine: Routine, language: ResolvedLanguage) -> NSView {
        let box = ThemedSurfaceView(
            fillColor: Theme.guideCardBackground,
            strokeColor: Theme.rowBorder,
            cornerRadius: 10
        )
        box.translatesAutoresizingMaskIntoConstraints = false

        let inner = NSStackView()
        inner.orientation = .vertical
        inner.alignment = .leading
        inner.spacing = 8
        inner.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(inner)

        let titleLabel = makeLabel(heading, size: 16, weight: .bold, color: Theme.accentText)
        inner.addArrangedSubview(titleLabel)
        titleLabel.widthAnchor.constraint(equalTo: inner.widthAnchor).isActive = true

        var elapsed = 0
        for step in routine.steps {
            let stepHead = makeLabel(
                "\(formatClock(elapsed))–\(formatClock(elapsed + step.seconds))  \(step.title.text(for: language))",
                size: 13,
                weight: .semibold
            )
            let stepBody = makeLabel(step.instruction.text(for: language), size: 12.5, color: Theme.secondaryText)

            let pair = NSStackView(views: [stepHead, stepBody])
            pair.orientation = .vertical
            pair.alignment = .leading
            pair.spacing = 2
            pair.translatesAutoresizingMaskIntoConstraints = false
            stepHead.widthAnchor.constraint(equalTo: pair.widthAnchor).isActive = true
            stepBody.widthAnchor.constraint(equalTo: pair.widthAnchor).isActive = true

            inner.addArrangedSubview(pair)
            pair.widthAnchor.constraint(equalTo: inner.widthAnchor).isActive = true
            elapsed += step.seconds
        }

        NSLayoutConstraint.activate([
            inner.topAnchor.constraint(equalTo: box.topAnchor, constant: 12),
            inner.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 14),
            inner.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -14),
            inner.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -12),
        ])
        return box
    }

    private func makeReferencesBox(l10n: L10n, language: ResolvedLanguage) -> NSView {
        let box = ThemedSurfaceView(
            fillColor: Theme.guideCardBackground,
            strokeColor: Theme.rowBorder,
            cornerRadius: 10
        )
        box.translatesAutoresizingMaskIntoConstraints = false

        let inner = NSStackView()
        inner.orientation = .vertical
        inner.alignment = .leading
        inner.spacing = 6
        inner.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(inner)

        let heading = makeLabel(l10n.guideReferencesHeading, size: 15, weight: .bold)
        let note = makeLabel(l10n.guideReferencesNote, size: 12.5, color: Theme.secondaryText)
        inner.addArrangedSubview(heading)
        inner.addArrangedSubview(note)
        heading.widthAnchor.constraint(equalTo: inner.widthAnchor).isActive = true
        note.widthAnchor.constraint(equalTo: inner.widthAnchor).isActive = true

        for (index, ref) in plan.references.enumerated() {
            let host = URL(string: ref.url)?.host ?? ref.url
            let button = NSButton(
                title: "↗  \(ref.name.text(for: language))  (\(host))",
                target: self,
                action: #selector(openReference(_:))
            )
            button.isBordered = false
            button.alignment = .left
            button.contentTintColor = .linkColor
            button.font = .systemFont(ofSize: 13, weight: .medium)
            button.tag = index
            button.translatesAutoresizingMaskIntoConstraints = false
            inner.addArrangedSubview(button)
        }

        NSLayoutConstraint.activate([
            inner.topAnchor.constraint(equalTo: box.topAnchor, constant: 12),
            inner.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 14),
            inner.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -14),
            inner.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -12),
        ])
        return box
    }

    @objc private func openReference(_ sender: NSButton) {
        let index = sender.tag
        guard index >= 0, index < plan.references.count,
              let url = URL(string: plan.references[index].url) else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    @objc private func openMarkdownFile() {
        let l10n = L10n(lang: currentLanguage)
        if let url = Bundle.main.url(forResource: l10n.guideResourceBasename, withExtension: "md")
            ?? Bundle.main.url(forResource: "GUIDE.en", withExtension: "md")
            ?? Bundle.main.url(forResource: "GUIDE.zh-CN", withExtension: "md") {
            NSWorkspace.shared.open(url)
        }
    }
}
