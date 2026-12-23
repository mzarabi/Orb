import Testing
@testable import Vial

struct FormatTests {
    @Test(arguments: [(0.0, "0%"), (0.234, "23%"), (0.999, "100%"), (1.5, "100%"), (-0.1, "0%")])
    func percent(fraction: Double, expected: String) {
        #expect(Format.percent(fraction) == expected)
    }

    @Test(arguments: [
        (0.0, "0K"), (20.0, "0K"), (840.0, "0.8K"), (8_400.0, "8.4K"), (340_000.0, "340K"),
        (999_400.0, "999K"), (999_600.0, "1.0M"), (1_234_567.0, "1.2M"), (12_000_000.0, "12M"), (2.5e9, "2.5G"),
    ])
    func compactRate(bytesPerSecond: Double, expected: String) {
        #expect(Format.compactRate(bytesPerSecond) == expected)
    }

    @Test func compactRateNeverExceedsFourCharacters() {
        var value = 1.0
        while value < 1e13 {
            #expect(Format.compactRate(value).count <= 4, "\(value)")
            value *= 1.37
        }
    }

    @Test func rateSpellsOutUnit() {
        #expect(Format.rate(1_234_567) == "1.2 MB/s")
        #expect(Format.rate(1_234_567, unit: .bits) == "9.9 Mb/s")
    }

    @Test(arguments: [(0.0, "0K"), (1_000.0, "8.0K"), (125_000.0, "1.0M"), (12_500_000.0, "100M"), (2.5e9, "20G")])
    func compactRateInBits(bytesPerSecond: Double, expected: String) {
        #expect(Format.compactRate(bytesPerSecond, unit: .bits) == expected)
    }

    @Test(arguments: [(UInt64(512 * 1_048_576), "512 MB"), (UInt64(2_254_857_830), "2.1 GB"), (UInt64(17_179_869_184), "16 GB")])
    func bytes(value: UInt64, expected: String) {
        #expect(Format.bytes(value) == expected)
    }

    @Test(arguments: [(59.0, "0m"), (720.0, "12m"), (15_120.0, "4h 12m"), (273_600.0, "3d 4h")])
    func uptime(seconds: Double, expected: String) {
        #expect(Format.uptime(seconds) == expected)
    }

    @Test(arguments: [(0.0, TubeLevel.sliver), (0.1, TubeLevel.sliver), (0.13, 0.25), (0.4, 0.5), (0.62, 0.5), (0.63, 0.75), (0.95, 1.0)])
    func tubeLevelSnapsToSteps(load: Double, expected: Double) {
        #expect(TubeLevel.fill(for: load) == expected)
    }

    @Test(arguments: [(-0.1, TubeLevel.sliver), (0.0, TubeLevel.sliver), (0.05, TubeLevel.sliver), (0.5, 0.5), (0.72, 0.75), (1.0, 1.0), (1.4, 1.0)])
    func memoryTubeSnapsToEighths(fraction: Double, expected: Double) {
        #expect(TubeLevel.tube(for: fraction) == expected)
    }
}
