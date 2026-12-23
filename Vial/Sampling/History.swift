/// A metric's recent values with the time each was taken, so a graph can say how long a
/// stretch it shows.
nonisolated struct History: Sendable {
    private var values: RingBuffer<Double>
    private var times: RingBuffer<Double>

    init(capacity: Int) {
        values = RingBuffer(capacity: capacity)
        times = RingBuffer(capacity: capacity)
    }

    var count: Int { values.count }
    var isEmpty: Bool { values.isEmpty }
    var last: Double? { values.last }

    mutating func append(_ value: Double, at time: Double) {
        values.append(value)
        times.append(time)
    }

    /// The newest `n` values, oldest first.
    func suffix(_ n: Int) -> [Double] {
        values.suffix(n)
    }

    /// Seconds between the oldest and newest of the newest `n` values.
    func span(last n: Int) -> Double {
        let recent = times.suffix(n)
        guard let first = recent.first, let last = recent.last else { return 0 }
        return last - first
    }
}
