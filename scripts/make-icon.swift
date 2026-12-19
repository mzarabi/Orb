// Renders the app icon PNGs into the asset catalog: a glass orb, partly filled with blue
// liquid, on a cobalt tile.
// Usage: swift scripts/make-icon.swift
import AppKit

let output = URL(filePath: "Orb/Resources/Assets.xcassets/AppIcon.appiconset")

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func gradient(_ stops: [(CGColor, CGFloat)]) -> CGGradient {
    CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: stops.map(\.0) as CFArray,
               locations: stops.map(\.1))!
}

/// Draws the tile and the orb on a 128 grid with y pointing down, like the design mockup.
func drawTile(_ cg: CGContext) {
    // Tile.
    cg.drawLinearGradient(gradient([(color(0x34508C), 0), (color(0x152447), 1)]),
                          start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: 128), options: [])

    // The orb's shadow on the tile.
    cg.setFillColor(color(0x000000, 0.3))
    cg.fillEllipse(in: CGRect(x: 34, y: 103, width: 60, height: 10))

    // The glass sphere: mostly clear, so the tile shows through, and brighter at the edge.
    let sphere = CGRect(x: 24, y: 24, width: 80, height: 80)
    cg.saveGState()
    cg.addEllipse(in: sphere)
    cg.clip()
    cg.drawRadialGradient(gradient([(color(0xFFFFFF, 0.5), 0), (color(0xC8D8F4, 0.2), 0.6), (color(0xE3EEFF, 0.55), 1)]),
                          startCenter: CGPoint(x: 56, y: 52), startRadius: 0,
                          endCenter: CGPoint(x: 56, y: 52), endRadius: 60, options: [.drawsAfterEndLocation])
    cg.restoreGState()

    // The liquid, with a wave on its surface.
    let surface = CGMutablePath()
    surface.move(to: CGPoint(x: 20, y: 70))
    surface.addQuadCurve(to: CGPoint(x: 64, y: 70), control: CGPoint(x: 42, y: 62))
    surface.addQuadCurve(to: CGPoint(x: 108, y: 70), control: CGPoint(x: 86, y: 78))
    let liquid = surface.mutableCopy()!
    liquid.addLine(to: CGPoint(x: 108, y: 110))
    liquid.addLine(to: CGPoint(x: 20, y: 110))
    liquid.closeSubpath()

    cg.saveGState()
    cg.addEllipse(in: CGRect(x: 26, y: 26, width: 76, height: 76))
    cg.clip()
    cg.addPath(liquid)
    cg.clip()
    cg.drawLinearGradient(gradient([(color(0x6FC3FF), 0), (color(0x3A63F0), 1)]),
                          start: CGPoint(x: 0, y: 62), end: CGPoint(x: 0, y: 102), options: [])
    cg.resetClip()
    cg.addEllipse(in: CGRect(x: 26, y: 26, width: 76, height: 76))
    cg.clip()
    cg.addPath(surface)
    cg.setStrokeColor(color(0xBFE6FF, 0.9))
    cg.setLineWidth(2)
    cg.strokePath()
    cg.restoreGState()

    // The sphere's rim and its highlight.
    cg.addEllipse(in: sphere)
    cg.setStrokeColor(color(0xFFFFFF, 0.9))
    cg.setLineWidth(1.5)
    cg.strokePath()

    cg.saveGState()
    cg.translateBy(x: 50, y: 44)
    cg.rotate(by: -25 * .pi / 180)
    cg.setFillColor(color(0xFFFFFF, 0.85))
    cg.fillEllipse(in: CGRect(x: -14, y: -8, width: 28, height: 16))
    cg.restoreGState()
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
