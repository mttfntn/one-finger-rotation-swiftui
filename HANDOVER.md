# Handover: OneFingerRotation

## What it is

A Swift package with one SwiftUI view modifier, `.oFRotation(...)`, that lets people rotate any
view with one finger. It can also limit the angle (for knobs), keep spinning after a throw
(inertia), rotate on its own (auto-rotation) and snap to steps. It's published on GitHub and
listed on the [Swift Package Index](https://swiftpackageindex.com/mttfntn/one-finger-rotation-swiftui).
There are no dependencies.

Version 2.0.0 replaced the nine 1.x modifiers and `OFKnob` with this single modifier. The
README has a migration table.

## What you need

- A Mac with Xcode 16 or newer to run the tests (they use Swift Testing). The library itself
  declares Swift 5.6 (`swift-tools-version`) and iOS 14 / macOS 11 / watchOS 7. CI builds
  it with the oldest Xcode on GitHub's macos-15 runner (Xcode 16.0, Swift 6.0) and tests with the
  latest.
- If `swift test` says "You have not agreed to the Xcode license agreements", run
  `sudo xcodebuild -license accept` once.

## How the code is organized

| File | What it does |
|---|---|
| `Sources/OneFingerRotation/OFRotation.swift` | The public modifier and its `View.oFRotation(...)` extension. Turns the parameters into a configuration and connects the binding. |
| `Sources/OneFingerRotation/RotationSurface.swift` | The view layer: renders the angle, forwards the drag gesture, keeps the binding in sync in both directions, VoiceOver support. |
| `Sources/OneFingerRotation/RotationEngine.swift` | All the behaviour: drag tracking, inertia, auto-rotation, snapping, limits, and the timer that drives them. No views. |
| `Sources/OneFingerRotation/RotationMath.swift` | Pure functions: angles, wrapping across ±180°, snapping, 0…1 mapping, friction. Public, so apps can use the helpers. |
| `Sources/OneFingerRotation/OneFingerRotationPreviews.swift` | A demo screen for Xcode's canvas (DEBUG builds only). |
| `Tests/OneFingerRotationTests/RotationMathTests.swift` | Tests for the maths. |
| `Tests/OneFingerRotationTests/RotationEngineTests.swift` | Tests for the behaviour, driving the engine with simulated drags. |
| `Tests/OneFingerRotationTests/APITests.swift` | Compiles the README's examples, so the documented API can't drift. |
| `Tests/OneFingerRotationTests/ProjectTests.swift` | Checks that README and `Package.swift` agree on platforms and the latest version. |
| `.github/workflows/tests.yml` | CI and releases. |

## How the main feature works

1. `RotationSurface` puts the content in a `ZStack` and rotates only the content. The drag
   gesture sits on the un-rotated container, so touch positions never turn with the view.
2. Each drag update goes to `RotationEngine.dragChanged`. The engine computes the finger's angle
   around the center, takes the shortest difference from the previous sample (so crossing ±180°
   works), and adds it to its continuous angle (`rawAngle`). Touches within 4 pt of the center are
   ignored, and single jumps of 90° or more are treated as glitches.
3. What's shown (`displayAngle`) is `rawAngle` snapped to the step and clamped to the limits.
   Every change calls `onChange`, which writes the binding.
4. On release, `dragEnded` turns SwiftUI's predicted end point into an angular speed. If the
   finger rested more than 0.1 s before lifting, there's no throw: SwiftUI sends no updates while
   the finger is still, so its prediction keeps the old speed.
5. A 60 Hz timer (`step(dt:)`) moves the angle while there's inertia or auto-rotation, and stops
   itself when neither is needed. Friction is applied as an exact exponential, so the coasting
   distance is the same at 60 and 120 Hz.
6. When the binding changes from outside, `RotationSurface` sees a value different from the
   engine's and calls `setAngle`, inside the user's animation if one was given.

## How to make a change

1. Behaviour changes go in `RotationEngine` (or `RotationMath` for pure maths), with a test in
   `RotationEngineTests` driven by simulated drags (see the `drag` and `runToRest` helpers).
2. New parameters: add them to `RotationEngine.Configuration`, then to both `OFRotation.init` and
   the `View.oFRotation` extension, then to the README's parameter table and `APITests`.
3. Try it in `OneFingerRotationDemo` (Xcode canvas in Live mode, or a simulator).

## How to run the tests

```
swift test
```

Result for 2.0.0: `Test run with 36 tests in 4 suites passed` in about 0.02 s. To check the
platforms the way CI does:

```
xcodebuild build -scheme OneFingerRotation -destination "generic/platform=iOS"
xcodebuild build -scheme OneFingerRotation -destination "generic/platform=watchOS"
```

## How to make a release

1. Add the new version at the top of the README's "Versions" list and change the version in its
   install line (`from: "X.Y.Z"`). `ProjectTests` checks that they agree.
2. Commit, push to `main`, and wait for CI to pass.
3. Create an annotated tag whose message is the release notes, and push it:
   `git tag -a vX.Y.Z -m "notes"` then `git push origin vX.Y.Z`.
4. CI tests again, checks the tag against the README version, and publishes the GitHub release
   with the tag's message as notes. The Swift Package Index picks up the tag by itself.

## Things to know

- The package has no version number in `Package.swift`: SwiftPM uses the git tag. The README's
  "Versions" list is the single source the release job checks.
- The `stoppingAnimation` flag and `OFKnob` from 1.x are gone; external changes always stop
  inertia.
- The 1.x code on GitHub (up to commit d780d72) doesn't compile with Swift 6.4 / Xcode 27: it set
  a `@State` property in `init` before all stored properties were set. 2.0.0 fixes that.
- Xcode's per-user files (`.swiftpm/`, `xcuserdata/`) used to be committed. They're now ignored.
  Older commits still contain them, with the macOS user name and an old Desktop path; nothing
  secret.

## Known limits

- The view rotates around the center of its frame; give it a square frame.
- The whole frame reacts to touches, including the corners outside a round view.
- Not tested on a physical device or Apple Watch; tested in the iPhone simulator (iOS 17.2) and
  with unit tests on macOS.
