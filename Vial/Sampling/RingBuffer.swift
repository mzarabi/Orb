/// A fixed-size history that drops its oldest element once full.
nonisolated struct RingBuffer<Element>: Sendable where Element: Sendable {
    let capacity: Int
    private var storage: [Element] = []
    private var head = 0

    init(capacity: Int) {
        precondition(capacity > 0)
        self.capacity = capacity
        storage.reserveCapacity(capacity)
    }

    var count: Int { storage.count }
    var isEmpty: Bool { storage.isEmpty }
    var last: Element? { isEmpty ? nil : storage[(head + storage.count - 1) % storage.count] }

    mutating func append(_ element: Element) {
        if storage.count < capacity {
            storage.append(element)
        } else {
            storage[head] = element
            head = (head + 1) % capacity
        }
    }

    /// The elements, oldest first.
    var elements: [Element] {
        guard storage.count == capacity, head != 0 else { return storage }
        return Array(storage[head...] + storage[..<head])
    }

    /// The newest `n` elements, oldest first.
    func suffix(_ n: Int) -> [Element] {
        Array(elements.suffix(n))
    }
}
