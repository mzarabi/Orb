// Renders the app icon PNGs into the asset catalog: two glowing tubes leaning together into a V, one
// magenta and one orange, each partly full, on a near-black tile.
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

/// A tube leaning `degrees` about its base, half full of liquid, with a tinted glowing edge.
func drawTube(_ cg: CGContext, degrees: CGFloat, liquid: CGColor, edge: CGColor, level: CGFloat) {
    cg.saveGState()
    cg.translateBy(x: 64, y: 112)
    cg.rotate(by: degrees * .pi / 180)
    cg.translateBy(x: -64, y: -112)
    let body = CGPath(roundedRect: CGRect(x: 50, y: 14, width: 28, height: 98), cornerWidth: 14, cornerHeight: 14,
                      transform: nil)

    // Faint glass.
    cg.setFillColor(color(0xFFFFFF, 0.08))
    cg.addPath(body)
    cg.fillPath()

    // Liquid with a gentle swell on top, no highlight.
    cg.saveGState()
    cg.addPath(body)
    cg.clip()
    let top = level
    let fill = CGMutablePath()
    fill.move(to: CGPoint(x: 40, y: top))
    fill.addCurve(to: CGPoint(x: 88, y: top - 2), control1: CGPoint(x: 52, y: top - 8),
                  control2: CGPoint(x: 62, y: top + 8))
    fill.addLine(to: CGPoint(x: 88, y: 120))
    fill.addLine(to: CGPoint(x: 40, y: 120))
    fill.closeSubpath()
    cg.setFillColor(liquid)
    cg.addPath(fill)
    cg.fillPath()
    cg.restoreGState()

    // The glowing edge.
    cg.setShadow(offset: .zero, blur: 3, color: edge.copy(alpha: 0.7)!)
    cg.setStrokeColor(edge)
    cg.setLineWidth(4.5)
    cg.addPath(body)
    cg.strokePath()
    cg.restoreGState()
}

/// Draws the tile on a 128 grid with y pointing down: two tubes leaning together into a V, one for
/// CPU (magenta) and one for memory (orange), glowing on a near-black tile.
func drawTile(_ cg: CGContext) {
    cg.setFillColor(color(0x17101F))
    cg.fill(CGRect(x: 0, y: 0, width: 128, height: 128))
    cg.drawRadialGradient(gradient([(color(0xFF2E7E, 0.25), 0), (color(0xFF2E7E, 0), 1)]),
                          startCenter: CGPoint(x: 64, y: 0), startRadius: 0,
                          endCenter: CGPoint(x: 64, y: 0), endRadius: 115, options: [])
    drawTube(cg, degrees: -24, liquid: color(0xFF2E7E), edge: color(0xFF6FA5), level: 62)
    drawTube(cg, degrees: 24, liquid: color(0xFF9F2E), edge: color(0xFFC06A), level: 44)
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
