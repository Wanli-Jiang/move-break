import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

guard CommandLine.arguments.count == 2 else {
    fputs("Usage: make-icon <output.iconset>\n", stderr)
    exit(2)
}

let outputDir = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

func renderIcon(pixels: Int) -> CGImage {
    let size = CGFloat(pixels)
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let ctx = CGContext(
        data: nil,
        width: pixels,
        height: pixels,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        fatalError("Failed to create CGContext")
    }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high

    // Standard macOS rounded-square canvas margin (~10% inset on each side)
    let inset = size * 0.098
    let box = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let cornerRadius = box.width * 0.225
    let roundedPath = CGPath(roundedRect: box, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Warm sunlit amber gradient background
    ctx.saveGState()
    ctx.addPath(roundedPath)
    ctx.clip()

    let colors = [
        CGColor(colorSpace: colorSpace, components: [0.99, 0.78, 0.27, 1.0])!,
        CGColor(colorSpace: colorSpace, components: [0.92, 0.54, 0.14, 1.0])!,
    ] as CFArray
    let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0])!
    ctx.drawLinearGradient(
        gradient,
        start: CGPoint(x: box.midX, y: box.maxY),
        end: CGPoint(x: box.midX, y: box.minY),
        options: []
    )

    // Subtle inner top highlight for depth
    ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1.0, 0.96, 0.82, 0.45])!)
    ctx.setLineWidth(max(1.0, size * 0.012))
    ctx.addPath(roundedPath)
    ctx.strokePath()
    ctx.restoreGState()

    let center = CGPoint(x: size * 0.5, y: size * 0.5)

    // Subtle hourly cycle arc (10-min break arc emphasized)
    let ringRadius = box.width * 0.365
    let ringWidth = max(1.2, box.width * 0.048)

    ctx.setLineCap(.round)
    ctx.setLineWidth(ringWidth)

    // Soft full cycle ring
    ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.28])!)
    ctx.addArc(center: center, radius: ringRadius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.strokePath()

    // Highlighted 10-minute segment (top-right 60-degree arc)
    ctx.setStrokeColor(CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.92])!)
    ctx.addArc(
        center: center,
        radius: ringRadius,
        startAngle: .pi / 2,
        endAngle: .pi / 2 - .pi / 3,
        clockwise: true
    )
    ctx.strokePath()

    // Crisp minimalist walking figure centered inside the ring
    let s = box.width
    func pt(_ nx: CGFloat, _ ny: CGFloat) -> CGPoint {
        CGPoint(x: box.minX + nx * s, y: box.minY + ny * s)
    }

    let white = CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 0.98])!
    ctx.setFillColor(white)
    ctx.setStrokeColor(white)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    // Head
    let headRadius = s * 0.056
    let headCenter = pt(0.535, 0.675)
    ctx.fillEllipse(in: CGRect(
        x: headCenter.x - headRadius,
        y: headCenter.y - headRadius,
        width: headRadius * 2,
        height: headRadius * 2
    ))

    // Torso
    ctx.setLineWidth(max(1.5, s * 0.064))
    ctx.beginPath()
    ctx.move(to: pt(0.505, 0.585))
    ctx.addLine(to: pt(0.470, 0.440))
    ctx.strokePath()

    // Arms (natural walking stride)
    ctx.setLineWidth(max(1.2, s * 0.048))
    ctx.beginPath()
    ctx.move(to: pt(0.390, 0.485))
    ctx.addLine(to: pt(0.495, 0.565))
    ctx.addLine(to: pt(0.585, 0.515))
    ctx.addLine(to: pt(0.625, 0.455))
    ctx.strokePath()

    // Legs (forward & back stride)
    ctx.setLineWidth(max(1.3, s * 0.054))
    ctx.beginPath()
    ctx.move(to: pt(0.470, 0.440))
    ctx.addLine(to: pt(0.545, 0.355))
    ctx.addLine(to: pt(0.585, 0.275))
    ctx.strokePath()

    ctx.beginPath()
    ctx.move(to: pt(0.470, 0.440))
    ctx.addLine(to: pt(0.425, 0.350))
    ctx.addLine(to: pt(0.370, 0.285))
    ctx.strokePath()

    return ctx.makeImage()!
}

let entries: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]

for (filename, pixels) in entries {
    let image = renderIcon(pixels: pixels)
    let destURL = outputDir.appendingPathComponent(filename)
    guard let dest = CGImageDestinationCreateWithURL(destURL as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        fatalError("Failed to create PNG destination for \(filename)")
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else {
        fatalError("Failed to write \(filename)")
    }
}
