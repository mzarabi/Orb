import Testing
@testable import Vial

struct ReaderMathTests {
    @Test func cpuLoadFromTickDeltas() throws {
        let old = CPUTicks(user: 100, system: 50, idle: 800, nice: 50)
        let new = CPUTicks(user: 160, system: 70, idle: 900, nice: 70)
        let load = try #require(CPULoad.between(old, new))
        // 80 user+nice, 20 system, 100 idle.
        #expect(load.user == 0.4)
        #expect(load.system == 0.1)
        #expect(load.total == 0.5)
    }

    @Test func cpuLoadSurvivesCounterWraparound() throws {
        let old = CPUTicks(user: .max - 9, system: 0, idle: .max - 9, nice: 0)
        let new = CPUTicks(user: 10, system: 0, idle: 10, nice: 0)
        let load = try #require(CPULoad.between(old, new))
        #expect(load.total == 0.5)
    }

    @Test func cpuLoadIsNilWhenNoTimePassed() {
        let ticks = CPUTicks(user: 1, system: 1, idle: 1, nice: 1)
        #expect(CPULoad.between(ticks, ticks) == nil)
    }

    @Test func networkRatePerSecond() throws {
        let rate = try #require(NetworkRate.between(NetworkCounters(received: 1000, sent: 100),
                                                    NetworkCounters(received: 5000, sent: 300), seconds: 2))
        #expect(rate.down == 2000)
        #expect(rate.up == 100)
    }

    @Test func networkRateSkipsCounterReset() {
        let rate = NetworkRate.between(NetworkCounters(received: 5000, sent: 300),
                                       NetworkCounters(received: 10, sent: 400), seconds: 1)
        #expect(rate == nil)
    }

    @Test(arguments: ["en0", "en1", "pdp_ip0"])
    func countsPhysicalInterfaces(name: String) {
        #expect(NetworkReader.counts(interface: name))
    }

    @Test(arguments: ["lo0", "utun3", "awdl0", "llw0", "bridge0", "anpi0", "ap1"])
    func ignoresVirtualInterfaces(name: String) {
        #expect(!NetworkReader.counts(interface: name))
    }
}
