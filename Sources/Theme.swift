import AppKit

enum Theme {
    private static func dynamic(light: NSColor, dark: NSColor) -> NSColor {
        NSColor(name: nil) { appearance in
            let match = appearance.bestMatch(from: [.darkAqua, .aqua])
            return match == .darkAqua ? dark : light
        }
    }

    static let panelBackground = dynamic(
        light: NSColor(calibratedRed: 1.00, green: 0.96, blue: 0.86, alpha: 1.0),
        dark: NSColor(calibratedRed: 0.13, green: 0.12, blue: 0.10, alpha: 1.0)
    )

    static let rowBackground = dynamic(
        light: NSColor.white.withAlphaComponent(0.76),
        dark: NSColor(calibratedRed: 0.19, green: 0.18, blue: 0.15, alpha: 0.96)
    )

    static let rowActiveBackground = dynamic(
        light: NSColor(calibratedRed: 0.97, green: 0.81, blue: 0.39, alpha: 1.0),
        dark: NSColor(calibratedRed: 0.33, green: 0.25, blue: 0.09, alpha: 1.0)
    )

    static let rowBorder = dynamic(
        light: NSColor(calibratedRed: 0.82, green: 0.74, blue: 0.56, alpha: 0.55),
        dark: NSColor(calibratedRed: 0.31, green: 0.29, blue: 0.24, alpha: 0.70)
    )

    static let rowActiveBorder = dynamic(
        light: NSColor(calibratedRed: 0.78, green: 0.55, blue: 0.08, alpha: 0.95),
        dark: NSColor(calibratedRed: 0.88, green: 0.67, blue: 0.24, alpha: 0.95)
    )

    static let primaryText = dynamic(
        light: NSColor(calibratedRed: 0.20, green: 0.16, blue: 0.10, alpha: 1.0),
        dark: NSColor(calibratedRed: 0.95, green: 0.93, blue: 0.89, alpha: 1.0)
    )

    static let secondaryText = dynamic(
        light: NSColor(calibratedRed: 0.40, green: 0.33, blue: 0.24, alpha: 1.0),
        dark: NSColor(calibratedRed: 0.75, green: 0.71, blue: 0.64, alpha: 1.0)
    )

    static let accentText = dynamic(
        light: NSColor(calibratedRed: 0.55, green: 0.34, blue: 0.00, alpha: 1.0),
        dark: NSColor(calibratedRed: 0.96, green: 0.78, blue: 0.36, alpha: 1.0)
    )

    static let guideCardBackground = dynamic(
        light: NSColor(calibratedRed: 0.97, green: 0.95, blue: 0.90, alpha: 1.0),
        dark: NSColor(calibratedRed: 0.17, green: 0.16, blue: 0.14, alpha: 1.0)
    )

    static let statusBannerBackground = dynamic(
        light: NSColor(calibratedRed: 0.98, green: 0.94, blue: 0.83, alpha: 1.0),
        dark: NSColor(calibratedRed: 0.20, green: 0.18, blue: 0.13, alpha: 1.0)
    )
}

final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

final class ThemedSurfaceView: NSView {
    var fillColor: NSColor {
        didSet { needsDisplay = true }
    }
    var strokeColor: NSColor? {
        didSet { needsDisplay = true }
    }
    var cornerRadius: CGFloat {
        didSet { needsDisplay = true }
    }
    var strokeWidth: CGFloat {
        didSet { needsDisplay = true }
    }

    init(
        fillColor: NSColor,
        strokeColor: NSColor? = nil,
        cornerRadius: CGFloat = 10,
        strokeWidth: CGFloat = 1
    ) {
        self.fillColor = fillColor
        self.strokeColor = strokeColor
        self.cornerRadius = cornerRadius
        self.strokeWidth = strokeWidth
        super.init(frame: .zero)
        wantsLayer = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        guard let layer = layer else { return }
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer.cornerRadius = cornerRadius
            layer.backgroundColor = fillColor.cgColor
            if let stroke = strokeColor {
                layer.borderColor = stroke.cgColor
                layer.borderWidth = strokeWidth
            } else {
                layer.borderColor = nil
                layer.borderWidth = 0
            }
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
}

final class StepRowView: NSView {
    let titleLabel: NSTextField
    let instructionLabel: NSTextField

    var isActive: Bool = false {
        didSet {
            titleLabel.font = .systemFont(ofSize: 15, weight: isActive ? .bold : .semibold)
            needsDisplay = true
        }
    }

    init(title: String, instruction: String) {
        titleLabel = NSTextField(wrappingLabelWithString: title)
        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        titleLabel.textColor = Theme.primaryText
        titleLabel.alignment = .left
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        instructionLabel = NSTextField(wrappingLabelWithString: instruction)
        instructionLabel.font = .systemFont(ofSize: 13, weight: .regular)
        instructionLabel.textColor = Theme.secondaryText
        instructionLabel.alignment = .left
        instructionLabel.translatesAutoresizingMaskIntoConstraints = false
        instructionLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true

        addSubview(titleLabel)
        addSubview(instructionLabel)

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 13),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -13),

            instructionLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 3),
            instructionLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 13),
            instructionLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -13),
            instructionLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        guard let layer = layer else { return }
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer.cornerRadius = 10
            layer.backgroundColor = (isActive ? Theme.rowActiveBackground : Theme.rowBackground).cgColor
            layer.borderColor = (isActive ? Theme.rowActiveBorder : Theme.rowBorder).cgColor
            layer.borderWidth = isActive ? 1.5 : 1.0
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
}

func makeLabel(
    _ text: String,
    size: CGFloat,
    weight: NSFont.Weight = .regular,
    color: NSColor = Theme.primaryText,
    alignment: NSTextAlignment = .left
) -> NSTextField {
    let field = NSTextField(wrappingLabelWithString: text)
    field.font = .systemFont(ofSize: size, weight: weight)
    field.textColor = color
    field.alignment = alignment
    field.translatesAutoresizingMaskIntoConstraints = false
    field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    return field
}

func activeUserScreen() -> NSScreen {
    let mouse = NSEvent.mouseLocation
    if let hovered = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) {
        return hovered
    }
    return NSScreen.main ?? NSScreen.screens[0]
}

func positionWindow(_ window: NSWindow, on screen: NSScreen, maxWidth: CGFloat, maxHeight: CGFloat, minWidth: CGFloat = 460, minHeight: CGFloat = 340) {
    let visible = screen.visibleFrame
    let width = min(maxWidth, max(minWidth, visible.width - 60))
    let height = min(maxHeight, max(minHeight, visible.height - 70))
    let x = visible.origin.x + floor((visible.width - width) / 2)
    let y = visible.origin.y + floor((visible.height - height) / 2)
    window.setFrame(NSRect(x: x, y: y, width: width, height: height), display: true)
}
