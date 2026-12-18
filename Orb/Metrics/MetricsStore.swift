import Observation

/// The latest readings and their history, observed by the menu bar and the popover.
@Observable
final class MetricsStore {
    /// 5 minutes at the fastest rate. Sparklines show the newest 60 samples.
    static let historyLength = 300
    static let sparkLength = 60

    private(set) var cpu: CPULoad?
    private(set) var memory: MemoryUsage?
    private(set) var network: NetworkRate?

    private(set) var cpuHistory = RingBuffer<Double>(capacity: historyLength)
    private(set) var memoryHistory = RingBuffer<Double>(capacity: historyLength)
    private(set) var downHistory = RingBuffer<Double>(capacity: historyLength)
    private(set) var upHistory = RingBuffer<Double>(capacity: historyLength)

    func apply(_ snapshot: Snapshot) {
        if let cpu = snapshot.cpu {
            self.cpu = cpu
            cpuHistory.append(cpu.total)
        }
        if let memory = snapshot.memory {
            self.memory = memory
            memoryHistory.append(memory.fraction)
        }
        if let network = snapshot.network {
            self.network = network
            downHistory.append(network.down)
            upHistory.append(network.up)
        }
    }

    /// The CPU load averaged over the last few samples, so the menu bar doesn't flicker.
    var smoothedCPU: Double? {
        let recent = cpuHistory.suffix(3)
        return recent.isEmpty ? nil : recent.reduce(0, +) / Double(recent.count)
    }

    var smoothedDown: Double? {
        let recent = downHistory.suffix(3)
        return recent.isEmpty ? nil : recent.reduce(0, +) / Double(recent.count)
    }
}
