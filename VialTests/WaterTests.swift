import Foundation
import Testing
@testable import Vial

@MainActor
struct WaterTests {
    private func run(_ simulator: WaterSimulator, to target: Double, seconds: Double, from start: Date) -> [WaterSimulator.State] {
        stride(from: 0.0, through: seconds, by: 1.0 / 60).map { simulator.step(to: target, at: start.addingTimeInterval($0)) }
    }

    @Test func startsAtTheLevelWithNoMotion() {
        let water = WaterSimulator()
        #expect(water.step(to: 0.4, at: .now).level == 0.4)
    }

    @Test func slosheyButSettlesOnTheTarget() {
        let water = WaterSimulator()
        let start = Date()
        _ = water.step(to: 0.2, at: start)
        let states = run(water, to: 0.8, seconds: 4, from: start.addingTimeInterval(1.0 / 60))
        #expect(states.map(\.level).max()! > 0.8)
        #expect(abs(states.last!.level - 0.8) < 0.01)
    }

    @Test func wavesSwellWhileMovingAndCalmAtRest() {
        let water = WaterSimulator()
        let start = Date()
        _ = water.step(to: 0.2, at: start)
        let states = run(water, to: 0.8, seconds: 6, from: start.addingTimeInterval(1.0 / 60))
        #expect(states.map(\.amplitude).max()! > states.last!.amplitude + 3)
        #expect(states.last!.amplitude < 3.6)
    }
}
