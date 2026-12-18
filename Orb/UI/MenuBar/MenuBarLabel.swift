import AppKit

/// Everything the menu bar item shows, as plain values.
struct MenuBarState: Equatable {
    var mode: DisplayMode
    var metric: MetricKind
    var level: Double
    var text: String
    var spark: [Double]
    var sparkCeiling: Double?
    var sparkFloor: Double

    init(store: MetricsStore, preferences: Preferences) {
        mode = preferences.displayMode
        metric = preferences.metric
        level = OrbLevel.fill(for: store.smoothedCPU ?? 0)
        sparkFloor = 10_000
        switch metric {
        case .cpu:
            text = store.smoothedCPU.map(Format.percent) ?? "–"
            spark = store.cpuHistory.suffix(MetricsStore.sparkLength)
            sparkCeiling = 1
        case .memory:
            text = store.memory.map { Format.percent($0.fraction) } ?? "–"
            spark = store.memoryHistory.suffix(MetricsStore.sparkLength)
            sparkCeiling = 1
        case .network:
            text = store.smoothedDown.map { "↓" + Format.compactRate($0) } ?? "–"
            spark = store.downHistory.suffix(MetricsStore.sparkLength)
            sparkCeiling = nil
        }
        // Only what's drawn counts for redrawing: in glyph mode the text and graph don't matter.
        if mode != .number { text = "" }
        if mode != .spark { spark = [] }
    }
}

/// Draws the menu bar item with AppKit. It's a template image, drawn in black, so macOS tints
/// it like every other menu bar icon. Each mode has a fixed width so the item never jumps.
/// (SwiftUI's ImageRenderer would be simpler but costs a GPU render pass for every update.)
enum MenuBarImage {
    static let height: CGFloat = 18
    static let glyphSize: CGFloat = 15
    static let spacing: CGFloat = 4
    static let sparkSize = CGSize(width: 30, height: 11)
    static let font = NSFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)

    static func image(for state: MenuBarState) -> NSImage {
        let textWidth: CGFloat = state.metric == .network ? 44 : 33
        let width: CGFloat = switch state.mode {
        case .glyph: glyphSize
        case .number: glyphSize + spacing + textWidth
        case .spark: glyphSize + spacing + sparkSize.width
        }
        let image = NSImage(size: NSSize(width: width, height: height), flipped: false) { _ in
            NSColor.black.set()
            drawOrb(in: CGRect(x: 0, y: (height - glyphSize) / 2, width: glyphSize, height: glyphSize), level: state.level)
            let x = glyphSize + spacing
            switch state.mode {
            case .glyph:
                break
            case .number:
                drawText(state.text, in: CGRect(x: x, y: 0, width: textWidth, height: height))
            case .spark:
                drawSpark(state, in: CGRect(x: x, y: (height - sparkSize.height) / 2,
                                            width: sparkSize.width, height: sparkSize.height))
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func drawOrb(in rect: CGRect, level: Double) {
        let lineWidth: CGFloat = 1.5
        let ring = NSBezierPath(ovalIn: rect.insetBy(dx: lineWidth / 2, dy: lineWidth / 2))
        ring.lineWidth = lineWidth
        ring.stroke()

        let inner = rect.insetBy(dx: rect.width * 0.16, dy: rect.height * 0.16)
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(ovalIn: inner).addClip()
        let level = min(max(level, 0), 1)
        let top = inner.minY + inner.height * level
        let amplitude = level >= 1 ? 0 : inner.height * 0.08
        let liquid = NSBezierPath()
        liquid.move(to: CGPoint(x: inner.minX, y: top))
        liquid.curve(to: CGPoint(x: inner.midX, y: top),
                     controlPoint: CGPoint(x: inner.minX + inner.width / 4, y: top + amplitude))
        liquid.curve(to: CGPoint(x: inner.maxX, y: top),
                     controlPoint: CGPoint(x: inner.maxX - inner.width / 4, y: top - amplitude))
        liquid.line(to: CGPoint(x: inner.maxX, y: inner.minY))
        liquid.line(to: CGPoint(x: inner.minX, y: inner.minY))
        liquid.close()
        liquid.fill()
        NSGraphicsContext.restoreGraphicsState()
    }

    private static func drawText(_ text: String, in rect: CGRect) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .right
        paragraph.lineBreakMode = .byClipping
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black, .paragraphStyle: paragraph]
        let size = (text as NSString).size(withAttributes: attributes)
        (text as NSString).draw(in: CGRect(x: rect.minX, y: rect.midY - size.height / 2, width: rect.width, height: size.height),
                                withAttributes: attributes)
    }

    private static func drawSpark(_ state: MenuBarState, in rect: CGRect) {
        let values = state.spark
        guard values.count > 1 else { return }
        let top = state.sparkCeiling ?? max(values.max() ?? 0, state.sparkFloor)
        guard top > 0 else { return }
        let step = rect.width / CGFloat(MetricsStore.sparkLength - 1)
        let startX = rect.maxX - step * CGFloat(values.count - 1)
        let path = NSBezierPath()
        path.lineWidth = 1.3
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        for (index, value) in values.enumerated() {
            let point = CGPoint(x: startX + step * CGFloat(index),
                                y: rect.minY + rect.height * CGFloat(min(max(value / top, 0), 1)))
            if index == 0 { path.move(to: point) } else { path.line(to: point) }
        }
        path.stroke()
    }
}
