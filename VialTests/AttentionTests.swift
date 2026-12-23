import Foundation
import Testing
@testable import Vial

struct AttentionTests {
    /// Feeds one CPU reading every `interval` seconds and returns the last result.
    private func run(_ monitor: inout AttentionMonitor, loads: [Double], interval: Double = 2, start: Double = 0) -> Attention? {
        var result: Attention?
        for (index, load) in loads.enumerated() {
            result = monitor.update(time: start + Double(index) * interval, cpu: load, pressure: .normal, thermal: .nominal)
        }
        return result
    }

    @Test func calmMacNeedsNothing() {
        var monitor = AttentionMonitor()
        #expect(run(&monitor, loads: Array(repeating: 0.3, count: 10)) == nil)
    }

    @Test func briefSpikeIsIgnored() {
        var monitor = AttentionMonitor()
        #expect(run(&monitor, loads: [0.2, 0.2, 1, 1, 1]) == nil)
    }

    @Test func sustainedLoadAsksForAttention() {
        var monitor = AttentionMonitor()
        #expect(run(&monitor, loads: Array(repeating: 0.95, count: 6)) == Attention(reason: .cpu, severity: .warning))
    }

    @Test func worksAtTheRelaxedSpeed() {
        var monitor = AttentionMonitor()
        #expect(run(&monitor, loads: [0.95, 0.95, 0.95], interval: 5) == Attention(reason: .cpu, severity: .warning))
    }

    @Test func hysteresisKeepsItFromFlickering() {
        var monitor = AttentionMonitor()
        _ = run(&monitor, loads: Array(repeating: 0.95, count: 6))
        // Dipping just under the entry threshold isn't enough to clear it.
        #expect(run(&monitor, loads: Array(repeating: 0.8, count: 6), start: 12) != nil)
        // Dropping below the exit threshold is.
        #expect(run(&monitor, loads: Array(repeating: 0.4, count: 6), start: 24) == nil)
    }

    @Test func memoryPressureMapsToSeverity() {
        var monitor = AttentionMonitor()
        #expect(monitor.update(time: 0, cpu: 0.1, pressure: .warning, thermal: .nominal) == Attention(reason: .memory, severity: .warning))
        #expect(monitor.update(time: 1, cpu: 0.1, pressure: .critical, thermal: .nominal) == Attention(reason: .memory, severity: .critical))
    }

    @Test func fairThermalStateIsNormalUnderLoad() {
        var monitor = AttentionMonitor()
        #expect(monitor.update(time: 0, cpu: 0.1, pressure: .normal, thermal: .fair) == nil)
        #expect(monitor.update(time: 1, cpu: 0.1, pressure: .normal, thermal: .serious) == Attention(reason: .thermal, severity: .warning))
    }

    @Test func mostSevereWinsThenThermalOverMemory() {
        var monitor = AttentionMonitor()
        #expect(monitor.update(time: 0, cpu: 0.1, pressure: .critical, thermal: .serious) == Attention(reason: .memory, severity: .critical))
        #expect(monitor.update(time: 1, cpu: 0.1, pressure: .warning, thermal: .serious) == Attention(reason: .thermal, severity: .warning))
    }
}

struct TemperatureTests {
    @Test func summarizeDropsImplausibleReadings() throws {
        let temperature = try #require(Temperature.summarize([40, 50, 0, 3, 129, 60]))
        #expect(temperature.average == 50)
        #expect(temperature.hottest == 60)
    }

    @Test func summarizeIsNilWithoutReadings() {
        #expect(Temperature.summarize([0, 200]) == nil)
    }

    @Test(arguments: ["Tp01", "Tp1S", "Te05", "Tf04"])
    func coreSensors(key: String) {
        #expect(Temperature.isCoreSensor(key))
    }

    @Test(arguments: ["Tf16", "Tf26", "Ts0i", "TB0T", "Tg05"])
    func otherSensors(key: String) {
        #expect(!Temperature.isCoreSensor(key))
    }

    @Test func fourCharCodesRoundTrip() {
        let code = TemperatureReader.fourCharCode("Tp1S")
        #expect(code == 0x5470_3153)
        #expect(TemperatureReader.name(of: code) == "Tp1S")
    }

    @Test func degrees() {
        #expect(Format.degrees(47.6) == "48°")
        #expect(Format.bytes(2_199_023_255_552) == "2.0 TB")
        #expect(Format.diskBytes(412_000_000_000) == "412 GB")
        #expect(Format.diskBytes(994_662_584_320) == "995 GB")
        #expect(Format.diskBytes(1_200_000_000_000) == "1.2 TB")
        #expect(Format.span(0) == "last 1 s")
        #expect(Format.span(44.6) == "last 45 s")
        #expect(Format.span(130) == "last 2 min")
    }

    private func busy(_ load: Double, config: AttentionConfig) -> Attention? {
        var monitor = AttentionMonitor()
        var result: Attention?
        for index in 0..<6 {
            result = monitor.update(time: Double(index) * 2, cpu: load, pressure: .normal, thermal: .nominal, config: config)
        }
        return result
    }

    @Test func relaxedSensitivityIgnoresNinetyPercent() {
        #expect(busy(0.9, config: AttentionConfig(cpuEnter: 0.95)) == nil)
    }

    @Test func sensitiveSensitivityReactsAtEightyPercent() {
        #expect(busy(0.8, config: AttentionConfig(cpuEnter: 0.75)) == Attention(reason: .cpu, severity: .warning))
    }

    @Test func disabledKindsStaySilent() {
        var monitor = AttentionMonitor()
        let config = AttentionConfig(cpu: false, memory: false, thermal: false)
        var result: Attention?
        for index in 0..<6 {
            result = monitor.update(time: Double(index) * 2, cpu: 1, pressure: .critical, thermal: .critical, config: config)
        }
        #expect(result == nil)
    }

    @MainActor @Test func alertPalettesKeepWarningAndCriticalApart() {
        for palette in AlertPalette.allCases {
            #expect(palette.warning != palette.critical)
            #expect(palette.warningNS != palette.criticalNS)
        }
    }
}
