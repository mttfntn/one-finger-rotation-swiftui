//
//  OFRotation.swift
//  OneFingerRotation
//
//  The single modifier of the framework: one-finger rotation with optional
//  limits, inertia, auto-rotation and snapping.
//  It replaces every 1.x modifier (simpleRotation, simpleRotationInertia,
//  valueRotation, valueRotationInertia, autoRotation, valueAutoRotation,
//  valueAutoRotationInertia, knobRotation, knobInertia) and OFKnob.
//

import SwiftUI

public struct OFRotation: ViewModifier {
    private let totalAngle: Binding<Double>?
    @State private var internalAngle: Double
    private let configuration: RotationEngine.Configuration
    private let animation: Animation?
    private let onAngleChanged: ((Double) -> Void)?

    /// - Parameters:
    ///   - totalAngle: Optional binding to the angle in degrees (cumulative, not wrapped to 0...360).
    ///     Writing to it from outside rotates the view (and stops any inertia).
    ///   - initialAngle: Starting angle when no `totalAngle` binding is provided.
    ///   - range: Optional limits in degrees, e.g. `-135...135`. `nil` (default) means no limits.
    ///     Can be switched on and off at runtime.
    ///   - angleSnap: Snap step in degrees. The view rests on multiples of it
    ///     (counted from `range.lowerBound` when limits are set).
    ///   - inertia: Whether the view keeps spinning after release.
    ///   - friction: Fraction of speed lost every 10 ms (0...1).
    ///   - velocityMultiplier: Scales the release speed.
    ///   - autoRotationSpeed: Automatic rotation speed in degrees per second (negative = counter-clockwise).
    ///   - autoRotationEnabled: Whether the automatic rotation runs.
    ///   - animation: Animation used when `totalAngle` is changed from outside.
    ///   - onAngleChanged: Called with the new angle whenever it changes.
    public init(totalAngle: Binding<Double>? = nil,
                initialAngle: Angle = .zero,
                range: ClosedRange<Double>? = nil,
                angleSnap: Double? = nil,
                inertia: Bool = true,
                friction: Double = 0.1,
                velocityMultiplier: Double = 0.1,
                autoRotationSpeed: Double = 20,
                autoRotationEnabled: Bool = false,
                animation: Animation? = nil,
                onAngleChanged: ((Double) -> Void)? = nil) {
        self.totalAngle = totalAngle
        self._internalAngle = State(initialValue: totalAngle?.wrappedValue ?? initialAngle.degrees)
        self.configuration = RotationEngine.Configuration(
            inertia: inertia,
            friction: friction,
            velocityMultiplier: velocityMultiplier,
            angleSnap: angleSnap,
            bounds: range,
            autoRotationSpeed: autoRotationSpeed,
            autoRotationEnabled: autoRotationEnabled
        )
        self.animation = animation
        self.onAngleChanged = onAngleChanged
    }

    public func body(content: Content) -> some View {
        let angle = totalAngle ?? $internalAngle
        let range = configuration.bounds
        let step = configuration.angleSnap ?? range.map { max(($0.upperBound - $0.lowerBound) / 20, 1) } ?? 15
        return content.modifier(RotationSurface(
            configuration: configuration,
            externalAngle: angle.wrappedValue,
            animation: animation,
            onAngleChanged: { newAngle in
                angle.wrappedValue = newAngle
                onAngleChanged?(newAngle)
            },
            accessibilityValue: { degrees in
                if let range = range {
                    let value = RotationMath.knobValue(forAngle: degrees,
                                                       minAngle: range.lowerBound,
                                                       maxAngle: range.upperBound)
                    return "\(Int((value * 100).rounded())) percent"
                }
                let normalized = degrees.truncatingRemainder(dividingBy: 360)
                let positive = normalized < 0 ? normalized + 360 : normalized
                return "\(Int(positive.rounded())) degrees"
            },
            accessibilityStep: step
        ))
    }
}

public extension View {
    /// Adds a one-finger rotation gesture to the view.
    ///
    /// ```swift
    /// // Free wheel
    /// Image("wheel")
    ///     .frame(width: 300, height: 300)
    ///     .oFRotation(totalAngle: $angle, angleSnap: 30)
    ///
    /// // Knob limited to -135°...135°
    /// Image("knob")
    ///     .frame(width: 120, height: 120)
    ///     .oFRotation(totalAngle: $knobAngle, range: -135...135)
    /// ```
    func oFRotation(totalAngle: Binding<Double>? = nil,
                    initialAngle: Angle = .zero,
                    range: ClosedRange<Double>? = nil,
                    angleSnap: Double? = nil,
                    inertia: Bool = true,
                    friction: Double = 0.1,
                    velocityMultiplier: Double = 0.1,
                    autoRotationSpeed: Double = 20,
                    autoRotationEnabled: Bool = false,
                    animation: Animation? = nil,
                    onAngleChanged: ((Double) -> Void)? = nil) -> some View {
        modifier(OFRotation(totalAngle: totalAngle,
                            initialAngle: initialAngle,
                            range: range,
                            angleSnap: angleSnap,
                            inertia: inertia,
                            friction: friction,
                            velocityMultiplier: velocityMultiplier,
                            autoRotationSpeed: autoRotationSpeed,
                            autoRotationEnabled: autoRotationEnabled,
                            animation: animation,
                            onAngleChanged: onAngleChanged))
    }
}
