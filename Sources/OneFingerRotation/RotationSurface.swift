//
//  RotationSurface.swift
//  OneFingerRotation
//
//  Shared view plumbing: renders the engine's angle, forwards the drag gesture
//  and keeps a bound value in sync in both directions.
//

import SwiftUI

struct RotationSurface: ViewModifier {
    let configuration: RotationEngine.Configuration
    /// The bound value expressed as an angle (degrees).
    let externalAngle: Double
    let animation: Animation?
    /// Engine → outside world.
    let onAngleChanged: (Double) -> Void
    let accessibilityValue: (Double) -> String
    let accessibilityStep: Double

    @StateObject private var engine: RotationEngine
    @State private var size: CGSize = .zero

    private static let space = "OneFingerRotation.surface"

    init(configuration: RotationEngine.Configuration,
         externalAngle: Double,
         animation: Animation?,
         onAngleChanged: @escaping (Double) -> Void,
         accessibilityValue: @escaping (Double) -> String,
         accessibilityStep: Double) {
        self.configuration = configuration
        self.externalAngle = externalAngle
        self.animation = animation
        self.onAngleChanged = onAngleChanged
        self.accessibilityValue = accessibilityValue
        self.accessibilityStep = accessibilityStep
        _engine = StateObject(wrappedValue: RotationEngine(angle: externalAngle, configuration: configuration))
    }

    func body(content: Content) -> some View {
        // Not @Published: refreshing the callback every render keeps it current at no cost.
        engine.onChange = onAngleChanged
        let center = CGPoint(x: size.width / 2, y: size.height / 2)

        // The ZStack isolates the rotation: the gesture lives on an un-rotated
        // container, so touch coordinates never rotate with the content.
        return ZStack {
            content.rotationEffect(.degrees(engine.displayAngle), anchor: .center)
        }
        .background(
            GeometryReader { proxy in
                Color.clear.preference(key: RotationSurfaceSizeKey.self, value: proxy.size)
            }
        )
        .onPreferenceChange(RotationSurfaceSizeKey.self) { size = $0 }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
                .onChanged { value in
                    engine.dragChanged(location: value.location, center: center)
                }
                .onEnded { value in
                    engine.dragEnded(location: value.location,
                                     predictedEnd: value.predictedEndLocation,
                                     center: center)
                }
        )
        .coordinateSpace(name: Self.space)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(accessibilityValue(engine.displayAngle)))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: engine.adjust(by: accessibilityStep)
            case .decrement: engine.adjust(by: -accessibilityStep)
            @unknown default: break
            }
        }
        .onAppear {
            engine.configuration = configuration
            engine.resume()
            // A starting value outside the limits was clamped: report the real angle.
            if abs(externalAngle - engine.displayAngle) > 1e-6 {
                onAngleChanged(engine.displayAngle)
            }
        }
        .onDisappear { engine.pause() }
        .onChange(of: configuration) { engine.configuration = $0 }
        .onChange(of: externalAngle) { newValue in
            // Our own writes come back here too; only react to real external changes.
            guard abs(newValue - engine.displayAngle) > 1e-6 else { return }
            if let animation = animation {
                withAnimation(animation) { engine.setAngle(newValue) }
            } else {
                engine.setAngle(newValue)
            }
        }
    }
}

struct RotationSurfaceSizeKey: PreferenceKey {
    static var defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        value = nextValue()
    }
}
