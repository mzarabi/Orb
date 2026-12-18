import SwiftUI

/// One screen: a quiet header, one row per metric, settings and quit.
struct PopoverView: View {
    let model: AppModel
    @State private var expanded: MetricKind?

    init(model: AppModel, expanded: MetricKind? = nil) {
        self.model = model
        _expanded = State(initialValue: expanded)
    }

    private var store: MetricsStore { model.store }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            VStack(spacing: 4) {
                cpuRow
                memoryRow
                networkRow
            }
            footer
        }
        .padding(16)
        .frame(width: 320)
        .animation(.snappy(duration: 0.25), value: expanded)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(SystemInfo.computerName)
                .font(.headline)
            Spacer()
            TimelineView(.periodic(from: .now, by: 60)) { _ in
                Text("up \(Format.uptime(SystemInfo.uptime))")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
    }

    private var cpuRow: some View {
        MetricRow(kind: .cpu, expanded: $expanded,
                  value: store.cpu.map { Format.percent($0.total) } ?? "–",
                  history: store.cpuHistory, ceiling: 1) {
            if let cpu = store.cpu {
                Detail("User", Format.percent(cpu.user))
                Detail("System", Format.percent(cpu.system))
                Detail("Idle", Format.percent(1 - cpu.total))
            }
        }
    }

    private var memoryRow: some View {
        MetricRow(kind: .memory, expanded: $expanded,
                  value: store.memory.map { Format.percent($0.fraction) } ?? "–",
                  history: store.memoryHistory, ceiling: 1) {
            if let memory = store.memory {
                Detail("Pressure", memory.pressure.title)
                Detail("App", Format.bytes(memory.app))
                Detail("Wired", Format.bytes(memory.wired))
                Detail("Compressed", Format.bytes(memory.compressed))
                Detail("Swap", Format.bytes(memory.swapUsed))
            }
        }
    }

    private var networkRow: some View {
        MetricRow(kind: .network, expanded: $expanded,
                  value: store.network.map { "↓" + Format.compactRate($0.down) } ?? "–",
                  subvalue: store.network.map { "↑" + Format.compactRate($0.up) },
                  history: store.downHistory, secondary: store.upHistory, floor: 10_000) {
            if let network = store.network {
                Detail("Download", Format.rate(network.down))
                Detail("Upload", Format.rate(network.up))
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            Spacer()
            Button("Settings", systemImage: "gearshape") { model.showSettings() }
            Button("Quit Orb", systemImage: "power") { NSApp.terminate(nil) }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .foregroundStyle(.secondary)
    }
}

/// Label, value and a 60-sample sparkline. Clicking it shows the last 5 minutes and a few
/// secondary numbers in place; only one row is open at a time.
private struct MetricRow<Details: View>: View {
    let kind: MetricKind
    @Binding var expanded: MetricKind?
    let value: String
    var subvalue: String?
    let history: RingBuffer<Double>
    var secondary: RingBuffer<Double>?
    var ceiling: Double?
    var floor: Double = 0
    @ViewBuilder let details: Details

    private var isExpanded: Bool { expanded == kind }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Text(kind.title)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(width: 64, alignment: .leading)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(value)
                        .font(.title3.weight(.medium))
                    if let subvalue {
                        Text(subvalue)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
                .monospacedDigit()
                .contentTransition(.numericText())
                .lineLimit(1)
                .fixedSize()
                Spacer(minLength: 8)
                if !isExpanded {
                    graph(length: MetricsStore.sparkLength)
                        .frame(width: 72, height: 18)
                }
            }
            if isExpanded {
                graph(length: MetricsStore.historyLength)
                    .frame(height: 44)
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 4) {
                    details
                }
                .font(.callout)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .background(isExpanded ? AnyShapeStyle(.quaternary.opacity(0.5)) : AnyShapeStyle(.clear),
                    in: .rect(cornerRadius: 10))
        .contentShape(.rect)
        .onTapGesture { expanded = isExpanded ? nil : kind }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(kind.title)
        .accessibilityValue([value, subvalue].compactMap(\.self).joined(separator: " "))
        .accessibilityAddTraits(.isButton)
    }

    private func graph(length: Int) -> some View {
        let top = ceiling ?? max((history.suffix(length) + (secondary?.suffix(length) ?? [])).max() ?? 0, floor)
        return ZStack {
            if let secondary {
                Sparkline(values: secondary.suffix(length), ceiling: top, capacity: length)
                    .stroke(.secondary.opacity(0.6), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))
            }
            Sparkline(values: history.suffix(length), ceiling: top, capacity: length)
                .stroke(.tint, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        }
    }
}

private struct Detail: View {
    let label: String
    let value: String

    init(_ label: String, _ value: String) {
        self.label = label
        self.value = value
    }

    var body: some View {
        GridRow {
            Text(label).foregroundStyle(.secondary)
            Text(value).monospacedDigit()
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
