/// How full a menu bar tube is drawn for a given load. At 16 pt small differences can't be
/// seen, so the level snaps to quarters, and an idle Mac keeps a thin sliver so a tube never
/// looks empty or broken.
nonisolated enum TubeLevel {
    static let sliver = 0.12

    static func fill(for load: Double) -> Double {
        let load = min(max(load, 0), 1)
        if load < 0.125 { return sliver }
        return max(0.25, (load * 4).rounded() / 4)
    }

    /// How full the memory tube is drawn. A tube is about 13 pt tall, so eighths are as fine as
    /// it can show, and it keeps a sliver like the CPU tube so it never looks empty.
    static func tube(for fraction: Double) -> Double {
        let fraction = min(max(fraction, 0), 1)
        if fraction < 0.0625 { return sliver }
        return max(0.125, (fraction * 8).rounded() / 8)
    }
}
