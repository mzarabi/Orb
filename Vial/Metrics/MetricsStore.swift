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
    /// Settings that change how readings are shown or judged; `AppModel` keeps them current.
    var networkUnit = NetworkUnit.bytes
    var attentionConfig = AttentionConfig()
    var appCount = 5
    var accent = AccentChoice.system
    var alertPalette = AlertPalette.standard

    private(set) var cpuHistory = History(capacity: historyLength)
    private(set) var memoryHistory = History(capacity: historyLength)
    private(set) var downHistory = History(capacity: historyLength)
    private(set) var upHistory = History(capacity: historyLength)
    private(set) var temperatureHistory = History(capacity: historyLength)
    private(set) var diskHistory = History(capacity: historyLength)

    /// `time` is seconds on a steady clock; tests pass their own.
    func apply(_ snapshot: Snapshot, at time: Double = ProcessInfo.processInfo.systemUptime) {
        if let cpu = snapshot.cpu {
            self.cpu = cpu
            cpuHistory.append(cpu.total, at: time)
        }
        if let memory = snapshot.memory {
            self.memory = memory
            memoryHistory.append(memory.fraction, at: time)
        }
        if let network = snapshot.network {
            self.network = network
            downHistory.append(network.down, at: time)
            upHistory.append(network.up, at: time)
        }
        if thermalState != snapshot.thermalState { thermalState = snapshot.thermalState }
        if let temperature = snapshot.temperature {
            self.temperature = temperature
            temperatureHistory.append(temperature.average, at: time)
        }
        if let disk = snapshot.disk { self.disk = disk }
        if let activity = snapshot.diskActivity {
            diskActivity = activity
            diskHistory.append(activity.total, at: time)
        }
        let attention = attentionMonitor.update(time: time, cpu: snapshot.cpu?.total,
                                                pressure: snapshot.memory?.pressure, thermal: snapshot.thermalState,
                                                memoryUsed: snapshot.memory?.fraction, config: attentionConfig)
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
