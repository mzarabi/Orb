import SwiftUI

/// Two levels: a quiet overview with one line per metric, and a detail page for each, which
/// slides in when a line is clicked.
struct PopoverView: View {
    let model: AppModel
    @State private var page: MetricKind?

    init(model: AppModel, page: MetricKind? = nil) {
        self.model = model
        _page = State(initialValue: page)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let page {
                DetailPage(kind: page, model: model) { self.page = nil }
                    .transition(.push(from: .trailing))
            } else {
                Overview(model: model) { page = $0 }
                    .transition(.push(from: .leading))
            }
        }
        .padding(16)
        .frame(width: 320, alignment: .topLeading)
        .animation(.snappy(duration: 0.28), value: page)
        .onAppear { model.sampler.page = page }
        .onChange(of: page) { _, page in model.sampler.page = page }
    }
}

// MARK: - Pieces

/// A metric's headline: its value, an optional quieter second value, and the attention color.
struct MetricSummary: Equatable {
    var value: String
    var subvalue: String?
    var tint: Color?

    var spoken: String { [value, subvalue].compactMap(\.self).joined(separator: " ") }
}

extension MetricsStore {
    func summary(for kind: MetricKind) -> MetricSummary {
        switch kind {
        case .cpu:
            MetricSummary(value: cpu.map { Format.percent($0.total) } ?? "–", tint: tint(for: .cpu))
        case .memory:
            MetricSummary(value: memory.map { Format.percent($0.fraction) } ?? "–",
                          subvalue: memory.map { $0.pressure == .normal ? nil : $0.pressure.title } ?? nil,
                          tint: tint(for: .memory))
        case .temperature:
            // With no temperature sensors available it still shows the system's thermal state.
            MetricSummary(value: temperature.map { Format.degrees($0.average) } ?? thermalState.title,
                          subvalue: temperature == nil ? nil : thermalState.title,
                          tint: tint(for: .thermal))
        case .network:
            MetricSummary(value: network.map { "↓" + Format.compactRate($0.down) } ?? "–",
                          subvalue: network.map { "↑" + Format.compactRate($0.up) })
        case .disk:
            MetricSummary(value: disk.map { Format.diskBytes($0.free) } ?? "–", subvalue: disk == nil ? nil : "free")
        }
    }

    private func tint(for reason: Attention.Reason) -> Color? {
        guard let attention, attention.reason == reason else { return nil }
        return attention.severity == .critical ? .red : .orange
    }
}

struct SummaryText: View {
    enum Size { case body, large }
    let summary: MetricSummary
    let size: Size

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(summary.value)
                .font(size == .large ? .system(size: 30, weight: .semibold) : .body.weight(.medium))
                .foregroundStyle(summary.tint.map(AnyShapeStyle.init) ?? AnyShapeStyle(.primary))
            if let subvalue = summary.subvalue {
                Text(subvalue)
                    .font(size == .large ? .body : .callout)
                    .foregroundStyle(.secondary)
            }
        }
        .monospacedDigit()
        .contentTransition(.numericText())
        .lineLimit(1)
        .fixedSize()
    }
}

extension ProcessInfo.ThermalState {
    var title: String {
        switch self {
        case .nominal: "Normal"
        case .fair: "Warm"
        case .serious: "Hot"
        case .critical: "Very hot"
        @unknown default: "Unknown"
        }
    }
}

extension MemoryPressure {
    var title: String {
        switch self {
        case .normal: "Normal"
        case .warning: "Elevated"
        case .critical: "High"
        }
    }
}
