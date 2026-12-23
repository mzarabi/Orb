import Foundation

/// All number formatting lives here. Menu bar strings must keep a stable width as values
/// change, so they're short and use a fixed set of shapes ("23%", "1.2M", "340K").
nonisolated enum Format {
    static func percent(_ fraction: Double) -> String {
        "\(Int((min(max(fraction, 0), 1) * 100).rounded()))%"
    }

    /// Bytes (or bits) per second in at most four characters, using decimal units: "0K", "8.4K",
    /// "340K", "1.2M", "12G".
    static func compactRate(_ bytesPerSecond: Double, unit: NetworkUnit = .bytes) -> String {
        var value = max(bytesPerSecond, 0) * (unit == .bits ? 8 : 1) / 1000
        for unit in ["K", "M", "G"] {
            if value < 9.95 { return value < 0.05 ? "0\(unit)" : String(format: "%.1f%@", value, unit) }
            if value < 999.5 { return "\(Int(value.rounded()))\(unit)" }
            value /= 1000
        }
        return "\(Int(value.rounded()))T"
    }

    /// Bytes (or bits) per second for the popover, with the unit spelled out: "1.2 MB/s", "9.9 Mb/s".
    static func rate(_ bytesPerSecond: Double, unit: NetworkUnit = .bytes) -> String {
        let compact = compactRate(bytesPerSecond, unit: unit)
        return "\(compact.dropLast()) \(compact.last!)\(unit == .bits ? "b" : "B")/s"
    }

    static func degrees(_ celsius: Double) -> String {
        "\(Int(celsius.rounded()))°"
    }

    static func bytes(_ bytes: UInt64) -> String {
        let gb = Double(bytes) / 1_073_741_824
        if gb >= 1000 { return String(format: "%.1f TB", gb / 1024) }
        if gb >= 10 { return "\(Int(gb.rounded())) GB" }
        if gb >= 1 { return String(format: "%.1f GB", gb) }
        return "\(Int((Double(bytes) / 1_048_576).rounded())) MB"
    }

    /// Disk sizes in decimal units, as Finder shows them ("412 GB", "1.0 TB").
    static func diskBytes(_ bytes: UInt64) -> String {
        let gb = Double(bytes) / 1e9
        if gb >= 999.5 { return String(format: "%.1f TB", gb / 1000) }
        if gb >= 10 { return "\(Int(gb.rounded())) GB" }
        return String(format: "%.1f GB", gb)
    }

    /// How long a graph covers: "last 45 s", "last 2 min".
    static func span(_ seconds: Double) -> String {
        if seconds < 60 { return "last \(max(Int(seconds.rounded()), 1)) s" }
        return "last \(Int((seconds / 60).rounded())) min"
    }

    static func uptime(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds) / 60
        let (days, hours, mins) = (minutes / 1440, minutes / 60 % 24, minutes % 60)
        if days > 0 { return "\(days)d \(hours)h" }
        if hours > 0 { return "\(hours)h \(mins)m" }
        return "\(mins)m"
    }
}
