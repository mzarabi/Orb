import SwiftUI

/// Two levels: an overview, and a detail page for each metric, which grows out of the ring or
/// tile that was clicked. Drawn as a glass card whose height follows the page being shown.
struct PopoverView: View {
    /// The spring for changing pages, and for the card's height.
    static let pageSpring = Spring(duration: 0.55, bounce: 0.15)
    /// Temperature's ring has the furthest to travel and memory's is in the middle, so they
    /// take longer.
    static func moveSpring(for kind: MetricKind?) -> Spring {
        switch kind {
        case .temperature: Spring(duration: 0.8, bounce: 0.15)
        case .memory: Spring(duration: 0.65, bounce: 0.15)
        default: pageSpring
        }
    }

    static let padding: CGFloat = 16
    static let width: CGFloat = 320
    static let cornerRadius: CGFloat = 18

    let model: AppModel
    /// The height the card is heading for, padding included, so the window can make room.
    var onHeightChange: (CGFloat) -> Void = { _ in }
    @State private var page: MetricKind?
    /// The detail page in the tree. It stays after `page` goes back to nil until it has faded
    /// out, so it can fade rather than be removed.
    @State private var shownDetail: MetricKind?
    @State private var cardHeight: CGFloat?
    @State private var shrinkTask: Task<Void, Never>?
    /// Each page's natural height, keyed by page (nil is the overview).
    @State private var heights: [MetricKind?: CGFloat] = [:]
    /// How much taller than its own content the card is for the shorter pages, which their
    /// graph fills.
    @State private var graphExtra: CGFloat = 0
    @Namespace private var pages

    init(model: AppModel, page: MetricKind? = nil, onHeightChange: @escaping (CGFloat) -> Void = { _ in }) {
        self.model = model
        self.onHeightChange = onHeightChange
        _page = State(initialValue: page)
        _shownDetail = State(initialValue: page)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Overview(model: model) { go($0) }
                .modifier(PageHeight { report($0, for: nil) })
                .environment(\.isSharedSource, page == nil)
                .compositingGroup()
                .opacity(page == nil ? 1 : 0)
                .animation(page == nil ? Self.fadeIn : Self.fade, value: page)
                .allowsHitTesting(page == nil)
                .accessibilityHidden(page != nil)
            if let shownDetail {
                DetailPage(kind: shownDetail, model: model, extraGraphHeight: graphExtra) { go(nil) }
                    .modifier(PageHeight { report($0, for: shownDetail) })
                    .id(shownDetail)
                    .environment(\.isSharedSource, page != nil)
                    .compositingGroup()
                    .opacity(page == nil ? 0 : 1)
                    .animation(Self.fade, value: page)
                    .allowsHitTesting(page != nil)
                    .accessibilityHidden(page == nil)
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .environment(\.pageNamespace, pages)
        .environment(\.orbAccent, model.store.accent.color)
        .padding(Self.padding)
        // The card's height is set from the page being shown rather than taken from the
        // content, which holds both pages while they change; that way it moves smoothly.
        .frame(width: Self.width, height: cardHeight, alignment: .topLeading)
        .clipShape(.rect(cornerRadius: Self.cornerRadius))
        .modifier(CardBackground(style: model.preferences.popoverBackground, tint: model.preferences.glassTint))
        .shadow(color: .black.opacity(0.2), radius: 12, y: 4)
        .onAppear { model.sampler.page = page }
        .onChange(of: page) { _, page in model.sampler.page = page }
    }

    /// The overview coming back waits for the card to grow, so its bottom tiles aren't swept
    /// by the card's edge as they fade in.
    private static let fadeIn = Animation.easeInOut(duration: 0.28).delay(0.14)
    private static let fade = Animation.easeInOut(duration: 0.24)

    private func go(_ target: MetricKind?) {
        let moving = target ?? page
        withAnimation(.spring(Self.moveSpring(for: moving))) {
            if let target {
                if target != shownDetail {
                    graphExtra = 0
                    heights[target] = nil
                }
                shownDetail = target
            }
            page = target
        }
        fitCard()
        guard target == nil else { return }
        let settled = Self.moveSpring(for: moving).settlingDuration + 0.1
        DispatchQueue.main.asyncAfter(deadline: .now() + settled) {
            if page == nil { shownDetail = nil }
        }
    }

    /// Pages that are shorter than the overview keep its height, so the card doesn't resize
    /// for them. Only the page being shown (or the overview, which it follows) sets the height.
    private func report(_ height: CGFloat, for reporter: MetricKind?) {
        guard height > 0, reporter == nil || reporter == shownDetail else { return }
        heights[reporter] = (height + Self.padding * 2).rounded()
        if let overview = heights[nil] {
            if let reporter {
                let natural = heights[reporter, default: 0] - graphExtra
                let extra = max(0, overview - natural)
                if extra != graphExtra { graphExtra = extra }
            }
        }
        if reporter == page || reporter == nil { fitCard() }
    }

    private func fitCard() {
        guard let own = heights[page] else { return }
        setHeight(max(own, heights[nil] ?? 0))
    }

    /// A shorter card waits for the page to fade first, and the wait can be cancelled: going
    /// straight on to another tall page must not leave the card shrinking under it.
    private func setHeight(_ height: CGFloat) {
        shrinkTask?.cancel()
        shrinkTask = nil
        onHeightChange(height)
        guard height != cardHeight else { return }
        guard let current = cardHeight else {
            cardHeight = height
            return
        }
        let spring = Animation.spring(Self.pageSpring)
        guard height < current else {
            withAnimation(spring) { cardHeight = height }
            return
        }
        shrinkTask = Task {
            try? await Task.sleep(for: .milliseconds(140))
            guard !Task.isCancelled else { return }
            withAnimation(spring) { cardHeight = height }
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
    @Entry var orbAccent = Color.accentColor
    @Entry var pageNamespace: Namespace.ID?
    /// Whether this page is the one shown, so its shared elements set the frame the other
    /// page's follow.
    @Entry var isSharedSource = true
}

/// The part of a page that stands for a metric on both levels: its ring, or its graph card.
enum SharedElement: Hashable {
    case ring(MetricKind)
    case card(MetricKind)
}

private struct SharedGeometry: ViewModifier {
    let element: SharedElement
    @Environment(\.pageNamespace) private var namespace
    @Environment(\.isSharedSource) private var isSource

    func body(content: Content) -> some View {
        if let namespace {
            content.matchedGeometryEffect(id: element, in: namespace, isSource: isSource)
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

extension View {
    /// A ring's text is not carried with the ring as it moves between pages, since the two
    /// sizes differ and it looked loose. It goes at once and comes back once the ring lands.
    func ringTextVisible(_ visible: Bool) -> some View {
        opacity(visible ? 1 : 0)
            .animation(visible ? .easeOut(duration: 0.2).delay(0.12) : .easeOut(duration: 0.08), value: visible)
    }
}

/// The card's surface: the system's glass, a frosted blur of what's behind it, or an opaque
/// window-colored fill. The last two draw their own edge and shadow.
private struct CardBackground: ViewModifier {
    let style: PopoverBackground
    let tint: Double
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: PopoverView.cornerRadius)
        switch style {
        case .glass:
            content.glassEffect(.regular, in: shape)
        case .clear:
            // The scrim sits inside the glass, under the content, so the glass still shows
            // through but text stays readable over a bright or busy background.
            content
                .background((scheme == .dark ? Color.black : Color.white).opacity(tint * 0.5), in: shape)
                .glassEffect(.clear, in: shape)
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
