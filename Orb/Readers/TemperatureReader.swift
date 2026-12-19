import Foundation

nonisolated struct Temperature: Sendable, Equatable {
    /// Degrees Celsius across the CPU core sensors.
    var average: Double
    var hottest: Double

    /// Readings outside this range are broken sensors, not temperatures.
    static let plausible = 10.0...110.0

    static func summarize(_ readings: [Double]) -> Temperature? {
        let valid = readings.filter { plausible.contains($0) }
        guard let hottest = valid.max() else { return nil }
        return Temperature(average: valid.reduce(0, +) / Double(valid.count), hottest: hottest)
    }

    /// Whether an SMC key is a CPU core temperature. Apple Silicon names performance-core
    /// sensors `Tp..` and efficiency-core sensors `Te..` (and on some M3s, `Tf0.`); other `Tf`
    /// keys include fixed values that never change, so they're left out.
    ///
    /// exelban/stats keeps per-chip key lists instead. Matching by prefix was chosen after a
    /// load test on an M3 Pro, where the `Tp`/`Te` keys tracked load (average 49 → 65 °C) and
    /// the HID `PMU tdie` sensors barely moved. See PLAN.md §5.
    static func isCoreSensor(_ key: String) -> Bool {
        key.hasPrefix("Tp") || key.hasPrefix("Te") || key.hasPrefix("Tf0")
    }
}

/// CPU temperature from the SMC. The SMC isn't public API: if it can't be opened or has no
/// matching keys, this returns nil and Orb falls back to the system's thermal state.
nonisolated struct TemperatureReader {
    private var keys: [SMCKeyInfo]?
    private static let floatType = fourCharCode("flt ")

    mutating func read() -> Temperature? {
        if keys == nil { keys = Self.discoverKeys() }
        guard let keys, !keys.isEmpty else { return nil }
        return Temperature.summarize(keys.compactMap(Self.value))
    }

    /// Walks every SMC key once and keeps the CPU core sensors that currently read sensibly.
    private static func discoverKeys() -> [SMCKeyInfo] {
        guard smc_open() else { return [] }
        var found: [SMCKeyInfo] = []
        for index in 0..<smc_key_count() {
            let key = smc_key_at(index)
            guard key != 0, Temperature.isCoreSensor(name(of: key)) else { continue }
            var info = SMCKeyInfo()
            guard smc_key_info(key, &info), info.type == floatType, info.size == 4,
                  let value = value(of: info), Temperature.plausible.contains(value) else { continue }
            found.append(info)
        }
        return found
    }

    private static func value(of info: SMCKeyInfo) -> Double? {
        var bytes = [UInt8](repeating: 0, count: 32)
        guard smc_read(info, &bytes) else { return nil }
        return Double(bytes.withUnsafeBytes { $0.loadUnaligned(as: Float32.self) })
    }

    static func name(of key: UInt32) -> String {
        String(decoding: [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: key >> $0) }, as: UTF8.self)
    }

    static func fourCharCode(_ string: String) -> UInt32 {
        string.utf8.reduce(0) { $0 << 8 | UInt32($1) }
    }
}
