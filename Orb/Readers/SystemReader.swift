import Foundation

/// One reading of every metric that was asked for.
nonisolated struct Snapshot: Sendable {
    var cpu: CPULoad?
    var memory: MemoryUsage?
    var network: NetworkRate?
    var thermalState: ProcessInfo.ThermalState = .nominal
    var temperature: Temperature?
    var disk: DiskUsage?
    var diskActivity: DiskActivity?
}

/// Which of the more expensive readers to run this time.
nonisolated struct ReadingNeeds: Sendable, Equatable {
    var temperature = false
    var disk = false
    /// Temperature changes slowly and reading every SMC sensor isn't free, so with only the
    /// menu bar showing it, a recent reading is reused.
    var temperatureMaxAge: Duration = .zero
}

/// Owns the readers and runs them off the main thread. Readers keep their previous sample for
/// deltas, so they live in one actor and are always read in order.
actor SystemReader {
    private var cpu = CPUReader()
    private let memory = MemoryReader()
    private var network = NetworkReader()
    private var temperature = TemperatureReader()
    private var disk = DiskReader()
    private var lastTemperature: (value: Temperature?, time: ContinuousClock.Instant)?

    func sample(_ needs: ReadingNeeds) -> Snapshot {
        Snapshot(
            cpu: cpu.read(),
            memory: memory.read(),
            network: network.read(),
            thermalState: ProcessInfo.processInfo.thermalState,
            temperature: needs.temperature ? readTemperature(maxAge: needs.temperatureMaxAge) : nil,
            disk: needs.disk ? disk.usage() : nil,
            diskActivity: needs.disk ? disk.activity() : nil
        )
    }

    private func readTemperature(maxAge: Duration) -> Temperature? {
        let now = ContinuousClock.now
        if let last = lastTemperature, now - last.time < maxAge { return last.value }
        let value = temperature.read()
        lastTemperature = (value, now)
        return value
    }
}
