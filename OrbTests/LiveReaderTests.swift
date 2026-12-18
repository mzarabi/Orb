import Foundation
import Testing
@testable import Orb

/// Reads the real machine, with loose bounds, to catch a reader that silently returns nothing.
struct LiveReaderTests {
    @Test func cpuReaderReturnsAFraction() async throws {
        var reader = CPUReader()
        let first = reader.read()
        #expect(first == nil, "The first read has nothing to compare against")
        try await Task.sleep(for: .milliseconds(500))
        let second = reader.read()
        let load = try #require(second)
        #expect((0...1).contains(load.total))
    }

    @Test func memoryReaderMatchesThisMac() throws {
        let memory = try #require(MemoryReader().read())
        #expect(memory.total == ProcessInfo.processInfo.physicalMemory)
        #expect(memory.used > 0 && memory.used <= memory.total)
    }

    @Test func networkReaderSeesTraffic() async throws {
        var reader = NetworkReader()
        let current = reader.currentCounters()
        let counters = try #require(current)
        #expect(counters.received > 0, "This Mac has received data since boot")
        _ = reader.read()
        try await Task.sleep(for: .milliseconds(500))
        let second = reader.read()
        let rate = try #require(second)
        #expect(rate.down >= 0 && rate.up >= 0)
    }
}
