import Testing
@testable import Vial

struct RingBufferTests {
    @Test func keepsElementsInOrderBeforeFull() {
        var buffer = RingBuffer<Int>(capacity: 3)
        buffer.append(1)
        buffer.append(2)
        #expect(buffer.elements == [1, 2])
        #expect(buffer.last == 2)
    }

    @Test func dropsOldestOnceFull() {
        var buffer = RingBuffer<Int>(capacity: 3)
        (1...5).forEach { buffer.append($0) }
        #expect(buffer.elements == [3, 4, 5])
        #expect(buffer.count == 3)
        #expect(buffer.last == 5)
        #expect(buffer.suffix(2) == [4, 5])
        #expect(buffer.suffix(10) == [3, 4, 5])
    }

    @Test func emptyBuffer() {
        let buffer = RingBuffer<Double>(capacity: 2)
        #expect(buffer.isEmpty)
        #expect(buffer.last == nil)
        #expect(buffer.suffix(5).isEmpty)
    }
}
