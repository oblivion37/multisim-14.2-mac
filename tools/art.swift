// Draws the app icon and the background of the disk image.
// usage: art icon FOLDER.iconset | art background FILE.png | art volume FILE.png
//
// Copyright (C) 2026  the Multisim 14.2 for Mac contributors
// GNU General Public License, version 3 or later. See the LICENSE file.

import AppKit

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

func png(width: Int, height: Int, points: NSSize, _ draw: () -> Void) -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8,
                                  samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                  bytesPerRow: 0, bitsPerPixel: 0)!
    bitmap.size = points
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    NSGraphicsContext.current?.imageInterpolation = .high
    draw()
    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])!
}

/// A chip with a signal running through it, on a 1024-point canvas.
func drawIcon() {
    let plate = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
    shadow.shadowBlurRadius = 24
    shadow.shadowOffset = NSSize(width: 0, height: -10)
    shadow.set()
    color(0x1B4E6B).setFill()
    plate.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting: color(0x2F9E9A), ending: color(0x153E63))!.draw(in: plate, angle: -90)

    // Pins
    color(0xDDE7EE).setFill()
    for i in 0..<5 {
        let y = 322 + CGFloat(i) * 84
        NSBezierPath(roundedRect: NSRect(x: 208, y: y, width: 110, height: 40), xRadius: 14, yRadius: 14).fill()
        NSBezierPath(roundedRect: NSRect(x: 706, y: y, width: 110, height: 40), xRadius: 14, yRadius: 14).fill()
    }
    // Body
    let body = NSBezierPath(roundedRect: NSRect(x: 290, y: 270, width: 444, height: 484), xRadius: 46, yRadius: 46)
    NSGradient(starting: color(0x26313B), ending: color(0x11181F))!.draw(in: body, angle: -90)
    color(0x4A5863).setFill()
    NSBezierPath(ovalIn: NSRect(x: 326, y: 672, width: 44, height: 44)).fill()
    // Signal
    let signal = NSBezierPath()
    for step in 0...120 {
        let t = CGFloat(step) / 120
        let point = NSPoint(x: 342 + t * 340, y: 500 + sin(t * 4 * .pi) * 96)
        step == 0 ? signal.move(to: point) : signal.line(to: point)
    }
    signal.lineWidth = 30
    signal.lineCapStyle = .round
    signal.lineJoinStyle = .round
    color(0xFFC94D).setStroke()
    signal.stroke()
}

let points = NSSize(width: 640, height: 400)

func drawBackground() {
    NSGradient(starting: color(0xF6F9FB), ending: color(0xDDE8EF))!.draw(in: NSRect(origin: .zero, size: points), angle: -90)
    func text(_ string: String, y: CGFloat, size: CGFloat, weight: NSFont.Weight, _ ink: NSColor) {
        let line = NSAttributedString(string: string, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: ink])
        line.draw(at: NSPoint(x: (points.width - line.size().width) / 2, y: y))
    }
    text("Drag Multisim 14.2 to Applications", y: 328, size: 20, weight: .semibold, color(0x1D3A4F))
    text("Then open it from there", y: 302, size: 14, weight: .regular, color(0x4A6578))
    // Shown here because the app cannot explain it before macOS lets it open.
    text("If macOS blocks it: System Settings > Privacy & Security > Open Anyway", y: 62, size: 12, weight: .regular, color(0x4A6578))
    // Arrow between the two icons
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: 268, y: 205))
    arrow.line(to: NSPoint(x: 366, y: 205))
    arrow.move(to: NSPoint(x: 344, y: 227))
    arrow.line(to: NSPoint(x: 368, y: 205))
    arrow.line(to: NSPoint(x: 344, y: 183))
    arrow.lineWidth = 7
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    color(0x2F8F95).setStroke()
    arrow.stroke()
}

let arguments = CommandLine.arguments
guard arguments.count == 3 else { fatalError("usage: art icon|background OUTPUT") }
let output = URL(fileURLWithPath: arguments[2])
switch arguments[1] {
case "icon":
    try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
    for size in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let pixels = size * scale
            let data = png(width: pixels, height: pixels, points: NSSize(width: 1024, height: 1024), drawIcon)
            try data.write(to: output.appendingPathComponent("icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"))
        }
    }
case "background":
    try png(width: 1280, height: 800, points: points, drawBackground).write(to: output)
default:
    fatalError("unknown picture")
}
