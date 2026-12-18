import Testing
@testable import Orb

struct SmokeTests {
    @Test func appModuleLoads() {
        #expect(Bool(true))
    }
}
