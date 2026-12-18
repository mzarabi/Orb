import Foundation
import Observation

enum DisplayMode: String, CaseIterable, Identifiable {
    case glyph, number, spark
    var id: Self { self }
    var title: String {
        switch self {
        case .glyph: "Orb only"
        case .number: "Orb and number"
        case .spark: "Orb and graph"
        }
    }
}

enum MetricKind: String, CaseIterable, Identifiable {
    case cpu, memory, temperature, network, disk
    var id: Self { self }
    var title: String {
        switch self {
        case .cpu: "CPU"
        case .memory: "Memory"
        case .temperature: "Temperature"
        case .network: "Network"
        case .disk: "Disk"
        }
    }

    /// The metrics that can be shown next to the orb. Free disk space barely changes, so it
    /// isn't one of them.
    static let menuBarCases: [MetricKind] = [.cpu, .memory, .temperature, .network]
}

enum UpdateSpeed: String, CaseIterable, Identifiable {
    case relaxed, normal, live
    var id: Self { self }
    var title: String {
        switch self {
        case .relaxed: "Relaxed"
        case .normal: "Normal"
        case .live: "Live"
        }
    }

    /// How often to sample while the popover is closed. It's always 1 s while it's open.
    var interval: Duration {
        switch self {
        case .relaxed: .seconds(5)
        case .normal: .seconds(2)
        case .live: .seconds(1)
        }
    }
}

@Observable
final class Preferences {
    private let defaults: UserDefaults

    var displayMode: DisplayMode { didSet { defaults.set(displayMode.rawValue, forKey: "displayMode") } }
    var metric: MetricKind { didSet { defaults.set(metric.rawValue, forKey: "metric") } }
    var speed: UpdateSpeed { didSet { defaults.set(speed.rawValue, forKey: "speed") } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        displayMode = defaults.string(forKey: "displayMode").flatMap(DisplayMode.init) ?? .glyph
        metric = defaults.string(forKey: "metric").flatMap(MetricKind.init).flatMap { MetricKind.menuBarCases.contains($0) ? $0 : nil } ?? .cpu
        speed = defaults.string(forKey: "speed").flatMap(UpdateSpeed.init) ?? .normal
    }
}
