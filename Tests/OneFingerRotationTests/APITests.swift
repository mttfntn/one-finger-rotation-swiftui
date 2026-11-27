import SwiftUI
import Testing
@testable import OneFingerRotation

/// Compile-time guard: the README examples must keep building.
@Suite struct APITests {
    @Test func readmeExamplesCompile() {
        var angle = 0.0
        let a = Binding(get: { angle }, set: { angle = $0 })
        var limited = true; limited.toggle()

        _ = Color.red.frame(width: 300, height: 300).oFRotation()
        _ = Color.red.oFRotation(totalAngle: a, angleSnap: 30, inertia: true, friction: 0.1,
                                 velocityMultiplier: 0.1, autoRotationSpeed: 45, autoRotationEnabled: true,
                                 animation: .spring(), onAngleChanged: { _ in })
        _ = Color.red.oFRotation(angleSnap: 60, inertia: false)
        _ = Color.red.oFRotation(totalAngle: a, range: -135...135, angleSnap: 27, animation: .easeInOut)
        _ = Color.red.oFRotation(totalAngle: a, range: limited ? -135...135 : nil)
        _ = OFRotation(totalAngle: a, range: 0...360)
    }
}
