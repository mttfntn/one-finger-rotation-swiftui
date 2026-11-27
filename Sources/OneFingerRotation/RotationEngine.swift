//
//  RotationEngine.swift
//  OneFingerRotation
//
//  The single source of truth for every modifier: drag tracking, inertia,
//  auto-rotation, snapping and bounds. The view layer only forwards gesture
//  events and renders `displayAngle`.
//

import SwiftUI

final class RotationEngine: ObservableObject {

    struct Configuration: Equatable {
        /// Keep spinning after the finger is released.
        var inertia: Bool = true
        /// Fraction of velocity lost every 10 ms (0...1).
        var friction: Double = 0.1
        /// Scales the release velocity.
        var velocityMultiplier: Double = 0.1
        /// Snap step in degrees (`nil` disables snapping).
        var angleSnap: Double? = nil
        /// Hard limits for the angle (used by knobs). Snapping is anchored at the lower bound.
        var bounds: ClosedRange<Double>? = nil
        /// Automatic rotation speed in degrees per second.
        var autoRotationSpeed: Double = 0
        /// Whether automatic rotation is running.
        var autoRotationEnabled: Bool = false

        var isAutoRotating: Bool { autoRotationEnabled && autoRotationSpeed != 0 }
        var snapOrigin: Double { bounds?.lowerBound ?? 0 }
    }

    /// Linear distance (pt) the predicted end must travel for inertia to start.
    static let releaseThreshold: Double = 12
    /// Below this angular speed (°/s) inertia stops.
    static let stopVelocity: Double = 10
    /// Touches closer than this to the center are ignored (angle is undefined there).
    static let deadZoneRadius: Double = 4
    /// A single drag sample larger than this is treated as a glitch (e.g. crossing the center).
    static let maxDragStep: Double = 90
    /// Longest step simulated in one tick, so a stalled run loop never causes a jump.
    static let maxTickInterval: Double = 1.0 / 15.0
    /// If the finger rested this long (s) before lifting, there is no throw.
    /// SwiftUI sends no drag updates while the finger is still, so its
    /// `predictedEndLocation` keeps the speed from before the pause.
    static let releaseIdleLimit: Double = 0.1

    /// Clock used for release timing; injectable for tests.
    var now: () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }
    private var lastMoveTime: TimeInterval?

    /// The angle the view should render (snapped and clamped).
    @Published private(set) var displayAngle: Double
    /// The continuous, un-snapped angle.
    private(set) var rawAngle: Double
    /// Current inertia speed in degrees per second.
    private(set) var velocity: Double = 0
    private(set) var isDragging = false

    var configuration: Configuration {
        didSet {
            guard configuration != oldValue else { return }
            if !configuration.inertia { velocity = 0 }
            rawAngle = clamped(rawAngle)
            publish()
            if !isDragging && velocity == 0 { settle() }
            updateTimer()
        }
    }

    /// Animation applied when the displayed angle jumps between snap detents.
    var detentAnimation: Animation? = .easeOut(duration: 0.12)
    /// Called whenever `displayAngle` changes for any reason.
    var onChange: ((Double) -> Void)?

    var isSpinning: Bool { velocity != 0 }

    private var lastDragAngle: Double?
    private var timer: Timer?
    private var lastTick: TimeInterval?
    private var isPaused = false

    init(angle: Double, configuration: Configuration = Configuration()) {
        self.configuration = configuration
        let start = angle.isFinite ? angle : 0
        let clampedStart = configuration.bounds.map { RotationMath.clamp(start, to: $0) } ?? start
        self.rawAngle = clampedStart
        self.displayAngle = RotationMath.snap(clampedStart,
                                              step: configuration.angleSnap,
                                              origin: configuration.snapOrigin)
    }

    deinit { timer?.invalidate() }

    // MARK: - Gesture input

    func dragChanged(location: CGPoint, center: CGPoint) {
        lastMoveTime = now()
        if !isDragging {
            isDragging = true
            velocity = 0
            updateTimer()
        }
        guard RotationMath.distance(of: location, from: center) >= Self.deadZoneRadius else {
            lastDragAngle = nil   // re-anchor once the finger leaves the center
            return
        }
        let angle = RotationMath.angle(of: location, around: center)
        defer { lastDragAngle = angle }
        guard let last = lastDragAngle else { return }
        let delta = RotationMath.shortestDelta(from: last, to: angle)
        guard abs(delta) < Self.maxDragStep else { return }
        rawAngle = clamped(rawAngle + delta)
        publish(animated: true)
    }

    func dragEnded(location: CGPoint, predictedEnd: CGPoint, center: CGPoint) {
        isDragging = false
        lastDragAngle = nil
        let throwDistance = RotationMath.distance(of: predictedEnd, from: location)
        let idle = now() - (lastMoveTime ?? now())
        lastMoveTime = nil
        if configuration.inertia, throwDistance > Self.releaseThreshold, idle <= Self.releaseIdleLimit {
            velocity = RotationMath.releaseVelocity(location: location,
                                                    predictedEnd: predictedEnd,
                                                    center: center,
                                                    multiplier: configuration.velocityMultiplier)
            if abs(velocity) < Self.stopVelocity { velocity = 0 }
        } else {
            velocity = 0
        }
        if velocity == 0 { settle() }
        updateTimer()
    }

    // MARK: - External control

    /// Sets the angle from outside (e.g. a bound value changed). Stops inertia.
    /// The caller's animation transaction (if any) is used.
    func setAngle(_ angle: Double) {
        guard angle.isFinite else { return }
        velocity = 0
        rawAngle = clamped(angle)
        if !configuration.isAutoRotating {
            rawAngle = clamped(snapped(rawAngle))
        }
        publish()
        updateTimer()
    }

    /// Rotates by `delta` degrees as a discrete step (accessibility, keyboard).
    func adjust(by delta: Double) {
        setAngle(rawAngle + delta)
    }

    func pause() {
        isPaused = true
        updateTimer()
    }

    func resume() {
        isPaused = false
        updateTimer()
    }

    // MARK: - Simulation

    /// Advances inertia and auto-rotation by `dt` seconds.
    /// - Returns: `true` while further ticks are needed.
    @discardableResult
    func step(dt: Double) -> Bool {
        guard !isDragging, dt > 0 else { return needsTicks }
        var settled = false

        if velocity != 0 {
            rawAngle += RotationMath.decayedDistance(velocity: velocity, friction: configuration.friction, dt: dt)
            velocity = RotationMath.decay(velocity: velocity, friction: configuration.friction, dt: dt)
            if abs(velocity) < Self.stopVelocity {
                velocity = 0
                settled = true
            }
        }
        if configuration.isAutoRotating {
            rawAngle += configuration.autoRotationSpeed * dt
        }
        if let bounds = configuration.bounds, !bounds.contains(rawAngle) {
            rawAngle = RotationMath.clamp(rawAngle, to: bounds)
            if velocity != 0 { velocity = 0; settled = true }
        }

        publish(animated: true)
        if settled { settle() }
        return needsTicks
    }

    var needsTicks: Bool {
        !isPaused && !isDragging && (velocity != 0 || (configuration.isAutoRotating && !autoRotationBlocked))
    }

    /// Auto-rotation pushing against a limit has nothing left to do.
    private var autoRotationBlocked: Bool {
        guard let bounds = configuration.bounds else { return false }
        let speed = configuration.autoRotationSpeed
        return (speed > 0 && rawAngle >= bounds.upperBound) || (speed < 0 && rawAngle <= bounds.lowerBound)
    }

    // MARK: - Private

    /// Commits the continuous angle onto the nearest detent when motion ends.
    private func settle() {
        guard configuration.angleSnap != nil, !configuration.isAutoRotating else { return }
        rawAngle = clamped(snapped(rawAngle))
        publish()
    }

    private func snapped(_ angle: Double) -> Double {
        RotationMath.snap(angle, step: configuration.angleSnap, origin: configuration.snapOrigin)
    }

    private func clamped(_ angle: Double) -> Double {
        guard let bounds = configuration.bounds else { return angle }
        return RotationMath.clamp(angle, to: bounds)
    }

    private func publish(animated: Bool = false) {
        let shown = clamped(snapped(rawAngle))
        guard shown != displayAngle else { return }
        if animated, configuration.angleSnap != nil, let animation = detentAnimation {
            withAnimation(animation) { displayAngle = shown }
        } else {
            displayAngle = shown
        }
        onChange?(shown)
    }

    private func updateTimer() {
        if needsTicks {
            guard timer == nil else { return }
            lastTick = ProcessInfo.processInfo.systemUptime
            let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
                self?.tick()
            }
            RunLoop.main.add(timer, forMode: .common)   // keep running while scrolling
            self.timer = timer
        } else {
            timer?.invalidate()
            timer = nil
            lastTick = nil
        }
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = min(now - (lastTick ?? now), Self.maxTickInterval)
        lastTick = now
        if !step(dt: dt) { updateTimer() }
    }
}
