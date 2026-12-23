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
    /// Temperature changes slowly and reading every SMC sensor isn't free, so a reading this
    /// recent is reused.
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
    private var lastDiskUsage: (value: DiskUsage?, time: ContinuousClock.Instant)?

    func sample(_ needs: ReadingNeeds) -> Snapshot {
        let thermalState = ProcessInfo.processInfo.thermalState
        // When the Mac runs hot the tubes turn color, so the temperature must be current.
        let hot = thermalState.rawValue >= ProcessInfo.ThermalState.serious.rawValue
        return Snapshot(
            cpu: cpu.read(),
            memory: memory.read(),
            network: network.read(),
            thermalState: thermalState,
            temperature: needs.temperature || hot ? readTemperature(maxAge: needs.temperatureMaxAge) : nil,
            disk: needs.disk ? readDiskUsage() : nil,
            diskActivity: needs.disk ? disk.activity() : nil
        )
    }

    /// Free space barely changes, and asking for it makes macOS work out purgeable space
    /// (about 5 ms), so it's refreshed every 30 s at most.
    private func readDiskUsage() -> DiskUsage? {
        let now = ContinuousClock.now
        if let last = lastDiskUsage, now - last.time < .seconds(30) { return last.value }
        let value = disk.usage()
        lastDiskUsage = (value, now)
        return value
    }

    /// Reading every SMC core sensor takes about 10 ms, so a recent reading is reused.
    private func readTemperature(maxAge: Duration) -> Temperature? {
        let now = ContinuousClock.now
        if let last = lastTemperature, now - last.time < maxAge { return last.value }
        let value = temperature.read()
        lastTemperature = (value, now)
        return value
    }
}
