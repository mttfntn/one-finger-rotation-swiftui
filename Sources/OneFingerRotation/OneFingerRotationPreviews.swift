//
//  OneFingerRotationPreviews.swift
//  OneFingerRotation
//
//  Interactive playground for the Xcode canvas (press "Live" to drag).
//

#if DEBUG
import SwiftUI

struct OneFingerRotationDemo: View {
    @State private var angle: Double = 0
    @State private var knobAngle: Double = 0
    @State private var snap = false
    @State private var auto = false
    @State private var limits = true

    private let knobRange = -135.0...135.0

    var body: some View {
        VStack(spacing: 24) {
            dial
                .frame(width: 180, height: 180)
                .oFRotation(totalAngle: $angle,
                            angleSnap: snap ? 30 : nil,
                            autoRotationSpeed: 45,
                            autoRotationEnabled: auto,
                            animation: .spring())
            Text("Angle: \(angle, specifier: "%.1f")°")

            dial
                .frame(width: 120, height: 120)
                .oFRotation(totalAngle: $knobAngle,
                            range: limits ? knobRange : nil,
                            angleSnap: snap ? 27 : nil,
                            animation: .easeInOut)
            Text("Knob: \(knobAngle, specifier: "%.1f")°  (\(knobValue, specifier: "%.2f"))")

            Toggle("Snap", isOn: $snap)
            Toggle("Auto-rotate", isOn: $auto)
            Toggle("Knob limits", isOn: $limits)
            HStack {
                Button("Angle → 0") { angle = 0 }
                Button("Knob → -90°") { knobAngle = -90 }
            }
        }
        .padding()
    }

    /// 0...1 value of the knob inside its range.
    private var knobValue: Double {
        RotationMath.knobValue(forAngle: knobAngle, minAngle: knobRange.lowerBound, maxAngle: knobRange.upperBound)
    }

    private var dial: some View {
        ZStack {
            Circle().fill(Color.gray.opacity(0.2))
            Circle().stroke(Color.primary, lineWidth: 2)
            VStack {
                Capsule().fill(Color.red).frame(width: 6, height: 24)
                Spacer()
            }
            .padding(10)
        }
    }
}

struct OneFingerRotationDemo_Previews: PreviewProvider {
    static var previews: some View { OneFingerRotationDemo() }
}
#endif
