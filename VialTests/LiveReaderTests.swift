import Foundation
import Testing
@testable import Vial

/// Reads the real machine, with loose bounds, to catch a reader that silently returns nothing.
struct LiveReaderTests {
    @Test func cpuReaderReturnsAFraction() async throws {
        var reader = CPUReader()
        let first = reader.read()
        #expect(first == nil, "The first read has nothing to compare against")
        // On an idle Mac the kernel can go a moment without updating the tick counters, and
        // the reader then returns nil for that interval (the app skips the sample), so retry.
        var load: CPULoad?
        for _ in 0..<6 where load == nil {
            try await Task.sleep(for: .milliseconds(500))
            load = reader.read()
        }
        let reading = try #require(load)
        #expect((0...1).contains(reading.total))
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

/// Like the readers above, but for the M2 ones. The SMC isn't public API, so a failure here on a
/// new chip means the key discovery needs another look.
struct LiveM2ReaderTests {
    @Test func temperatureReaderFindsCoreSensors() throws {
        var reader = TemperatureReader()
        let reading = reader.read()
        let temperature = try #require(reading)
        #expect(Temperature.plausible.contains(temperature.average))
        #expect(temperature.hottest >= temperature.average)
    }

    @Test func diskReaderSeesTheStartupDisk() async throws {
        var reader = DiskReader()
        let usage = try #require(reader.usage())
        #expect(usage.total > 0 && usage.free > 0 && usage.free <= usage.total)
        _ = reader.activity()
        try await Task.sleep(for: .milliseconds(300))
        let second = reader.activity()
        let activity = try #require(second)
        #expect(activity.read >= 0 && activity.write >= 0)
    }
}
