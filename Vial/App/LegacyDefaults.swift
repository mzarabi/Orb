import Foundation

/// Vial used to be called Orb, with the bundle id `dev.zarabi.Orb`. The first time it runs it
/// copies the settings it still uses from the old app, then never looks again.
nonisolated enum LegacyDefaults {
    static let oldDomain = "dev.zarabi.Orb"
    static let migratedKey = "migratedFromOrb"
    /// The settings that carry over. The display mode and menu bar metric are gone, so they don't.
    static let keys = [
        "speed", "networkUnit", "cpuSensitivity", "alertsCPU", "alertsMemory", "alertsThermal",
        "appCount", "accent", "alertPalette", "glassTint", "popoverBackground",
    ]

    static func migrate(into defaults: UserDefaults, from old: UserDefaults? = UserDefaults(suiteName: oldDomain)) {
        guard defaults.object(forKey: migratedKey) == nil else { return }
        defaults.set(true, forKey: migratedKey)
        guard let old else { return }
        for key in keys {
            if let value = old.object(forKey: key) { defaults.set(value, forKey: key) }
        }
    }
}
