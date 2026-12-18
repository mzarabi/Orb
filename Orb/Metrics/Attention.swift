import Foundation

nonisolated enum Severity: Int, Sendable, Comparable {
    case warning = 1, critical = 2
    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// Something that needs the user's attention, shown by coloring the orb.
nonisolated struct Attention: Sendable, Equatable {
    enum Reason: Int, Sendable, Comparable {
        // In order of priority when two have the same severity.
        case cpu, memory, thermal
        static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    var reason: Reason
    var severity: Severity
}

/// Decides when Orb should ask for attention. Thresholds are fixed (PLAN.md §4.1), and CPU uses
/// hysteresis so a load hovering around the line doesn't make the orb flicker.
nonisolated struct AttentionMonitor {
    static let cpuWindow: Double = 10
    static let cpuEnter = 0.85
    static let cpuExit = 0.75

    private var cpuSamples: [(time: Double, load: Double)] = []
    private var cpuBusy = false

    /// `time` is in seconds on any steadily increasing clock.
    mutating func update(time: Double, cpu: Double?, pressure: MemoryPressure?, thermal: ProcessInfo.ThermalState) -> Attention? {
        if let cpu { cpuSamples.append((time, cpu)) }
        cpuSamples.removeAll { time - $0.time > Self.cpuWindow }

        if let first = cpuSamples.first, !cpuSamples.isEmpty {
            let average = cpuSamples.map(\.load).reduce(0, +) / Double(cpuSamples.count)
            // "Sustained" means the samples cover most of the window, not one busy tick.
            let sustained = time - first.time >= Self.cpuWindow * 0.8
            if cpuBusy, average < Self.cpuExit { cpuBusy = false }
            if !cpuBusy, sustained, average >= Self.cpuEnter { cpuBusy = true }
        }

        var candidates: [Attention] = []
        if cpuBusy { candidates.append(Attention(reason: .cpu, severity: .warning)) }
        switch pressure {
        case .warning: candidates.append(Attention(reason: .memory, severity: .warning))
        case .critical: candidates.append(Attention(reason: .memory, severity: .critical))
        default: break
        }
        switch thermal {
        case .serious: candidates.append(Attention(reason: .thermal, severity: .warning))
        case .critical: candidates.append(Attention(reason: .thermal, severity: .critical))
        default: break
        }
        return candidates.max { ($0.severity, $0.reason) < ($1.severity, $1.reason) }
    }
}
