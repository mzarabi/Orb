import Foundation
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
    private(set) var thermalState: ProcessInfo.ThermalState = .nominal
    private(set) var temperature: Temperature?
    private(set) var disk: DiskUsage?
    private(set) var diskActivity: DiskActivity?
    private(set) var attention: Attention?
    /// Every app and process, while a CPU or Memory page is open; nil until the first read.
    var processes: [ProcessEntry]?
    private var attentionMonitor = AttentionMonitor()

    private(set) var cpuHistory = RingBuffer<Double>(capacity: historyLength)
    private(set) var memoryHistory = RingBuffer<Double>(capacity: historyLength)
    private(set) var downHistory = RingBuffer<Double>(capacity: historyLength)
    private(set) var upHistory = RingBuffer<Double>(capacity: historyLength)
    private(set) var temperatureHistory = RingBuffer<Double>(capacity: historyLength)
    private(set) var diskHistory = RingBuffer<Double>(capacity: historyLength)

    /// `time` is seconds on a steady clock; tests pass their own.
    func apply(_ snapshot: Snapshot, at time: Double = ProcessInfo.processInfo.systemUptime) {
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
        if thermalState != snapshot.thermalState { thermalState = snapshot.thermalState }
        if let temperature = snapshot.temperature {
            self.temperature = temperature
            temperatureHistory.append(temperature.average)
        }
        if let disk = snapshot.disk { self.disk = disk }
        if let activity = snapshot.diskActivity {
            diskActivity = activity
            diskHistory.append(activity.total)
        }
        let attention = attentionMonitor.update(time: time, cpu: snapshot.cpu?.total,
                                                pressure: snapshot.memory?.pressure, thermal: snapshot.thermalState)
        if attention != self.attention { self.attention = attention }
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
