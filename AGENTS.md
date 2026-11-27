# AGENTS.md: OneFingerRotation

Swift package, one public SwiftUI modifier `.oFRotation(...)`. No dependencies. MIT.
People's version of this file: HANDOVER.md.

## Commands (repo root)

```
swift test                                    # 36 tests, ~0.02 s (needs Xcode 16+, Swift Testing)
xcodebuild build -scheme OneFingerRotation -destination "generic/platform=iOS"          # also: iOS Simulator, watchOS, macOS
sudo xcodebuild -license accept               # if xcodebuild/swift refuse to run (the user must type the password)
```

Without the Xcode license, Command Line Tools can build but not find `Testing`; add
`-Xswiftc -F -Xswiftc $CLT/Library/Developer/Frameworks -Xlinker -rpath -Xlinker $CLT/Library/Developer/Frameworks -Xlinker -rpath -Xlinker $CLT/Library/Developer/usr/lib`
with `DEVELOPER_DIR=$CLT` (`CLT=/Library/Developer/CommandLineTools`).

## Architecture

- `OFRotation.swift`: public `OFRotation: ViewModifier` + `View.oFRotation(...)`. Params →
  `RotationEngine.Configuration`; binding (or internal `@State`) ↔ engine.
- `RotationSurface.swift`: internal ViewModifier. `ZStack { content.rotationEffect }` so the
  gesture's coordinates are un-rotated; `DragGesture(minimumDistance: 0, coordinateSpace: .named)`;
  size via PreferenceKey; `.onChange(of: externalAngle)` → `engine.setAngle` only if it differs
  from `engine.displayAngle` by > 1e-6 (own writes echo back); VoiceOver adjustable action.
- `RotationEngine.swift`: `ObservableObject`. `rawAngle` (continuous) → `displayAngle`
  (`@Published`, snapped + clamped). `dragChanged/dragEnded/step(dt:)/setAngle/adjust/pause/resume`.
  Timer 60 Hz on `RunLoop.main` `.common`, only while `needsTicks`. Injectable clock `now`.
- `RotationMath.swift`: public pure functions (`angle`, `shortestDelta`, `snap`, `clamp`,
  `knobValue`, `angle(forKnobValue:)`, `decay`, `decayedDistance`, `releaseVelocity`).
- Angles are degrees, clockwise in screen space (matches `rotationEffect`).

## Rules and pitfalls

- Never assign a `@State` in an `init` (`self.x = ...`): Swift 6.4 rejects it; use
  `_x = State(initialValue:)`. This broke the 1.x code.
- Friction means "fraction lost per 10 ms"; integrate exactly (`decayedDistance`) or the coasting
  distance depends on frame rate (Euler differed by 2.7° between 60 and 120 Hz).
- SwiftUI's `predictedEndLocation` keeps the old speed after the finger rests: no throw if the
  last drag sample is older than `releaseIdleLimit` (0.1 s). Found in the simulator.
- Snap origin is `bounds.lowerBound` when limits are set, else 0. Snapping pauses during
  auto-rotation. Auto-rotation pushing against a limit stops the timer (`autoRotationBlocked`).
- Detents animate via `withAnimation(detentAnimation)` inside the engine, only for the angle
  change, so an implicit `.animation(_:value:)` never overrides the user's own animation.
- Tests must not sleep: wait on `engine.onChange` (see `timerDrivesSimulationOnTheRunLoop`).
- Keep README parameter table, `APITests` and both `OFRotation.init` / `View.oFRotation`
  signatures in sync. `ProjectTests` checks README ↔ `Package.swift` platforms and install line ↔
  latest version.

## Verification done for 2.0.0

- `swift test`: 36/36 pass (Xcode 27.2, Swift 6.4.2, macOS). Also built with Swift 6.3.3 (CLT),
  and in CI with Xcode 16.0 / Swift 6.0 (oldest on macos-15; macos-14 runners are retired).
- `xcodebuild build` for iOS, iOS Simulator, watchOS, macOS: no errors, no library warnings.
- iPhone 15 Pro simulator (iOS 17.2), injected touches on the demo: slow 90° drag → 89.7°;
  fling → coasted ~60° and stopped; limits on → clamped at 135.0°; limits off → 314.2°; limits
  back on → 135.0°; snap 27° with external value → nearest detent; auto-rotation in 30° steps.
- Baseline (commit d780d72): does not compile with Swift 6.4; with 6.3 it builds but its only
  test asserts the wrong placeholder text. A behaviour comparison old vs new isn't possible: the
  API was replaced.

## Release checklist

1. README: new top entry in "## Versions" (`* X.Y.Z: ...`) and install line `from: "X.Y.Z"`.
2. `swift test` green; push to `main`; CI green.
3. `git tag -a vX.Y.Z -m "<notes>" && git push origin vX.Y.Z`. The release job checks the tag
   against the README and publishes the release (re-runnable). No artifacts: the tag is the
   package.

## Git setup

- Only `main`. Remote `origin` = https://github.com/mttfntn/one-finger-rotation-swiftui (public).
- Commits: Matteo Fontana <matteofontana@mttfntn.com>.
- Tags: v1.2.0, v1.2.1 (1.x), v2.0.0.
