// Renders the app icon PNGs into the asset catalog: two glass tubes, partly filled with blue
// liquid, on a cobalt tile.
// Usage: swift scripts/make-icon.swift
import AppKit

let output = URL(filePath: "Vial/Resources/Assets.xcassets/AppIcon.appiconset")

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func gradient(_ stops: [(CGColor, CGFloat)]) -> CGGradient {
    CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: stops.map(\.0) as CFArray,
               locations: stops.map(\.1))!
}

/// Draws the tile and the two tubes on a 128 grid with y pointing down, like the design mockup.
func drawTile(_ cg: CGContext) {
    // Tile.
    cg.drawLinearGradient(gradient([(color(0x34508C), 0), (color(0x152447), 1)]),
                          start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: 128), options: [])

    // CPU on the left, memory on the right, each partly full.
    for (x, level) in [(CGFloat(31), CGFloat(0.5)), (CGFloat(69), CGFloat(0.74))] {
        let rect = CGRect(x: x, y: 20, width: 28, height: 88)

        // The tube's shadow on the tile.
        cg.setFillColor(color(0x000000, 0.28))
        cg.fillEllipse(in: CGRect(x: rect.minX + 2, y: rect.maxY + 1, width: rect.width - 4, height: 7))

        // The glass: mostly clear, so the tile shows through, and brighter at the edges.
        let body = CGPath(roundedRect: rect, cornerWidth: 14, cornerHeight: 14, transform: nil)
        cg.saveGState()
        cg.addPath(body)
        cg.clip()
        cg.drawLinearGradient(gradient([(color(0xFFFFFF, 0.5), 0), (color(0xC8D8F4, 0.16), 0.5), (color(0xE3EEFF, 0.42), 1)]),
                              start: CGPoint(x: rect.minX, y: 0), end: CGPoint(x: rect.maxX, y: 0), options: [])
        cg.restoreGState()

        // The liquid, with a wave across its surface.
        let inner = rect.insetBy(dx: 4, dy: 4)
        let top = inner.maxY - inner.height * level
        let surface = CGMutablePath()
        surface.move(to: CGPoint(x: inner.minX, y: top))
        surface.addQuadCurve(to: CGPoint(x: inner.midX, y: top), control: CGPoint(x: inner.minX + inner.width / 4, y: top - 4))
        surface.addQuadCurve(to: CGPoint(x: inner.maxX, y: top), control: CGPoint(x: inner.maxX - inner.width / 4, y: top + 4))
        let liquid = surface.mutableCopy()!
        liquid.addLine(to: CGPoint(x: inner.maxX, y: inner.maxY))
        liquid.addLine(to: CGPoint(x: inner.minX, y: inner.maxY))
        liquid.closeSubpath()

        cg.saveGState()
        cg.addPath(CGPath(roundedRect: inner, cornerWidth: 10, cornerHeight: 10, transform: nil))
        cg.clip()
        cg.addPath(liquid)
        cg.clip()
        cg.drawLinearGradient(gradient([(color(0x7FC4FF), 0), (color(0x2F7BEA), 1)]),
                              start: CGPoint(x: 0, y: top), end: CGPoint(x: 0, y: inner.maxY), options: [])
        cg.restoreGState()
        cg.saveGState()
        cg.addPath(CGPath(roundedRect: inner, cornerWidth: 10, cornerHeight: 10, transform: nil))
        cg.clip()
        cg.addPath(surface)
        cg.setStrokeColor(color(0xBFE6FF, 0.9))
        cg.setLineWidth(1.6)
        cg.strokePath()
        cg.restoreGState()

        // The highlight and the rim.
        cg.setFillColor(color(0xFFFFFF, 0.55))
        cg.addPath(CGPath(roundedRect: CGRect(x: rect.minX + 6, y: rect.minY + 12, width: 3, height: 30),
                          cornerWidth: 1.5, cornerHeight: 1.5, transform: nil))
        cg.fillPath()
        cg.setStrokeColor(color(0xFFFFFF, 0.6))
        cg.setLineWidth(1.6)
        cg.addPath(body)
        cg.strokePath()
    }
}

func render(pixels: Int) -> Data {
    let size = CGFloat(pixels)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    // Standard macOS icon grid: an 824/1024 rounded rectangle, centered, with a soft drop shadow.
    let inset = size * 100 / 1024
    let rect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let shape = NSBezierPath(roundedRect: rect, xRadius: rect.width * 0.225, yRadius: rect.width * 0.225)

    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
    shadow.shadowBlurRadius = size * 0.02
    shadow.shadowOffset = NSSize(width: 0, height: -size * 0.01)
    NSGraphicsContext.saveGraphicsState()
    shadow.set()
    NSColor.black.setFill()
    shape.fill()
    NSGraphicsContext.restoreGraphicsState()
    shape.addClip()

    // The design is laid out on a 128 grid spanning the tile.
    let cg = NSGraphicsContext.current!.cgContext
    cg.translateBy(x: 0, y: size)
    cg.scaleBy(x: size / 1024, y: -size / 1024)
    cg.translateBy(x: 100, y: 100)
    cg.scaleBy(x: 824 / 128, y: 824 / 128)

    drawTile(cg)

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

struct Slot { let points: Int; let scale: Int }
let slots = [16, 32, 128, 256, 512].flatMap { [Slot(points: $0, scale: 1), Slot(points: $0, scale: 2)] }

var images: [[String: String]] = []
for slot in slots {
    let name = "icon_\(slot.points)x\(slot.points)@\(slot.scale)x.png"
    try render(pixels: slot.points * slot.scale).write(to: output.appending(path: name))
    images.append(["idiom": "mac", "size": "\(slot.points)x\(slot.points)", "scale": "\(slot.scale)x", "filename": name])
}
let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
let json = try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
try json.write(to: output.appending(path: "Contents.json"))
print("Wrote \(slots.count) icons")
