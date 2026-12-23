import SwiftUI

/// The popover's content: CPU and memory as two towers whose liquid rises to the current level,
/// each listing the apps using the most, then network, then temperature and free disk space.
struct Overview: View {
    let model: AppModel

    private var store: MetricsStore { model.store }

    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Tower(kind: .cpu, store: store)
                Tower(kind: .memory, store: store)
            }
            .fixedSize(horizontal: false, vertical: true)
            NetworkCard(store: store)
            HStack(spacing: 12) {
                Chip(title: "Temperature", symbol: "thermometer.medium",
                     summary: store.summary(for: .temperature), fraction: store.temperatureFraction)
                Chip(title: "Disk", symbol: "internaldrive",
                     summary: store.summary(for: .disk), fraction: store.disk?.fraction ?? 0)
            }
        }
    }
}

extension MetricsStore {
    /// How full a temperature bar is: 30 °C is a cold Mac and 100 °C is the limit. Without
    /// sensors, the thermal state.
    var temperatureFraction: Double {
        let fraction: Double = if let temperature {
            (temperature.average - 30) / 70
        } else {
            switch thermalState {
            case .nominal: 0.25
            case .fair: 0.5
            case .serious: 0.75
            default: 1
            }
        }
        return min(max(fraction, 0), 1)
    }
}

// MARK: - Towers

/// A tall card that is a tube: its liquid rises to the load behind a big number and the apps
/// using the most.
private struct Tower: View {
    @Environment(\.vialAccent) private var accent
    let kind: MetricKind
    let store: MetricsStore

    private var level: Double { (kind == .cpu ? store.cpu?.total : store.memory?.fraction) ?? 0 }

    var body: some View {
        let summary = store.summary(for: kind)
        let color = summary.tint ?? accent
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                Text(kind.title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Text(summary.value)
                    .font(.system(size: 34, weight: .semibold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(summary.tint.map(AnyShapeStyle.init) ?? AnyShapeStyle(.primary))
                // Memory says when the system is under pressure, and keeps the line otherwise so
                // both towers stay the same height.
                Text(summary.subvalue ?? " ")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            AppList(kind: kind, entries: store.processes, count: store.appCount)
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(alignment: .bottom) {
            Liquid(level: max(level, TubeLevel.sliver), amplitude: 4)
                .fill(LinearGradient(colors: [color.opacity(0.42), color.opacity(0.16)], startPoint: .top, endPoint: .bottom))
                .animation(.smooth(duration: 0.8), value: level)
        }
        .card()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(kind.title)
        .accessibilityValue(summary.spoken)
    }
}

// MARK: - Cards

/// Download and upload, with the last minute of download as a soft graph along the bottom.
private struct NetworkCard: View {
    @Environment(\.vialAccent) private var accent
    let store: MetricsStore

    var body: some View {
        let unit = store.networkUnit
        let down = store.network.map { "↓ " + Format.rate($0.down, unit: unit) } ?? "–"
        let up = store.network.map { "↑ " + Format.rate($0.up, unit: unit) }
        let summary = store.summary(for: .network)
        let values = store.downHistory.suffix(MetricsStore.sparkLength)
        let line = Sparkline(values: values, floor: 10_000, capacity: MetricsStore.sparkLength)
        VStack(alignment: .leading, spacing: 4) {
            Label("Network", systemImage: "arrow.up.arrow.down")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(down)
                    .font(.title3.weight(.semibold))
                if let up {
                    Text(up)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .monospacedDigit()
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 92, maxHeight: 92, alignment: .topLeading)
        .background(alignment: .bottom) {
            ZStack {
                SparklineArea(line: line).fill(accent.opacity(0.18))
                line.stroke(accent, style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
            }
            .frame(height: 34)
            .accessibilityHidden(true)
        }
        .card()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Network")
        .accessibilityValue(summary.spoken)
    }
}

/// A small card: a title, a value and a bar showing how full it is.
private struct Chip: View {
    @Environment(\.vialAccent) private var accent
    let title: String
    let symbol: String
    let summary: MetricSummary
    let fraction: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: symbol)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            SummaryText(summary: summary, size: .body)
            Capsule()
                .fill(.primary.opacity(0.12))
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in
                        Capsule().fill(summary.tint ?? accent)
                            .frame(width: proxy.size.width * min(max(fraction, 0), 1))
                    }
                }
                .frame(height: 4)
                .padding(.top, 2)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
        .accessibilityValue(summary.spoken)
    }
}

private extension View {
    /// The look every card shares: a faint fill and a hairline edge, drawn on the popover's glass
    /// rather than as more glass. Whatever is drawn behind the content is clipped to the shape.
    func card() -> some View {
        background(.primary.opacity(0.05))
            .clipShape(.rect(cornerRadius: 18))
            .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(.primary.opacity(0.14), lineWidth: 1) }
    }
}
