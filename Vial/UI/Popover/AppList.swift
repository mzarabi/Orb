import SwiftUI

/// The apps using the most CPU or memory, with their icons. Always `count` rows, so a tower keeps
/// its height while the first `ps` run lands just after the popover opens and when fewer apps run.
struct AppList: View {
    let kind: MetricKind
    let entries: [ProcessEntry]?
    let count: Int

    private static let placeholder = ProcessEntry(id: "", name: "Loading apps", isApp: false, cpu: 0, memory: 0)

    var body: some View {
        let top = entries.map { ProcessReader.top($0, by: kind, count: count) } ?? []
        VStack(alignment: .leading, spacing: 10) {
            ForEach(0..<count, id: \.self) { index in
                if index < top.count {
                    let entry = top[index]
                    AppRow(entry: entry, text: kind == .memory ? Format.bytes(entry.memory) : Format.percent(entry.cpu))
                } else {
                    AppRow(entry: Self.placeholder, text: "00%")
                        .redacted(reason: .placeholder)
                        .opacity(entries == nil ? 0.5 : 0)
                        .accessibilityHidden(true)
                }
            }
        }
    }
}

private struct AppRow: View {
    let entry: ProcessEntry
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(nsImage: IconCache.icon(for: entry.id))
                .resizable()
                .frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 0) {
                Text(entry.name)
                    .font(.system(size: 12.5, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(text)
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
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
