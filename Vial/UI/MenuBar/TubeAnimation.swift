import AppKit

/// How the tubes are drawn: the levels the liquid is at, and how far its surface is swung
/// (1 is the resting wave).
nonisolated struct TubeMotion: Equatable {
    var cpu: Double
    var memory: Double
    var wobble = 1.0
}

/// When a tube's level changes, the liquid glides to the new level and its surface sloshes
/// for a moment before settling. `wobble` in the result is the slosh alone, an offset from the
/// resting wave, and 0 once it has settled.
nonisolated struct TubeAnimation {
    static let glide = 0.45
    static let duration = 0.9

    let from: TubeMotion
    let to: TubeMotion

    func isFinished(at time: TimeInterval) -> Bool { time >= Self.duration }

    func motion(at time: TimeInterval) -> TubeMotion {
        guard !isFinished(at: time) else { return TubeMotion(cpu: to.cpu, memory: to.memory, wobble: 0) }
        let progress = min(max(time / Self.glide, 0), 1)
        let eased = 1 - pow(1 - progress, 3)
        let slosh = sin(2 * .pi * 1.5 * time) * exp(-4.5 * time) * 1.6
        return TubeMotion(cpu: from.cpu + (to.cpu - from.cpu) * eased,
                          memory: from.memory + (to.memory - from.memory) * eased,
                          wobble: slosh)
    }
}

/// Redraws the tubes for under a second after a level changes, 20 times a second, and not at all
/// otherwise. Every redraw of a menu bar item makes AppKit render it again for the menu bar,
/// which costs about 1% of a core per frame per second, so the tubes don't move while at rest.
@MainActor
final class TubeDriver {
    /// Called with what to draw.
    var onFrame: ((TubeMotion) -> Void)?

    private var target: TubeMotion?
    private var levels = TubeMotion(cpu: 0, memory: 0)
    private var animation: (TubeAnimation, start: ContinuousClock.Instant)?
    private var timer: Timer?

    /// The levels to show. The first call draws them as they are, and a change glides to the new level.
    func show(cpu: Double, memory: Double) {
        let next = TubeMotion(cpu: cpu, memory: memory)
        guard let target else {
            self.target = next
            levels = next
            onFrame?(next)
            return
        }
        guard next != target else { return }
        self.target = next
        animation = (TubeAnimation(from: levels, to: next), .now)
        if timer == nil {
            let timer = Timer(timeInterval: 1.0 / 20, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.tick() }
            }
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        }
    }

    func stop() {
        target = nil
        animation = nil
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        guard let (animation, start) = animation else { return stop() }
        let (seconds, attoseconds) = (ContinuousClock.now - start).components
        let time = Double(seconds) + Double(attoseconds) / 1e18
        let glided = animation.motion(at: time)
        levels = TubeMotion(cpu: glided.cpu, memory: glided.memory)
        var motion = levels
        motion.wobble = 1 + glided.wobble
        onFrame?(motion)
        if animation.isFinished(at: time) {
            self.animation = nil
            timer?.invalidate()
            timer = nil
        }
    }
}
