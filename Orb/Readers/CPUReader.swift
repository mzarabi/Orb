import Darwin

/// Cumulative CPU ticks across all cores, as reported by the kernel.
nonisolated struct CPUTicks: Sendable, Equatable {
    var user: UInt32
    var system: UInt32
    var idle: UInt32
    var nice: UInt32
}

nonisolated struct CPULoad: Sendable, Equatable {
    /// Fractions of the interval, 0...1.
    var user: Double
    var system: Double
    var total: Double { user + system }

    /// Load between two tick readings. The counters are 32-bit and wrap, so the deltas use
    /// wrapping subtraction. Returns nil when no time passed.
    static func between(_ old: CPUTicks, _ new: CPUTicks) -> CPULoad? {
        let user = Double(new.user &- old.user) + Double(new.nice &- old.nice)
        let system = Double(new.system &- old.system)
        let idle = Double(new.idle &- old.idle)
        let all = user + system + idle
        guard all > 0 else { return nil }
        return CPULoad(user: user / all, system: system / all)
    }
}

nonisolated struct CPUReader {
    private let host = mach_host_self()
    private var previous: CPUTicks?

    mutating func read() -> CPULoad? {
        guard let ticks = currentTicks() else { return nil }
        defer { previous = ticks }
        return previous.flatMap { CPULoad.between($0, ticks) }
    }

    private func currentTicks() -> CPUTicks? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let t = info.cpu_ticks
        return CPUTicks(user: t.0, system: t.1, idle: t.2, nice: t.3)
    }
}
