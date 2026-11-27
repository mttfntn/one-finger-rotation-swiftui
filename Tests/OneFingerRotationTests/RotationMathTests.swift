import CoreGraphics
import Testing
@testable import OneFingerRotation

@Suite struct RotationMathTests {
    let center = CGPoint(x: 100, y: 100)

    @Test func angleIsClockwiseInScreenSpace() {
        #expect(RotationMath.angle(of: CGPoint(x: 200, y: 100), around: center) == 0)
        #expect(RotationMath.angle(of: CGPoint(x: 100, y: 200), around: center) == 90)   // below = clockwise
        #expect(RotationMath.angle(of: CGPoint(x: 100, y: 0), around: center) == -90)
        #expect(RotationMath.angle(of: CGPoint(x: 0, y: 100), around: center) == 180)
    }

    @Test(arguments: [
        (10.0, 30.0, 20.0),
        (170.0, -170.0, 20.0),     // crossing the seam clockwise
        (-170.0, 170.0, -20.0),    // crossing the seam counter-clockwise
        (0.0, 180.0, 180.0),
        (0.0, -180.0, 180.0),
        (0.0, 720.0 + 45.0, 45.0),
    ])
    func shortestDelta(from: Double, to: Double, expected: Double) {
        #expect(abs(RotationMath.shortestDelta(from: from, to: to) - expected) < 1e-9)
    }

    @Test func snapping() {
        #expect(RotationMath.snap(44, step: 30) == 30)
        #expect(RotationMath.snap(46, step: 30) == 60)
        #expect(RotationMath.snap(-44, step: 30) == -30)
        #expect(RotationMath.snap(12.3, step: nil) == 12.3)
        #expect(RotationMath.snap(12.3, step: 0) == 12.3)
        #expect(RotationMath.snap(12.3, step: -5) == 12.3)
        #expect(RotationMath.snap(12.3, step: .infinity) == 12.3)
        // Anchored at an origin (knob min angle): -135 + n*90
        #expect(RotationMath.snap(-50, step: 90, origin: -135) == -45)
    }

    @Test func knobMappingRoundTripsAndClamps() {
        #expect(RotationMath.knobValue(forAngle: 0, minAngle: -90, maxAngle: 90) == 0.5)
        #expect(RotationMath.knobValue(forAngle: -200, minAngle: -90, maxAngle: 90) == 0)
        #expect(RotationMath.knobValue(forAngle: 500, minAngle: -90, maxAngle: 90) == 1)
        #expect(RotationMath.knobValue(forAngle: 10, minAngle: 5, maxAngle: 5) == 0)   // no division by zero
        #expect(RotationMath.angle(forKnobValue: 0.25, minAngle: -180, maxAngle: 180) == -90)
        #expect(RotationMath.angle(forKnobValue: 2, minAngle: -90, maxAngle: 90) == 90)
        #expect(RotationMath.angle(forKnobValue: .nan, minAngle: -90, maxAngle: 90) == -90)
        for v in stride(from: 0.0, through: 1.0, by: 0.05) {
            let a = RotationMath.angle(forKnobValue: v, minAngle: -135, maxAngle: 135)
            #expect(abs(RotationMath.knobValue(forAngle: a, minAngle: -135, maxAngle: 135) - v) < 1e-12)
        }
    }

    @Test func decayIsFrameRateIndependent() {
        let v0 = 1000.0
        // 60 Hz vs 120 Hz over the same second must end at the same speed.
        var v60 = v0, v120 = v0
        for _ in 0..<60 { v60 = RotationMath.decay(velocity: v60, friction: 0.1, dt: 1.0 / 60) }
        for _ in 0..<120 { v120 = RotationMath.decay(velocity: v120, friction: 0.1, dt: 1.0 / 120) }
        #expect(abs(v60 - v120) < 1e-9)
        // Matches the 1.x behaviour: each 10 ms loses `friction`.
        #expect(abs(RotationMath.decay(velocity: 100, friction: 0.1, dt: 0.01) - 90) < 1e-9)
        #expect(RotationMath.decay(velocity: 100, friction: 1, dt: 0.01) == 0)
        #expect(RotationMath.decay(velocity: 100, friction: 0, dt: 1) == 100)
    }

    @Test func decayedDistanceIsExactAcrossStepSizes() {
        func total(steps: Int) -> Double {
            var v = 500.0, d = 0.0
            let dt = 1.0 / Double(steps)
            for _ in 0..<steps {
                d += RotationMath.decayedDistance(velocity: v, friction: 0.1, dt: dt)
                v = RotationMath.decay(velocity: v, friction: 0.1, dt: dt)
            }
            return d
        }
        #expect(abs(total(steps: 60) - total(steps: 120)) < 1e-9)
        #expect(abs(total(steps: 1) - total(steps: 240)) < 1e-9)
        #expect(RotationMath.decayedDistance(velocity: 100, friction: 0, dt: 2) == 200)
        #expect(RotationMath.decayedDistance(velocity: 100, friction: 1, dt: 2) == 0)
    }

    @Test func releaseVelocityFollowsDirection() {
        let cw = RotationMath.releaseVelocity(location: CGPoint(x: 200, y: 100),
                                              predictedEnd: CGPoint(x: 100, y: 200),
                                              center: center, multiplier: 0.1)
        let ccw = RotationMath.releaseVelocity(location: CGPoint(x: 200, y: 100),
                                               predictedEnd: CGPoint(x: 100, y: 0),
                                               center: center, multiplier: 0.1)
        #expect(abs(cw - 900) < 1e-9)
        #expect(abs(ccw + 900) < 1e-9)
    }
}
