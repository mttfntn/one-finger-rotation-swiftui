import CoreGraphics
import Foundation
import Testing
@testable import OneFingerRotation

private let center = CGPoint(x: 150, y: 150)

/// Point on a circle of radius 100 around `center`, at `degrees` (clockwise, screen space).
private func point(_ degrees: Double, radius: Double = 100) -> CGPoint {
    let r = degrees * .pi / 180
    return CGPoint(x: center.x + radius * cos(r), y: center.y + radius * sin(r))
}

/// Drags along the circle from `from` to `to` degrees in 1° samples.
private func drag(_ engine: RotationEngine, from: Double, to: Double) {
    let dir: Double = to >= from ? 1 : -1
    var a = from
    while (to - a) * dir > 0 {
        engine.dragChanged(location: point(a), center: center)
        a += dir
    }
    engine.dragChanged(location: point(to), center: center)
}

/// Runs the simulation until it stops (or a 10 s safety limit).
@discardableResult
private func runToRest(_ engine: RotationEngine, dt: Double = 1.0 / 60) -> Int {
    var ticks = 0
    while engine.step(dt: dt), ticks < 600 { ticks += 1 }
    return ticks
}

@Suite struct RotationEngineTests {

    @Test func dragRotatesByFingerAngle() {
        let engine = RotationEngine(angle: 0)
        drag(engine, from: 0, to: 75)
        #expect(abs(engine.displayAngle - 75) < 1e-9)
    }

    @Test func dragAccumulatesAcrossTheSeamAndFullTurns() {
        let engine = RotationEngine(angle: 0, configuration: .init(inertia: false))
        drag(engine, from: 0, to: 720 + 30)   // two full turns + 30°
        engine.dragEnded(location: point(30), predictedEnd: point(30), center: center)
        #expect(abs(engine.displayAngle - 750) < 1e-9)
    }

    @Test func dragStartingAnywhereDoesNotJump() {
        let engine = RotationEngine(angle: 40)
        engine.dragChanged(location: point(200), center: center)   // first touch only anchors
        #expect(engine.displayAngle == 40)
        drag(engine, from: 200, to: 190)
        #expect(abs(engine.displayAngle - 30) < 1e-9)
    }

    @Test func touchesAtTheCenterAreIgnored() {
        let engine = RotationEngine(angle: 0)
        engine.dragChanged(location: point(0), center: center)
        engine.dragChanged(location: CGPoint(x: 151, y: 150), center: center)  // inside dead zone
        engine.dragChanged(location: point(170), center: center)                // re-anchors, no 170° jump
        #expect(engine.displayAngle == 0)
    }

    @Test func notifiesOnChange() {
        let engine = RotationEngine(angle: 0)
        var received: [Double] = []
        engine.onChange = { received.append($0) }
        drag(engine, from: 0, to: 3)
        #expect(received.count == 3)
        #expect(abs((received.last ?? 0) - 3) < 1e-9)
    }

    @Test func inertiaCoastsInReleaseDirectionAndStops() {
        let engine = RotationEngine(angle: 0)
        drag(engine, from: 0, to: 20)
        engine.dragEnded(location: point(20), predictedEnd: point(80), center: center)
        #expect(engine.isSpinning)
        #expect(engine.velocity > 0)
        let ticks = runToRest(engine)
        #expect(ticks < 600)
        #expect(!engine.isSpinning)
        // Defaults coast roughly to the predicted end (≈ +60°).
        #expect(engine.displayAngle > 60 && engine.displayAngle < 90)
    }

    @Test func inertiaCounterClockwise() {
        let engine = RotationEngine(angle: 0)
        drag(engine, from: 0, to: -20)
        engine.dragEnded(location: point(-20), predictedEnd: point(-80), center: center)
        runToRest(engine)
        #expect(engine.displayAngle < -60)
    }

    @Test func inertiaDistanceIndependentOfFrameRate() {
        func coast(dt: Double) -> Double {
            let engine = RotationEngine(angle: 0)
            drag(engine, from: 0, to: 10)
            engine.dragEnded(location: point(10), predictedEnd: point(70), center: center)
            runToRest(engine, dt: dt)
            return engine.displayAngle
        }
        #expect(abs(coast(dt: 1.0 / 60) - coast(dt: 1.0 / 120)) < 0.5)
    }

    @Test func slowReleaseOrDisabledInertiaDoesNotSpin() {
        let slow = RotationEngine(angle: 0)
        drag(slow, from: 0, to: 10)
        slow.dragEnded(location: point(10), predictedEnd: point(11), center: center)
        #expect(!slow.isSpinning)

        let disabled = RotationEngine(angle: 0, configuration: .init(inertia: false))
        drag(disabled, from: 0, to: 10)
        disabled.dragEnded(location: point(10), predictedEnd: point(90), center: center)
        #expect(!disabled.isSpinning)
        #expect(!disabled.needsTicks)
    }

    @Test func holdingStillBeforeReleaseCancelsTheThrow() {
        // Found in the simulator: drag, pause, lift → SwiftUI still reports a fling.
        var clock: TimeInterval = 100
        let engine = RotationEngine(angle: 0)
        engine.now = { clock }
        drag(engine, from: 0, to: 90)
        clock += 0.4                                   // finger rests 400 ms
        engine.dragEnded(location: point(90), predictedEnd: point(130), center: center)
        #expect(!engine.isSpinning)
        #expect(abs(engine.displayAngle - 90) < 1e-9)

        // A quick release still throws.
        drag(engine, from: 90, to: 100)
        clock += 0.02
        engine.dragEnded(location: point(100), predictedEnd: point(140), center: center)
        #expect(engine.isSpinning)
    }

    @Test func newTouchStopsInertia() {
        let engine = RotationEngine(angle: 0)
        drag(engine, from: 0, to: 20)
        engine.dragEnded(location: point(20), predictedEnd: point(80), center: center)
        engine.step(dt: 1.0 / 60)
        engine.dragChanged(location: point(0), center: center)
        #expect(!engine.isSpinning)
        let frozen = engine.displayAngle
        engine.step(dt: 1.0 / 60)
        #expect(engine.displayAngle == frozen)
    }

    // MARK: Snapping (issue #2: angleSnap for every modifier)

    @Test func snapShowsDetentsWhileDraggingAndRestsOnThem() {
        let engine = RotationEngine(angle: 0, configuration: .init(angleSnap: 30))
        drag(engine, from: 0, to: 40)
        #expect(engine.displayAngle == 30)
        drag(engine, from: 40, to: 50)
        #expect(engine.displayAngle == 60)
        engine.dragEnded(location: point(50), predictedEnd: point(50), center: center)
        #expect(engine.rawAngle == 60)
    }

    @Test func snapAfterInertia() {
        let engine = RotationEngine(angle: 0, configuration: .init(angleSnap: 45))
        drag(engine, from: 0, to: 20)
        engine.dragEnded(location: point(20), predictedEnd: point(80), center: center)
        runToRest(engine)
        #expect(engine.displayAngle.truncatingRemainder(dividingBy: 45) == 0)
        #expect(engine.rawAngle == engine.displayAngle)
    }

    @Test func externalSetAppliesSnapAndStopsInertia() {
        let engine = RotationEngine(angle: 0, configuration: .init(angleSnap: 10))
        drag(engine, from: 0, to: 20)
        engine.dragEnded(location: point(20), predictedEnd: point(80), center: center)
        engine.setAngle(123)
        #expect(!engine.isSpinning)
        #expect(engine.displayAngle == 120)
        engine.setAngle(.nan)
        #expect(engine.displayAngle == 120)
    }

    // MARK: Bounds (knob)

    @Test func boundsClampDragAndRecoverImmediately() {
        let engine = RotationEngine(angle: 0, configuration: .init(bounds: -90...90))
        drag(engine, from: 0, to: 150)
        #expect(engine.displayAngle == 90)
        drag(engine, from: 150, to: 140)   // moving back responds at once, no dead travel
        #expect(abs(engine.displayAngle - 80) < 1e-9)
    }

    @Test func boundsStopInertia() {
        let engine = RotationEngine(angle: 80, configuration: .init(bounds: -90...90))
        drag(engine, from: 0, to: 5)
        engine.dragEnded(location: point(5), predictedEnd: point(85), center: center)
        runToRest(engine)
        #expect(engine.displayAngle == 90)
        #expect(!engine.isSpinning)
    }

    @Test func initialAngleOutsideBoundsIsClamped() {
        let engine = RotationEngine(angle: 400, configuration: .init(bounds: -90...90))
        #expect(engine.displayAngle == 90)
    }

    @Test func knobSnapIsAnchoredAtMinAngle() {
        // -135...135 in 90° steps: detents at -135, -45, 45, 135.
        let engine = RotationEngine(angle: -135, configuration: .init(angleSnap: 90, bounds: -135...135))
        drag(engine, from: 0, to: 60)
        #expect(engine.displayAngle == -45)
        drag(engine, from: 60, to: 400)
        #expect(engine.displayAngle == 135)
    }

    // MARK: Auto-rotation

    @Test func autoRotationAdvancesBySpeed() {
        let engine = RotationEngine(angle: 0, configuration: .init(autoRotationSpeed: 90, autoRotationEnabled: true))
        #expect(engine.needsTicks)
        for _ in 0..<60 { engine.step(dt: 1.0 / 60) }
        #expect(abs(engine.displayAngle - 90) < 1e-6)
    }

    @Test func autoRotationPausesWhileDraggingAndCanBeDisabled() {
        let engine = RotationEngine(angle: 0, configuration: .init(autoRotationSpeed: 90, autoRotationEnabled: true))
        engine.dragChanged(location: point(0), center: center)
        engine.step(dt: 1)
        #expect(engine.displayAngle == 0)
        engine.dragEnded(location: point(0), predictedEnd: point(0), center: center)
        engine.configuration.autoRotationEnabled = false
        #expect(!engine.needsTicks)
        engine.step(dt: 1)
        #expect(engine.displayAngle == 0)
    }

    @Test func disablingAutoRotationSettlesOnSnap() {
        let engine = RotationEngine(angle: 0, configuration: .init(angleSnap: 30, autoRotationSpeed: 50, autoRotationEnabled: true))
        engine.step(dt: 0.5)   // raw 25 → shown 30
        engine.configuration.autoRotationEnabled = false
        #expect(engine.rawAngle == 30)
    }

    @Test func autoRotationStopsTickingAtALimit() {
        let engine = RotationEngine(angle: 80, configuration: .init(bounds: -90...90,
                                                                   autoRotationSpeed: 60,
                                                                   autoRotationEnabled: true))
        #expect(engine.needsTicks)
        let stillRunning = engine.step(dt: 0.5)        // would reach 110 → clamped at 90
        #expect(engine.displayAngle == 90)
        #expect(!stillRunning)
        engine.configuration.autoRotationSpeed = -60   // reversing frees it again
        #expect(engine.needsTicks)
    }

    @Test func limitsCanBeTurnedOnAndOffAtRuntime() {
        let engine = RotationEngine(angle: 0)
        drag(engine, from: 0, to: 150)
        #expect(abs(engine.displayAngle - 150) < 1e-9)
        engine.configuration.bounds = -90...90         // enabling clamps the current angle
        #expect(engine.displayAngle == 90)
        engine.configuration.bounds = nil              // disabling frees the drag again
        drag(engine, from: 0, to: 120)
        #expect(abs(engine.displayAngle - 210) < 1e-9)
    }

    @Test func pauseStopsTicking() {
        let engine = RotationEngine(angle: 0, configuration: .init(autoRotationSpeed: 90, autoRotationEnabled: true))
        engine.pause()
        #expect(!engine.needsTicks)
        engine.resume()
        #expect(engine.needsTicks)
    }

    @Test func accessibilityAdjust() {
        let engine = RotationEngine(angle: 0, configuration: .init(bounds: 0...100))
        engine.adjust(by: 30)
        engine.adjust(by: 30)
        #expect(engine.displayAngle == 60)
        engine.adjust(by: 100)
        #expect(engine.displayAngle == 100)
    }

    /// Waits for the engine's own change event (no fixed sleep), so it can't
    /// depend on timer resolution or machine speed.
    @MainActor
    @Test(.timeLimit(.minutes(1)))
    func timerDrivesSimulationOnTheRunLoop() async {
        let engine = RotationEngine(angle: 0, configuration: .init(autoRotationSpeed: 360, autoRotationEnabled: true))
        let angle: Double = await withCheckedContinuation { continuation in
            engine.onChange = { value in
                engine.onChange = nil
                continuation.resume(returning: value)
            }
            engine.resume()
        }
        #expect(angle > 0)
        engine.pause()
    }
}
