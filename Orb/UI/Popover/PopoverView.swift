import SwiftUI

/// Two levels: an overview, and a detail page for each metric, which grows out of the ring or
/// tile that was clicked. Drawn as a glass card whose height follows the page being shown.
struct PopoverView: View {
    /// The spring for changing pages, and for the card's height.
    static let pageSpring = Spring(duration: 0.42, bounce: 0.12)
    static let padding: CGFloat = 16
    static let width: CGFloat = 320
    static let cornerRadius: CGFloat = 18

    let model: AppModel
    /// The height the card is heading for, padding included, so the window can make room.
    var onHeightChange: (CGFloat) -> Void = { _ in }
    @State private var page: MetricKind?
    @State private var cardHeight: CGFloat?
    @Namespace private var pages

    init(model: AppModel, page: MetricKind? = nil, onHeightChange: @escaping (CGFloat) -> Void = { _ in }) {
        self.model = model
        self.onHeightChange = onHeightChange
        _page = State(initialValue: page)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let page {
                DetailPage(kind: page, model: model) { self.page = nil }
                    .transition(Self.pageTransition)
                    .modifier(PageHeight { reportHeight($0, for: page) })
            } else {
                Overview(model: model) { page = $0 }
                    .transition(Self.pageTransition)
                    .modifier(PageHeight { reportHeight($0, for: nil) })
            }
        }
        .environment(\.pageNamespace, pages)
        .padding(Self.padding)
        // The card's height is set from the page being shown rather than taken from the
        // content, which holds both pages while they change; that way it moves smoothly.
        .frame(width: Self.width, height: cardHeight, alignment: .topLeading)
        .clipShape(.rect(cornerRadius: Self.cornerRadius))
        .glassEffect(.regular, in: .rect(cornerRadius: Self.cornerRadius))
        .shadow(color: .black.opacity(0.2), radius: 12, y: 4)
        // The ring or tile that was clicked grows into the page's ring or graph, and the rest
        // crossfades. Going back shrinks it into place again.
        .animation(.spring(Self.pageSpring), value: page)
        .onAppear { model.sampler.page = page }
        .onChange(of: page) { _, page in model.sampler.page = page }
    }

    /// The page going away leaves at once and the new one fades in, while the clicked ring or
    /// tile grows into place. Fading the old page out too leaves it showing through the card
    /// as it shrinks, and its tiles flash.
    private static let pageTransition = AnyTransition.asymmetric(insertion: .opacity, removal: .identity)

    /// Only the page being shown sets the height. The one going away is still laid out during
    /// the change and still reports; read `page` here, not when the view was made, or a stale
    /// report from the overview pulls the card back up to its height.
    private func reportHeight(_ height: CGFloat, for reporter: MetricKind?) {
        let height = (height + Self.padding * 2).rounded()
        guard reporter == page, height != cardHeight else { return }
        onHeightChange(height)
        if cardHeight == nil {
            cardHeight = height
        } else {
            withAnimation(.spring(Self.pageSpring)) { cardHeight = height }
        }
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

// MARK: - Shared elements

extension EnvironmentValues {
    /// Links an overview ring or tile to the matching part of its detail page, so one grows
    /// into the other when the page changes.
    @Entry var pageNamespace: Namespace.ID?
}

/// The part of a page that stands for a metric on both levels: its ring, or its graph card.
enum SharedElement: Hashable {
    case ring(MetricKind)
    case card(MetricKind)
}

private struct SharedGeometry: ViewModifier {
    let element: SharedElement
    @Environment(\.pageNamespace) private var namespace

    func body(content: Content) -> some View {
        if let namespace {
            content.matchedGeometryEffect(id: element, in: namespace)
        } else {
            content
        }
    }
}

extension View {
    func shared(_ element: SharedElement) -> some View {
        modifier(SharedGeometry(element: element))
    }
}
