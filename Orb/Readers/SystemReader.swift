/// One reading of every metric.
nonisolated struct Snapshot: Sendable {
    var cpu: CPULoad?
    var memory: MemoryUsage?
    var network: NetworkRate?
}

/// Owns the readers and runs them off the main thread. Readers keep their previous sample for
/// deltas, so they live in one actor and are always read in order.
actor SystemReader {
    private var cpu = CPUReader()
    private var memory = MemoryReader()
    private var network = NetworkReader()

    func sample() -> Snapshot {
        Snapshot(cpu: cpu.read(), memory: memory.read(), network: network.read())
    }
}
