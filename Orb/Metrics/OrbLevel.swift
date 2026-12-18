/// How full the menu bar orb is drawn for a given load. At 16 pt small differences can't be
/// seen, so the level snaps to quarters, and an idle Mac keeps a thin sliver so the orb never
/// looks empty or broken.
nonisolated enum OrbLevel {
    static let sliver = 0.12

    static func fill(for load: Double) -> Double {
        let load = min(max(load, 0), 1)
        if load < 0.125 { return sliver }
        return max(0.25, (load * 4).rounded() / 4)
    }
}
