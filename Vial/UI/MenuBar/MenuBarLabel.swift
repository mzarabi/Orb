import AppKit

/// Everything the menu bar item shows, as plain values.
struct MenuBarState: Equatable {
    var cpuLevel: Double
    /// How full the memory tube is.
    var memoryLevel: Double
    var attention: Attention?
    var palette: AlertPalette

    init(store: MetricsStore) {
        cpuLevel = TubeLevel.fill(for: store.smoothedCPU ?? 0)
        memoryLevel = TubeLevel.tube(for: store.memory?.fraction ?? 0)
        attention = store.attention
        palette = store.alertPalette
    }
}

/// Draws the menu bar item with AppKit: two tubes, CPU on the left and memory on the right, each
/// with liquid inside. Calm, it's a template image, drawn in black, so macOS tints it like every
/// other menu bar icon. In an alert the tube that needs attention changes color and says nothing
/// else. (SwiftUI's ImageRenderer would be simpler but costs a GPU render pass for every update.)
enum MenuBarImage {
    static let height: CGFloat = 18
    static let tubeSize = CGSize(width: 10, height: 17)
    static let tubeGap: CGFloat = 4
    static let width = tubeSize.width * 2 + tubeGap

    /// `motion` is where the tubes are mid-animation. Without it they're drawn at rest.
    static func image(for state: MenuBarState, motion: TubeMotion? = nil) -> NSImage {
        let motion = motion ?? TubeMotion(cpu: state.cpuLevel, memory: state.memoryLevel)
        // Attention is drawn in color, so it can't be a template image. The system colors
        // resolve against the menu bar's own appearance when the image is drawn.
        let alert: NSColor = switch state.attention?.severity {
        case nil: .black
        case .warning: state.palette.warningNS
        case .critical: state.palette.criticalNS
        }
        // Only the tube that needs attention changes color: CPU, memory, or both for heat. The
        // other is drawn in the menu bar's usual color.
        let calm: NSColor = state.attention == nil ? .black : .labelColor
        let colors: [NSColor] = switch state.attention?.reason {
        case nil, .thermal: [alert, alert]
        case .cpu: [alert, calm]
        case .memory: [calm, alert]
        }
        let image = NSImage(size: NSSize(width: width, height: height), flipped: false) { _ in
            drawTubes(motion, colors: colors, height: height)
            return true
        }
        image.isTemplate = state.attention == nil
        return image
    }

    /// CPU and memory as two capsules, each with liquid inside, CPU on the left.
    private static func drawTubes(_ motion: TubeMotion, colors: [NSColor], height: CGFloat) {
        for (index, level) in [motion.cpu, motion.memory].enumerated() {
            let rect = CGRect(x: CGFloat(index) * (tubeSize.width + tubeGap), y: (height - tubeSize.height) / 2,
                              width: tubeSize.width, height: tubeSize.height)
            colors[index].set()
            let lineWidth: CGFloat = 1.5
            let outline = rect.insetBy(dx: lineWidth / 2, dy: lineWidth / 2)
            let ring = NSBezierPath(roundedRect: outline, xRadius: outline.width / 2, yRadius: outline.width / 2)
            ring.lineWidth = lineWidth
            ring.stroke()

            let inner = rect.insetBy(dx: 2.4, dy: 2.4)
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(roundedRect: inner, xRadius: inner.width / 2, yRadius: inner.width / 2).addClip()
            fillLiquid(in: inner, level: level, wobble: motion.wobble)
            NSGraphicsContext.restoreGraphicsState()
        }
    }

    /// Liquid up to `level` of `inner`'s height with a gentle wave on top. The caller clips it.
    private static func fillLiquid(in inner: CGRect, level: Double, wobble: Double = 1) {
        let level = min(max(level, 0), 1)
        let top = inner.minY + inner.height * level
        let amplitude = level >= 1 ? 0 : inner.height * 0.08 * wobble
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
    }
}
