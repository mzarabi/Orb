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
    var sparkBottom: Double = 0
    var attention: Attention?
    var palette: AlertPalette

    init(store: MetricsStore, preferences: Preferences) {
        mode = preferences.displayMode
        metric = preferences.metric
        level = OrbLevel.fill(for: store.smoothedCPU ?? 0)
        sparkFloor = 10_000
        attention = store.attention
        palette = store.alertPalette
        switch metric {
        case .cpu:
            text = store.smoothedCPU.map(Format.percent) ?? "–"
            spark = store.cpuHistory.suffix(MetricsStore.sparkLength)
            sparkCeiling = 1
        case .memory:
            text = store.memory.map { Format.percent($0.fraction) } ?? "–"
            spark = store.memoryHistory.suffix(MetricsStore.sparkLength)
            sparkCeiling = 1
        case .temperature:
            text = store.temperature.map { Format.degrees($0.average) } ?? "–"
            spark = store.temperatureHistory.suffix(MetricsStore.sparkLength)
            sparkCeiling = 100
            sparkBottom = 30
        case .network, .disk:
            text = store.smoothedDown.map { "↓" + Format.compactRate($0, unit: store.networkUnit) } ?? "–"
            spark = store.downHistory.suffix(MetricsStore.sparkLength)
            sparkCeiling = nil
        }
        if let attention {
            // While something needs attention, say what it is, in every mode: the color is
            // never the only cue.
            text = Self.attentionText(attention, store: store)
            spark = []
            level = attention.reason == .cpu ? 1 : level
            return
        }
        // Only what's drawn counts for redrawing: in glyph mode the text and graph don't matter.
        if mode != .number { text = "" }
        if mode != .spark { spark = [] }
    }

    private static func attentionText(_ attention: Attention, store: MetricsStore) -> String {
        switch attention.reason {
        case .cpu: store.smoothedCPU.map(Format.percent) ?? "CPU"
        case .memory: "Mem"
        case .thermal: store.temperature.map { Format.degrees($0.average) } ?? "Hot"
        }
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
        let textWidth: CGFloat = state.metric == .network && state.attention == nil ? 44 : 33
        let showsText = state.mode == .number || state.attention != nil
        let width: CGFloat = if showsText {
            glyphSize + spacing + textWidth
        } else if state.mode == .spark {
            glyphSize + spacing + sparkSize.width
        } else {
            glyphSize
        }
        // Attention is drawn in color, so it can't be a template image. The system colors
        // resolve against the menu bar's own appearance when the image is drawn.
        let color: NSColor = switch state.attention?.severity {
        case nil: .black
        case .warning: state.palette.warningNS
        case .critical: state.palette.criticalNS
        }
        let image = NSImage(size: NSSize(width: width, height: height), flipped: false) { _ in
            color.set()
            drawOrb(in: CGRect(x: 0, y: (height - glyphSize) / 2, width: glyphSize, height: glyphSize), level: state.level)
            let x = glyphSize + spacing
            if showsText {
                drawText(state.text, color: color, in: CGRect(x: x, y: 0, width: textWidth, height: height))
            } else if state.mode == .spark {
                drawSpark(state, in: CGRect(x: x, y: (height - sparkSize.height) / 2,
                                            width: sparkSize.width, height: sparkSize.height))
            }
            return true
        }
        image.isTemplate = state.attention == nil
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

    private static func drawText(_ text: String, color: NSColor, in rect: CGRect) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .right
        paragraph.lineBreakMode = .byClipping
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: paragraph]
        let size = (text as NSString).size(withAttributes: attributes)
        (text as NSString).draw(in: CGRect(x: rect.minX, y: rect.midY - size.height / 2, width: rect.width, height: size.height),
                                withAttributes: attributes)
    }

    private static func drawSpark(_ state: MenuBarState, in rect: CGRect) {
        let values = state.spark
        guard values.count > 1 else { return }
        let bottom = state.sparkBottom
        let top = state.sparkCeiling ?? max(values.max() ?? 0, state.sparkFloor)
        guard top > bottom else { return }
        let step = rect.width / CGFloat(MetricsStore.sparkLength - 1)
        let startX = rect.maxX - step * CGFloat(values.count - 1)
        let path = NSBezierPath()
        path.lineWidth = 1.3
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        for (index, value) in values.enumerated() {
            let point = CGPoint(x: startX + step * CGFloat(index),
                                y: rect.minY + rect.height * CGFloat(min(max((value - bottom) / (top - bottom), 0), 1)))
            if index == 0 { path.move(to: point) } else { path.line(to: point) }
        }
        path.stroke()
    }
}
