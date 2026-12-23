import Foundation

nonisolated enum Severity: Int, Sendable, Comparable {
    case warning = 1, critical = 2
    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// Something that needs the user's attention, shown by coloring a tube.
nonisolated struct Attention: Sendable, Equatable {
    enum Reason: Int, Sendable, Comparable {
        // In order of priority when two have the same severity.
        case cpu, memory, thermal
        static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    var reason: Reason
    var severity: Severity
}

/// What Vial asks for attention about. The defaults are what it does out of the box.
nonisolated struct AttentionConfig: Sendable, Equatable {
    /// The CPU load that has to be sustained before the tubes react.
    var cpuEnter = 0.85
    /// The share of memory in use, averaged over the same window as the CPU, that turns the memory
    /// tube orange, besides the system's own memory pressure (which reacts at once).
    var memoryEnter = 0.90
    var thermal = true

    /// A CPU pegged this high for the whole window is critical, and turns its tube red. Not a
    /// setting: it only has to mean "flat out".
    var cpuCritical = 0.97
    var cpuCriticalExit = 0.90

    /// It has to drop 10 points below `cpuEnter` before the tubes calm down again.
    var cpuExit: Double { cpuEnter - 0.10 }
    /// And 5 points below `memoryEnter` for memory.
    var memoryExit: Double { memoryEnter - 0.05 }
}

/// Decides when Vial should ask for attention. CPU and memory are averaged over a short window, so a
/// brief spike is ignored, and use hysteresis so a load hovering around the line doesn't make
/// the tubes flicker.
nonisolated struct AttentionMonitor {
    static let window: Double = 5

    private var cpuSamples: [(time: Double, load: Double)] = []
    private var memorySamples: [(time: Double, used: Double)] = []
    private var cpuBusy = false
    private var cpuPegged = false
    private var memoryFull = false

    /// `time` is in seconds on any steadily increasing clock.
    mutating func update(time: Double, cpu: Double?, pressure: MemoryPressure?, thermal: ProcessInfo.ThermalState,
                         memoryUsed: Double? = nil, config: AttentionConfig = AttentionConfig()) -> Attention? {
        if let cpu { cpuSamples.append((time, cpu)) }
        cpuSamples.removeAll { time - $0.time > Self.window }
        if let memoryUsed { memorySamples.append((time, memoryUsed)) }
        memorySamples.removeAll { time - $0.time > Self.window }

        if let first = cpuSamples.first, !cpuSamples.isEmpty {
            let average = cpuSamples.map(\.load).reduce(0, +) / Double(cpuSamples.count)
            // "Sustained" means the samples cover most of the window, not one busy tick.
            let sustained = time - first.time >= Self.window * 0.8
            if cpuBusy, average < config.cpuExit { cpuBusy = false }
            if !cpuBusy, sustained, average >= config.cpuEnter { cpuBusy = true }
            if cpuPegged, average < config.cpuCriticalExit { cpuPegged = false }
            if !cpuPegged, sustained, average >= config.cpuCritical { cpuPegged = true }
        }

        if let first = memorySamples.first {
            let average = memorySamples.map(\.used).reduce(0, +) / Double(memorySamples.count)
            let sustained = time - first.time >= Self.window * 0.8
            if memoryFull, average < config.memoryExit { memoryFull = false }
            if !memoryFull, sustained, average >= config.memoryEnter { memoryFull = true }
        }

        var candidates: [Attention] = []
        if cpuPegged {
            candidates.append(Attention(reason: .cpu, severity: .critical))
        } else if cpuBusy {
            candidates.append(Attention(reason: .cpu, severity: .warning))
        }
        if memoryFull { candidates.append(Attention(reason: .memory, severity: .warning)) }
        switch pressure {
        case .warning: candidates.append(Attention(reason: .memory, severity: .warning))
        case .critical: candidates.append(Attention(reason: .memory, severity: .critical))
        default: break
        }
        switch config.thermal ? thermal : .nominal {
        case .serious: candidates.append(Attention(reason: .thermal, severity: .warning))
        case .critical: candidates.append(Attention(reason: .thermal, severity: .critical))
        default: break
        }
        return candidates.max { ($0.severity, $0.reason) < ($1.severity, $1.reason) }
    }
}
