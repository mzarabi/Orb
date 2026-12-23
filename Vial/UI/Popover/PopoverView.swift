import SwiftUI

/// The popover: one glass card with everything on it, so nothing needs a second click. The window
/// follows the card's height, which only changes with how many apps each tower lists.
struct PopoverView: View {
    static let padding: CGFloat = 16
    static let width: CGFloat = 360
    static let cornerRadius: CGFloat = 20

    let model: AppModel
    /// The height the card is, padding included, so the window can make room.
    var onHeightChange: (CGFloat) -> Void = { _ in }

    var body: some View {
        Overview(model: model)
            .modifier(PageHeight { onHeightChange(($0 + Self.padding * 2).rounded()) })
            .environment(\.vialAccent, model.store.accent.color)
            .padding(Self.padding)
            .frame(width: Self.width, alignment: .topLeading)
            .clipShape(.rect(cornerRadius: Self.cornerRadius))
            .modifier(CardBackground(style: model.preferences.popoverBackground))
            .shadow(color: .black.opacity(0.2), radius: 12, y: 4)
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
            MetricSummary(value: network.map { "↓" + Format.compactRate($0.down, unit: self.networkUnit) } ?? "–",
                          subvalue: network.map { "↑" + Format.compactRate($0.up, unit: self.networkUnit) })
        case .disk:
            MetricSummary(value: disk.map { Format.diskBytes($0.free) } ?? "–", subvalue: disk == nil ? nil : "free")
        }
    }

    private func tint(for reason: Attention.Reason) -> Color? {
        guard let attention, attention.reason == reason else { return nil }
        return attention.severity == .critical ? alertPalette.critical : alertPalette.warning
    }
}

struct SummaryText: View {
    enum Size { case body }
    let summary: MetricSummary
    let size: Size

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(summary.value)
                .font(.body.weight(.medium))
                .foregroundStyle(summary.tint.map(AnyShapeStyle.init) ?? AnyShapeStyle(.primary))
            if let subvalue = summary.subvalue {
                Text(subvalue)
                    .font(.callout)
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

// MARK: - Height

/// Reports a page's natural height.
private struct PageHeight: ViewModifier {
    let report: (CGFloat) -> Void

    func body(content: Content) -> some View {
        content
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { report($0) }
    }
}

extension EnvironmentValues {
    @Entry var vialAccent = Color.accentColor
}

/// The card's surface: the system's Liquid Glass, a frosted blur of what's behind it, or an opaque
/// window-colored fill. The last two draw their own edge and shadow.
private struct CardBackground: ViewModifier {
    let style: PopoverBackground

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: PopoverView.cornerRadius)
        switch style {
        case .glass:
            content.glassEffect(.regular, in: shape)
        case .frosted:
            content
                .background(.regularMaterial, in: shape)
                .overlay(shape.strokeBorder(.primary.opacity(0.15), lineWidth: 1))
                .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
        case .solid:
            content
                .background(.windowBackground, in: shape)
                .overlay(shape.strokeBorder(.primary.opacity(0.15), lineWidth: 1))
                .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
        }
    }
}
