import SwiftUI

/// One metric in depth, in the overview's visual language: a header, a large ring with its
/// breakdown beside it, a graph card stretched over the history there is, and, for CPU and
/// Memory, the apps using the most.
struct DetailPage: View {
    @Environment(\.vialAccent) private var accent
    let kind: MetricKind
    let model: AppModel
    /// Room to spare on the page, which the graph takes.
    var extraGraphHeight: CGFloat = 0
    let back: () -> Void

    private var store: MetricsStore { model.store }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            hero
            graphCard
            if kind == .cpu || kind == .memory {
                TopApps(kind: kind, entries: store.processes, count: store.appCount)
            }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 6) {
            Button(action: back) {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.left")
                        .foregroundStyle(.secondary)
                    Text(kind.title)
                        .font(.headline)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.leftArrow, modifiers: [])
            .accessibilityLabel("Back to overview")
            Spacer()
            if let fact {
                Text(fact)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// One useful fact about the hardware, on the right of the header.
    private var fact: String? {
        switch kind {
        case .cpu: "\(ProcessInfo.processInfo.activeProcessorCount) cores"
        case .memory: store.memory.map { Format.bytes($0.total) }
        case .temperature: nil
        case .network: nil
        case .disk: store.disk.map { Format.diskBytes($0.total) }
        }
    }

    // MARK: Hero

    @ViewBuilder private var hero: some View {
        switch kind {
        case .network:
            NetworkHero(rate: store.network, unit: store.networkUnit)
        default:
            HStack(spacing: 18) {
                SegmentRing(segments: segments, text: ringText, caption: ringCaption)
                    .frame(width: 96, height: 96)
                    .shared(.ring(kind))
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(keys, id: \.label) { KeyRow(key: $0) }
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: kind == .cpu || kind == .memory ? Self.processHeroHeight : nil)
        }
    }

    private static let processHeroHeight: CGFloat = 120

    private var tint: Color { store.summary(for: kind).tint ?? accent }

    private var segments: [RingSegment] {
        switch kind {
        case .cpu:
            guard let cpu = store.cpu else { return [] }
            return [RingSegment(fraction: cpu.user, color: tint), RingSegment(fraction: cpu.system, color: .purple)]
        case .memory:
            guard let memory = store.memory, memory.total > 0 else { return [] }
            let total = Double(memory.total)
            return [
                RingSegment(fraction: Double(memory.app) / total, color: tint),
                RingSegment(fraction: Double(memory.wired) / total, color: .purple),
                RingSegment(fraction: Double(memory.compressed) / total, color: .teal),
            ]
        case .temperature:
            return [RingSegment(fraction: store.ringReading(for: .temperature).fraction, color: tint)]
        case .disk:
            return [RingSegment(fraction: store.disk?.fraction ?? 0, color: tint)]
        case .network:
            return []
        }
    }

    private var ringText: String {
        switch kind {
        case .disk: store.disk.map { Format.diskBytes($0.free) } ?? "–"
        default: store.summary(for: kind).value
        }
    }

    private var ringCaption: String? {
        switch kind {
        case .disk: store.disk == nil ? nil : "free"
        case .temperature: store.temperature == nil ? nil : "average"
        default: nil
        }
    }

    private var keys: [Key] {
        switch kind {
        case .cpu:
            guard let cpu = store.cpu else { return [] }
            return [
                Key("User", Format.percent(cpu.user), color: tint),
                Key("System", Format.percent(cpu.system), color: .purple),
                Key("Idle", Format.percent(1 - cpu.total), color: .primary.opacity(0.25)),
            ]
        case .memory:
            guard let memory = store.memory else { return [] }
            return [
                Key("App", Format.bytes(memory.app), color: tint),
                Key("Wired", Format.bytes(memory.wired), color: .purple),
                Key("Compressed", Format.bytes(memory.compressed), color: .teal),
                Key("Swap", Format.bytes(memory.swapUsed)),
                Key("Pressure", memory.pressure.title),
            ]
        case .temperature:
            var keys: [Key] = []
            if let temperature = store.temperature {
                keys.append(Key("Hottest core", Format.degrees(temperature.hottest)))
            }
            keys.append(Key("Thermal", store.thermalState.title))
            return keys
        case .disk:
            guard let disk = store.disk else { return [] }
            return [
                Key("Used", Format.diskBytes(disk.used), color: tint),
                Key("Free", Format.diskBytes(disk.free), color: .primary.opacity(0.25)),
            ]
        case .network:
            return []
        }
    }

    // MARK: Graph

    private var graphCard: some View {
        let history = graphHistory
        let count = min(history.main.count, MetricsStore.historyLength)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(kind == .disk ? "Activity" : "Recent")
                Spacer()
                Text(graphNote ?? Format.span(history.main.span(last: count)))
                    .monospacedDigit()
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 12)
            AreaGraph(main: history.main.suffix(count), secondary: history.secondary?.suffix(count),
                      color: tint, ceiling: history.ceiling, floor: history.floor, bottom: history.bottom)
                .frame(height: 54 + extraGraphHeight)
        }
        .padding(.top, 10)
        .background(.primary.opacity(0.06), in: .rect(cornerRadius: 14))
        .clipShape(.rect(cornerRadius: 14))
    }

    private struct GraphHistory {
        var main: History
        var secondary: History?
        var ceiling: Double?
        var floor: Double = 0
        var bottom: Double = 0
    }

    private var graphHistory: GraphHistory {
        switch kind {
        case .cpu: GraphHistory(main: store.cpuHistory, ceiling: 1)
        case .memory: GraphHistory(main: store.memoryHistory, ceiling: 1)
        case .temperature: GraphHistory(main: store.temperatureHistory, ceiling: 100, bottom: 30)
        case .network: GraphHistory(main: store.downHistory, secondary: store.upHistory, floor: 10_000)
        case .disk: GraphHistory(main: store.diskHistory, floor: 1_000_000)
        }
    }

    /// Disk shows the current read and write speeds where the others show the time span.
    private var graphNote: String? {
        guard kind == .disk, let activity = store.diskActivity else { return nil }
        return "read \(Format.rate(activity.read)) · write \(Format.rate(activity.write))"
    }
}

// MARK: - Ring

struct RingSegment: Equatable {
    var fraction: Double
    var color: Color
}

/// A ring split into consecutive colored segments, with a value in the middle.
private struct SegmentRing: View {
    let segments: [RingSegment]
    let text: String
    var caption: String?
    @State private var drawn = false
    @Environment(\.isSharedSource) private var shown

    var body: some View {
        ZStack {
            Circle().stroke(.quaternary, lineWidth: 9)
            // Drawn last to first so each segment's rounded start sits on top of the one before.
            ForEach(Array(ranges.enumerated().reversed()), id: \.offset) { _, range in
                Circle()
                    .trim(from: range.start, to: range.end)
                    .stroke(range.color, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            VStack(spacing: 0) {
                Text(text)
                    .font(.system(size: text.count > 4 ? 17 : 22, weight: .semibold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                if let caption {
                    Text(caption)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 12)
            .ringTextVisible(shown && drawn)
        }
        .animation(.smooth(duration: 0.6), value: segments)
        .animation(.smooth(duration: 0.9), value: drawn)
        .onAppear { drawn = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([text, caption].compactMap(\.self).joined(separator: " "))
    }

    private var ranges: [(start: Double, end: Double, color: Color)] {
        var start = 0.0
        return segments.compactMap { segment in
            let fraction = min(max(segment.fraction, 0), 1 - start)
            defer { start += fraction }
            guard fraction > 0.001 else { return nil }
            let scale = drawn ? 1 : 0.0
            return (start * scale, (start + fraction) * scale, segment.color)
        }
    }
}

private struct Key {
    let label: String
    let value: String
    var color: Color?

    init(_ label: String, _ value: String, color: Color? = nil) {
        self.label = label
        self.value = value
        self.color = color
    }
}

private struct KeyRow: View {
    let key: Key

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(key.color ?? .clear)
                .frame(width: 8, height: 8)
            Text(key.label)
                .foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Text(key.value)
                .monospacedDigit()
        }
        .font(.callout)
        .accessibilityElement(children: .combine)
    }
}

/// Network has two rates rather than a share of something, so it gets two big values
/// instead of a ring, colored like their lines in the graph.
private struct NetworkHero: View {
    @Environment(\.vialAccent) private var accent
    let rate: NetworkRate?
    let unit: NetworkUnit

    var body: some View {
        HStack(spacing: 10) {
            block("Download", value: rate?.down, color: accent)
            block("Upload", value: rate?.up, color: .purple)
        }
    }

    private func block(_ title: String, value: Double?, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(title)
            }
            .font(.callout)
            .foregroundStyle(.secondary)
            Text(value.map { Format.rate($0, unit: unit) } ?? "–")
                .font(.system(size: 20, weight: .semibold))
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.primary.opacity(0.06), in: .rect(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Graph

/// A line with a soft fill under it, stretched across the full width for however many
/// samples there are.
private struct AreaGraph: View {
    let main: [Double]
    var secondary: [Double]?
    let color: Color
    var ceiling: Double?
    var floor: Double = 0
    var bottom: Double = 0

    var body: some View {
        let top = ceiling ?? max((main + (secondary ?? [])).max() ?? 0, floor)
        let capacity = max(main.count, 2)
        let line = Sparkline(values: main, ceiling: top, bottom: bottom, capacity: capacity)
        ZStack {
            SparklineArea(line: line).fill(color.opacity(0.2))
            if let secondary {
                Sparkline(values: secondary, ceiling: top, bottom: bottom, capacity: capacity)
                    .stroke(Color.purple, style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
            }
            line.stroke(color, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
        }
        .padding(.top, 4)
        .accessibilityHidden(true)
    }
}

// MARK: - Apps

/// The apps using the most CPU or memory, each with a bar showing its share relative to
/// the top one.
private struct TopApps: View {
    let kind: MetricKind
    let entries: [ProcessEntry]?
    let count: Int

    private static let placeholder = ProcessEntry(id: "", name: "Loading apps", isApp: false, cpu: 0, memory: 0)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Using the most")
                .font(.caption)
                .foregroundStyle(.secondary)
            let top = entries.map { ProcessReader.top($0, by: kind, count: count) } ?? []
            let largest = top.first.map(value) ?? 1
            // Always `count` rows, so the card keeps its height while the list loads (the first
            // `ps` run lands just after the page opens) and when fewer apps are running.
            ForEach(0..<count, id: \.self) { index in
                if index < top.count {
                    let entry = top[index]
                    AppRow(entry: entry, share: largest > 0 ? value(entry) / largest : 0,
                           text: kind == .memory ? Format.bytes(entry.memory) : Format.percent(entry.cpu))
                } else {
                    AppRow(entry: Self.placeholder, share: 0.4, text: "00%")
                        .redacted(reason: .placeholder)
                        .opacity(entries == nil ? 0.5 : 0)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.primary.opacity(0.06), in: .rect(cornerRadius: 14))
    }

    private func value(_ entry: ProcessEntry) -> Double {
        kind == .memory ? Double(entry.memory) : entry.cpu
    }
}

private struct AppRow: View {
    @Environment(\.vialAccent) private var accent
    let entry: ProcessEntry
    let share: Double
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(nsImage: IconCache.icon(for: entry.id))
                .resizable()
                .frame(width: 18, height: 18)
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.name)
                    .lineLimit(1)
                    .truncationMode(.middle)
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.primary.opacity(0.1))
                        Capsule().fill(accent)
                            .frame(width: max(proxy.size.width * share, 3))
                    }
                }
                .frame(height: 3)
            }
            Text(text)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(minWidth: 44, alignment: .trailing)
        }
        .font(.callout)
        .accessibilityElement(children: .combine)
    }
}

/// App icons are looked up once each; the list refreshes every 2 s. A process outside an
/// app gets the system's icon for its executable.
private enum IconCache {
    private static var icons: [String: NSImage] = [:]

    static func icon(for path: String) -> NSImage {
        if let icon = icons[path] { return icon }
        let icon = NSWorkspace.shared.icon(forFile: path)
        icons[path] = icon
        return icon
    }
}
