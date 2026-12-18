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

// MARK: - Overview

private struct Overview: View {
    let model: AppModel
    let open: (MetricKind) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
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
            VStack(spacing: 2) {
                ForEach(MetricKind.allCases) { kind in
                    OverviewRow(kind: kind, summary: model.store.summary(for: kind)) { open(kind) }
                }
            }
            .padding(.horizontal, -6)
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
}

private struct OverviewRow: View {
    let kind: MetricKind
    let summary: MetricSummary
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(kind.title)
                    .foregroundStyle(.secondary)
                    .frame(width: 92, alignment: .leading)
                SummaryText(summary: summary, size: .body)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 7)
            .padding(.horizontal, 6)
            .background(hovering ? AnyShapeStyle(.quaternary.opacity(0.6)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 7))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(kind.title)
        .accessibilityValue(summary.spoken)
        .accessibilityHint("Shows details")
    }
}

// MARK: - Detail

private struct DetailPage: View {
    let kind: MetricKind
    let model: AppModel
    let back: () -> Void

    private var store: MetricsStore { model.store }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button(action: back) {
                Label("Overview", systemImage: "chevron.left")
                    .font(.callout)
            }
            .buttonStyle(.borderless)
            .keyboardShortcut(.leftArrow, modifiers: [])

            VStack(alignment: .leading, spacing: 2) {
                Text(kind.title)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                SummaryText(summary: store.summary(for: kind), size: .large)
            }

            graph
                .frame(height: 64)

            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 4) {
                details
            }
            .font(.callout)

            if kind == .cpu || kind == .memory {
                TopProcesses(kind: kind, entries: store.processes)
            }
        }
    }

    @ViewBuilder private var graph: some View {
        let length = MetricsStore.historyLength
        switch kind {
        case .cpu: Graph(history: store.cpuHistory, length: length, ceiling: 1)
        case .memory: Graph(history: store.memoryHistory, length: length, ceiling: 1)
        case .temperature: Graph(history: store.temperatureHistory, length: length, ceiling: 100, bottom: 30)
        case .network: Graph(history: store.downHistory, secondary: store.upHistory, length: length, floor: 10_000)
        case .disk: Graph(history: store.diskHistory, length: length, floor: 1_000_000)
        }
    }

    @ViewBuilder private var details: some View {
        switch kind {
        case .cpu:
            if let cpu = store.cpu {
                Detail("User", Format.percent(cpu.user))
                Detail("System", Format.percent(cpu.system))
                Detail("Idle", Format.percent(1 - cpu.total))
            }
        case .memory:
            if let memory = store.memory {
                Detail("Pressure", memory.pressure.title)
                Detail("App", Format.bytes(memory.app))
                Detail("Wired", Format.bytes(memory.wired))
                Detail("Compressed", Format.bytes(memory.compressed))
                Detail("Swap", Format.bytes(memory.swapUsed))
            }
        case .temperature:
            if let temperature = store.temperature {
                Detail("Average", Format.degrees(temperature.average))
                Detail("Hottest", Format.degrees(temperature.hottest))
            }
            Detail("Thermal state", store.thermalState.title)
        case .network:
            if let network = store.network {
                Detail("Download", Format.rate(network.down))
                Detail("Upload", Format.rate(network.up))
            }
        case .disk:
            if let disk = store.disk {
                Detail("Used", "\(Format.diskBytes(disk.used)) of \(Format.diskBytes(disk.total))")
            }
            if let activity = store.diskActivity {
                Detail("Read", Format.rate(activity.read))
                Detail("Write", Format.rate(activity.write))
            }
        }
    }
}

/// The five apps using the most CPU or memory, with a way into Activity Monitor for the rest.
private struct TopProcesses: View {
    let kind: MetricKind
    let entries: [ProcessEntry]?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Using the most")
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.top, 4)
            if let entries {
                ForEach(ProcessReader.top(entries, by: kind)) { entry in
                    HStack(spacing: 8) {
                        AppIcon(entry: entry)
                        Text(entry.name)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: 8)
                        Text(kind == .memory ? Format.bytes(entry.memory) : Format.percent(entry.cpu))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    .font(.callout)
                    .accessibilityElement(children: .combine)
                }
            } else {
                Text("Looking…")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
                    .frame(height: 5 * 22, alignment: .top)
            }
            Button("Open Activity Monitor") {
                NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"),
                                                   configuration: NSWorkspace.OpenConfiguration())
            }
            .buttonStyle(.link)
            .font(.callout)
            .padding(.top, 2)
        }
    }
}

private struct AppIcon: View {
    let entry: ProcessEntry

    var body: some View {
        Group {
            if entry.isApp {
                Image(nsImage: IconCache.icon(for: entry.id))
                    .resizable()
            } else {
                Image(systemName: "gearshape.2")
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 16, height: 16)
    }
}

/// App icons are looked up once per app; the list refreshes every 2 s.
private enum IconCache {
    private static var icons: [String: NSImage] = [:]

    static func icon(for path: String) -> NSImage {
        if let icon = icons[path] { return icon }
        let icon = NSWorkspace.shared.icon(forFile: path)
        icons[path] = icon
        return icon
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

private struct SummaryText: View {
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

private struct Graph: View {
    let history: RingBuffer<Double>
    var secondary: RingBuffer<Double>?
    let length: Int
    var ceiling: Double?
    var floor: Double = 0
    var bottom: Double = 0

    var body: some View {
        let top = ceiling ?? max((history.suffix(length) + (secondary?.suffix(length) ?? [])).max() ?? 0, floor)
        ZStack {
            if let secondary {
                Sparkline(values: secondary.suffix(length), ceiling: top, bottom: bottom, capacity: length)
                    .stroke(.secondary.opacity(0.6), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))
            }
            Sparkline(values: history.suffix(length), ceiling: top, bottom: bottom, capacity: length)
                .stroke(.tint, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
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
