import Foundation
import Testing
@testable import Vial

struct LegacyDefaultsTests {
    private func suite() -> UserDefaults {
        let name = "LegacyDefaultsTests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func copiesKeptSettingsOnceAndDropsTheRest() {
        let old = suite(), new = suite()
        old.set("live", forKey: "speed")
        old.set(false, forKey: "alertsThermal")
        old.set("number", forKey: "displayMode")
        LegacyDefaults.migrate(into: new, from: old)
        #expect(new.string(forKey: "speed") == "live")
        #expect(new.object(forKey: "alertsThermal") as? Bool == false)
        #expect(new.object(forKey: "displayMode") == nil)

        old.set("relaxed", forKey: "speed")
        LegacyDefaults.migrate(into: new, from: old)
        #expect(new.string(forKey: "speed") == "live")
    }

    @Test func doesNothingWithoutAnOldApp() {
        let new = suite()
        LegacyDefaults.migrate(into: new, from: nil)
        #expect(new.object(forKey: "speed") == nil)
    }
}
