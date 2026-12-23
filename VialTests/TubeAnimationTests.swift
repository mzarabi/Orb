import Testing
@testable import Vial

struct TubeAnimationTests {
    private let animation = TubeAnimation(from: TubeMotion(cpu: 0.25, memory: 0.5), to: TubeMotion(cpu: 0.75, memory: 0.5))

    @Test func startsWhereItWasAtRest() {
        #expect(animation.motion(at: 0) == TubeMotion(cpu: 0.25, memory: 0.5, wobble: 0))
    }

    @Test func glidesToTheNewLevelAndOnlyThenSettles() {
        #expect(animation.motion(at: TubeAnimation.glide).cpu > 0.74)
        #expect(animation.motion(at: TubeAnimation.glide).wobble != 0)
        #expect(!animation.isFinished(at: TubeAnimation.duration - 0.01))
        #expect(animation.motion(at: TubeAnimation.duration) == TubeMotion(cpu: 0.75, memory: 0.5, wobble: 0))
    }

    @Test func unchangedTubeStaysPut() {
        #expect(animation.motion(at: 0.3).memory == 0.5)
    }
}
