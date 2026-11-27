//
//  RotationMath.swift
//  OneFingerRotation
//
//  Pure, UI-independent geometry and physics helpers shared by every modifier.
//  Everything here is deterministic so it can be unit tested without a view.
//

import CoreGraphics
import Foundation

public enum RotationMath {

    /// Angle in degrees of `point` around `center`, measured clockwise from the
    /// positive x axis in screen coordinates (y grows downward), in `(-180, 180]`.
    ///
    /// Clockwise matches SwiftUI's `rotationEffect`, so a finger moving clockwise
    /// produces a positive delta and rotates the view clockwise.
    public static func angle(of point: CGPoint, around center: CGPoint) -> Double {
        let dx = Double(point.x - center.x)
        let dy = Double(point.y - center.y)
        return atan2(dy, dx) * 180 / .pi
    }

    /// Distance of `point` from `center`.
    public static func distance(of point: CGPoint, from center: CGPoint) -> Double {
        hypot(Double(point.x - center.x), Double(point.y - center.y))
    }

    /// Signed shortest angular difference `to - from`, wrapped to `(-180, 180]`.
    /// Handles crossing the ±180° seam (e.g. 170° → -170° is +20°, not -340°).
    public static func shortestDelta(from: Double, to: Double) -> Double {
        var delta = (to - from).truncatingRemainder(dividingBy: 360)
        if delta > 180 { delta -= 360 }
        if delta <= -180 { delta += 360 }
        return delta
    }

    /// Rounds `angle` to the nearest multiple of `step`, offset by `origin`.
    /// A `nil`, zero, negative or non-finite step returns the angle unchanged.
    public static func snap(_ angle: Double, step: Double?, origin: Double = 0) -> Double {
        guard let step = step, step > 0, step.isFinite else { return angle }
        return origin + ((angle - origin) / step).rounded() * step
    }

    /// Clamps `value` into `range`.
    public static func clamp(_ value: Double, to range: ClosedRange<Double>) -> Double {
        min(max(value, range.lowerBound), range.upperBound)
    }

    /// Maps an angle inside `minAngle...maxAngle` to a normalized `0...1` value (clamped).
    public static func knobValue(forAngle angle: Double, minAngle: Double, maxAngle: Double) -> Double {
        let span = maxAngle - minAngle
        guard span != 0 else { return 0 }
        return clamp((angle - minAngle) / span, to: 0...1)
    }

    /// Maps a normalized `0...1` value (clamped) to an angle inside `minAngle...maxAngle`.
    public static func angle(forKnobValue value: Double, minAngle: Double, maxAngle: Double) -> Double {
        let v = value.isFinite ? clamp(value, to: 0...1) : 0
        return minAngle + (maxAngle - minAngle) * v
    }

    /// Frame-rate-independent velocity decay.
    ///
    /// `friction` keeps the historical meaning of the library: the fraction of
    /// velocity lost every 10 ms. Expressing it per elapsed time makes inertia
    /// feel identical at 60, 120 Hz or with dropped frames.
    public static func decay(velocity: Double, friction: Double, dt: Double) -> Double {
        let f = clamp(friction, to: 0...1)
        guard f < 1 else { return 0 }
        return velocity * pow(1 - f, dt * 100)
    }

    /// Exact distance travelled during `dt` while velocity decays as in `decay(...)`.
    ///
    /// Integrating the exponential (instead of `velocity * dt`) keeps the total
    /// coasting distance identical regardless of the display's refresh rate.
    public static func decayedDistance(velocity: Double, friction: Double, dt: Double) -> Double {
        let f = clamp(friction, to: 0...1)
        guard f < 1 else { return 0 }
        let lambda = -100 * log(1 - f)          // decay rate per second
        guard lambda > 0 else { return velocity * dt }
        return velocity * (1 - exp(-lambda * dt)) / lambda
    }

    /// Angular release velocity in degrees per second.
    ///
    /// Uses the angle swept between the current finger location and SwiftUI's
    /// predicted end location (so the direction is always correct, unlike a linear
    /// speed). With the default multiplier (0.1) and friction (0.1) the view coasts
    /// almost exactly to the predicted end point.
    public static func releaseVelocity(location: CGPoint,
                                       predictedEnd: CGPoint,
                                       center: CGPoint,
                                       multiplier: Double) -> Double {
        let from = angle(of: location, around: center)
        let to = angle(of: predictedEnd, around: center)
        return shortestDelta(from: from, to: to) * multiplier * 100
    }
}
