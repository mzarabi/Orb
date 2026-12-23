import SwiftUI

/// A thick, glossy liquid. Its level is a heavy spring, so a change in load swells and settles
/// slowly, with a gentle overshoot rather than a splash, and its surface is one long, low swell
/// with a bright edge, like the rim of a lens. It redraws every frame, which is fine because the
/// popover only exists while it's open. With Reduce Motion it is still.
struct Water: View {
    let level: Double
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var simulator = WaterSimulator()

    var body: some View {
        if reduceMotion {
            liquid(level: level, phase: 0, amplitude: 2.5)
        } else {
            TimelineView(.animation) { timeline in
                let state = simulator.step(to: level, at: timeline.date)
                liquid(level: state.level, phase: timeline.date.timeIntervalSinceReferenceDate * 0.7,
                       amplitude: state.amplitude)
            }
        }
    }

    private func liquid(level: Double, phase: Double, amplitude: Double) -> some View {
        ZStack {
            WaterShape(level: level, phase: phase, amplitude: amplitude)
                .fill(LinearGradient(colors: [color.opacity(0.55), color.opacity(0.2)], startPoint: .top, endPoint: .bottom))
            // The bright edge where the liquid meets the air.
            WaterShape(level: level, phase: phase, amplitude: amplitude, closed: false)
                .stroke(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0.15)], startPoint: .leading, endPoint: .trailing),
                        style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        }
    }
}

/// The liquid's physics: a heavy damped spring pulling the level toward its target, only slightly
/// underdamped so it swells and settles, and a swell that grows with how fast the level moves.
@MainActor
final class WaterSimulator {
    struct State {
        var level: Double
        var amplitude: Double
    }

    private var level: Double?
    private var velocity = 0.0
    private var last: Date?

    private static let stiffness = 26.0
    private static let damping = 7.0
    /// The wave height at rest, in points, and how much each unit of speed adds.
    private static let idle = 2.5
    private static let splash = 20.0
    private static let tallest = 8.0

    func step(to target: Double, at now: Date) -> State {
        guard var level, let last else {
            level = target
            self.last = now
            return State(level: target, amplitude: Self.idle)
        }
        // Frames can be late; a long step would make the spring jump.
        let dt = min(now.timeIntervalSince(last), 1.0 / 20)
        self.last = now
        if dt > 0 {
            velocity += (Self.stiffness * (target - level) - Self.damping * velocity) * dt
            level += velocity * dt
        }
        self.level = level
        return State(level: level, amplitude: min(Self.idle + abs(velocity) * Self.splash, Self.tallest))
    }
}

/// A body of liquid filling the bottom of the rectangle up to `level`. The surface is one long
/// swell with a faint shorter one on top, and `phase` moves it. With `closed` off it's only the
/// surface line, for stroking.
nonisolated struct WaterShape: Shape {
    var level: Double
    var phase: Double
    /// The swell height in points.
    var amplitude: Double
    var closed = true

    func path(in rect: CGRect) -> Path {
        let top = rect.maxY - rect.height * CGFloat(min(max(level, 0), 1))
        let long = rect.width * 1.3
        let short = rect.width * 0.7
        var path = Path()
        var x = rect.minX
        var first = true
        while x <= rect.maxX {
            let a = sin(2 * .pi * (x - rect.minX) / long + phase)
            let b = sin(2 * .pi * (x - rect.minX) / short - phase * 0.8) * 0.15
            let point = CGPoint(x: x, y: top + CGFloat(amplitude * (a + b)))
            if first {
                if closed { path.move(to: CGPoint(x: rect.minX, y: rect.maxY)); path.addLine(to: point) } else { path.move(to: point) }
                first = false
            } else {
                path.addLine(to: point)
            }
            x += 2
        }
        if closed {
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.closeSubpath()
        }
        return path
    }
}
