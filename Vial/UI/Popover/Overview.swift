import SwiftUI

/// The first screen: how the Mac is doing in one sentence, rings for CPU, memory and
/// temperature, and tiles for network and disk. Everything opens its detail page.
struct Overview: View {
    let model: AppModel
    let open: (MetricKind) -> Void

    private var store: MetricsStore { model.store }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            StatusHeader(store: store, open: open, openSettings: model.openSettingsFromPopover)
            HStack(spacing: 0) {
                ForEach([MetricKind.cpu, .memory, .temperature]) { kind in
                    RingGauge(kind: kind, reading: store.ringReading(for: kind)) { open(kind) }
                        .frame(maxWidth: .infinity)
                }
            }
            HStack(spacing: 10) {
                NetworkTile(store: store) { open(.network) }
                DiskTile(store: store) { open(.disk) }
            }
        }
    }
}

// MARK: - Status

private struct StatusHeader: View {
    let store: MetricsStore
    let open: (MetricKind) -> Void
    let openSettings: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            BigTubes(cpu: store.smoothedCPU ?? 0, memory: store.memory?.fraction ?? 0,
                     attention: store.attention, tint: store.attentionColor)
                .frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 2) {
                if let attention = store.attention {
                    // When something's wrong, the sentence is the way to what's causing it.
                    Button { open(attention.page) } label: {
                        HStack(spacing: 4) {
                            Text(attention.sentence)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(store.attentionColor ?? .primary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Shows what's causing it")
                } else {
                    Text("All good")
                }
                TimelineView(.periodic(from: .now, by: 60)) { _ in
                    Text("\(SystemInfo.computerName) · up \(Format.uptime(SystemInfo.uptime))")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .font(.title3.weight(.semibold))
            .padding(.trailing, 20)
            Spacer(minLength: 0)
        }
        .overlay(alignment: .topTrailing) {
            Button(action: openSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 14, weight: .light))
                    .foregroundStyle(.tertiary)
                    .frame(width: 24, height: 24)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help("Settings")
            .accessibilityLabel("Settings")
        }
        .animation(.smooth, value: store.attention)
    }
}

/// The tubes from the menu bar, drawn large: glass, with liquid at the current CPU and memory.
private struct BigTubes: View {
    @Environment(\.vialAccent) private var accent
    var cpu: Double
    var memory: Double
    var attention: Attention?
    var tint: Color?

    var body: some View {
        HStack(spacing: 8) {
            BigTube(level: cpu, color: color(for: .cpu))
            BigTube(level: memory, color: color(for: .memory))
        }
        .accessibilityHidden(true)
    }

    /// Only the tube that needs attention takes its color, or both for heat.
    private func color(for reason: Attention.Reason) -> Color {
        guard let attention, attention.reason == reason || attention.reason == .thermal else { return accent }
        return tint ?? accent
    }
}

private struct BigTube: View {
    var level: Double
    var color: Color

    var body: some View {
        ZStack {
            Capsule().fill(color.opacity(0.08))
            Liquid(level: max(level, TubeLevel.sliver))
                .fill(color.gradient)
                .clipShape(Capsule())
                .padding(3)
            Capsule()
                .fill(LinearGradient(colors: [.white.opacity(0.4), .clear], startPoint: .leading, endPoint: .trailing))
            Capsule().strokeBorder(.primary.opacity(0.35), lineWidth: 1.5)
        }
        .frame(width: 20, height: 48)
        .animation(.smooth(duration: 0.8), value: level)
    }
}

// MARK: - Rings

/// What a ring shows: how full it is, the text in its middle, and its attention color.
struct RingReading: Equatable {
    var fraction: Double
    var text: String
    var tint: Color?
}

extension MetricsStore {
    func ringReading(for kind: MetricKind) -> RingReading {
        let summary = summary(for: kind)
        let fraction: Double = switch kind {
        case .cpu: cpu?.total ?? 0
        case .memory: memory?.fraction ?? 0
        case .temperature:
            // 30 °C is a cold Mac and 100 °C is the limit. Without sensors, the thermal state.
            if let temperature { (temperature.average - 30) / 70 } else { thermalFraction }
        default: 0
        }
        return RingReading(fraction: min(max(fraction, 0), 1), text: summary.value, tint: summary.tint)
    }

    private var thermalFraction: Double {
        switch thermalState {
        case .nominal: 0.25
        case .fair: 0.5
        case .serious: 0.75
        default: 1
        }
    }

    var attentionColor: Color? {
        attention.map { $0.severity == .critical ? alertPalette.critical : alertPalette.warning }
    }
}

private struct RingGauge: View {
    @Environment(\.vialAccent) private var accent
    let kind: MetricKind
    let reading: RingReading
    let action: () -> Void
    @Environment(\.isSharedSource) private var shown

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    Circle().stroke(.quaternary, lineWidth: 7)
                    Circle()
                        .trim(from: 0, to: reading.fraction)
                        .stroke(reading.tint ?? accent, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text(reading.text)
                        .font(.system(size: reading.text.count > 4 ? 12 : 15, weight: .semibold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(reading.tint.map(AnyShapeStyle.init) ?? AnyShapeStyle(.primary))
                        .minimumScaleFactor(0.7)
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                        .ringTextVisible(shown)
                }
                .frame(width: 72, height: 72)
                .shared(.ring(kind))
                .animation(.smooth(duration: 0.6), value: reading.fraction)
                Text(kind == .temperature ? "Temp" : kind.title)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(kind.title)
        .accessibilityValue(reading.text)
        .accessibilityHint("Shows details")
    }
}

// MARK: - Tiles

/// A rounded card with a small title and a value, used for network and disk.
private struct Tile<Accessory: View>: View {
    let kind: MetricKind
    let symbol: String
    let summary: MetricSummary
    let action: () -> Void
    @ViewBuilder let accessory: Accessory

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                Label(kind.title, systemImage: symbol)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                SummaryText(summary: summary, size: .body)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 74, maxHeight: 74, alignment: .topLeading)
            .background(alignment: .bottom) { accessory }
            .background(.primary.opacity(0.06), in: .rect(cornerRadius: 14))
            .clipShape(.rect(cornerRadius: 14))
            .contentShape(.rect(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(kind.title)
        .accessibilityValue(summary.spoken)
        .accessibilityHint("Shows details")
    }
}

/// Download and upload, with the last minute of download as a soft graph along the bottom.
private struct NetworkTile: View {
    @Environment(\.vialAccent) private var accent
    let store: MetricsStore
    let action: () -> Void

    var body: some View {
        let values = store.downHistory.suffix(MetricsStore.sparkLength)
        let line = Sparkline(values: values, floor: 10_000, capacity: MetricsStore.sparkLength)
        Tile(kind: .network, symbol: "arrow.up.arrow.down", summary: store.summary(for: .network), action: action) {
            ZStack {
                SparklineArea(line: line).fill(accent.opacity(0.18))
                line.stroke(accent, style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
            }
            .frame(height: 26)
            .accessibilityHidden(true)
        }
    }
}

/// Free space, with a bar showing how full the disk is.
private struct DiskTile: View {
    @Environment(\.vialAccent) private var accent
    let store: MetricsStore
    let action: () -> Void

    var body: some View {
        Tile(kind: .disk, symbol: "internaldrive", summary: store.summary(for: .disk), action: action) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(.primary.opacity(0.12))
                    Capsule().fill(accent)
                        .frame(width: proxy.size.width * (store.disk?.fraction ?? 0))
                }
            }
            .frame(height: 6)
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
            .accessibilityHidden(true)
        }
    }
}

// MARK: - Attention wording

extension Attention {
    var sentence: String {
        switch (reason, severity) {
        case (.cpu, _): "CPU is busy"
        case (.memory, .warning): "Memory is tight"
        case (.memory, .critical): "Memory is very tight"
        case (.thermal, .warning): "Running hot"
        case (.thermal, .critical): "Running very hot"
        }
    }

    /// The detail page that explains it.
    var page: MetricKind {
        switch reason {
        case .cpu: .cpu
        case .memory: .memory
        case .thermal: .temperature
        }
    }
}
