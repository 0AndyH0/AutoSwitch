// swift Tools/BuildIcon.swift .build/AutoSwitch.iconset
import AppKit

let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

func color(_ rgb: UInt, alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(rgb >> 16) / 255,
            green: CGFloat((rgb >> 8) & 255) / 255,
            blue: CGFloat(rgb & 255) / 255, alpha: alpha)
}

func arrow() {
    let path = NSBezierPath()
    path.move(to: NSPoint(x: 603, y: 756))
    path.curve(to: NSPoint(x: 751, y: 612),
               controlPoint1: NSPoint(x: 690, y: 756),
               controlPoint2: NSPoint(x: 751, y: 695))
    path.move(to: NSPoint(x: 689, y: 665))
    path.line(to: NSPoint(x: 751, y: 603))
    path.line(to: NSPoint(x: 813, y: 665))
    path.lineCapStyle = .round
    path.lineJoinStyle = .round
    path.lineWidth = 40
    NSColor.white.withAlphaComponent(0.94).setStroke()
    path.stroke()
}

func key(_ rect: NSRect, letter: String, font: NSFont, ink: NSColor) {
    let shape = NSBezierPath(roundedRect: rect, xRadius: 84, yRadius: 84)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0x030B70, alpha: 0.38)
    shadow.shadowBlurRadius = 31
    shadow.shadowOffset = .init(width: 0, height: -21)
    shadow.set()
    color(0xB5C6FC).setFill()
    NSBezierPath(roundedRect: rect.offsetBy(dx: 0, dy: -13), xRadius: 84, yRadius: 84).fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting: .white, ending: color(0xE2EDFF))!.draw(in: shape, angle: -72)
    shape.lineWidth = 5
    NSColor.white.withAlphaComponent(0.74).setStroke()
    shape.stroke()
    let glyphs = NSBezierPath()
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: letter, attributes: [.font: font]))
    for run in CTLineGetGlyphRuns(line) as! [CTRun] {
        let attributes = CTRunGetAttributes(run) as NSDictionary
        let f = attributes[kCTFontAttributeName] as! CTFont
        var glyph = CGGlyph()
        CTRunGetGlyphs(run, CFRange(location: 0, length: 1), &glyph)
        if let outline = CTFontCreatePathForGlyph(f, glyph, nil) {
            glyphs.append(NSBezierPath(cgPath: outline))
        }
    }
    var transform = AffineTransform()
    transform.translate(x: rect.midX - glyphs.bounds.midX, y: rect.midY - glyphs.bounds.midY)
    glyphs.transform(using: transform)
    ink.setFill()
    glyphs.fill()
}

func render(pixels: Int, filename: String) throws {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                                  bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                  colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let gc = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = gc
    let factor = CGFloat(pixels) / 1024
    gc.cgContext.scaleBy(x: factor, y: factor)
    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824),
                            xRadius: 190, yRadius: 190)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0x091954, alpha: 0.34)
    shadow.shadowBlurRadius = 28 * factor
    shadow.shadowOffset = NSSize(width: 0, height: -17 * factor)
    shadow.set()
    color(0x3C5FF6).setFill()
    tile.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(colors: [color(0x2DBDFC), color(0x2076FC), color(0x5540DB)])!
        .draw(in: tile, angle: -57)
    tile.lineWidth = 7
    NSColor.white.withAlphaComponent(0.26).setStroke()
    tile.stroke()
    arrow()
    NSGraphicsContext.saveGraphicsState()
    gc.cgContext.translateBy(x: 1024, y: 1024)
    gc.cgContext.rotate(by: .pi)
    arrow()
    NSGraphicsContext.restoreGraphicsState()
    key(NSRect(x: 194, y: 485, width: 346, height: 346), letter: "中",
        font: NSFont(name: "PingFangSC-Semibold", size: 250) ?? .boldSystemFont(ofSize: 250), ink: color(0x126EF0))
    key(NSRect(x: 484, y: 204, width: 346, height: 346), letter: "A",
        font: NSFont.systemFont(ofSize: 284, weight: .bold), ink: color(0x413FCE))
    NSGraphicsContext.restoreGraphicsState()
    try bitmap.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(filename))
}

for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        try render(pixels: size * scale, filename: "icon_\(size)x\(size)\(scale == 1 ? "" : "@2x").png")
    }
}
