# Contributing to OneFingerRotation

Thanks for helping! Bug reports, ideas and pull requests are all welcome.

## Reporting a bug or suggesting a feature

Open an [issue](https://github.com/mttfntn/one-finger-rotation-swiftui/issues/new/choose) and
pick a form:

- **Bug report:** say which OneFingerRotation version, which platform, system and Xcode version,
  paste your `.oFRotation(...)` call, and the steps to reproduce.
- **Feature request:** describe what you're trying to build, not only the solution you have in
  mind.

First, check whether someone has already opened an issue for the same thing, and read the
README's [known limits](https://github.com/mttfntn/one-finger-rotation-swiftui#known-limits).
Security problems go through [SECURITY.md](SECURITY.md), not public issues.

## Changing the code

[HANDOVER.md](HANDOVER.md) explains how the package is organised and the pitfalls already found.
Read it before a larger change.

1. **Fork** the repository and create a branch for your change.
2. You need Xcode 16 or newer (the tests use Swift Testing).
3. Run the tests from the repo root:

   ```
   swift test
   ```

   Expected result: `Test run with 36 tests in 4 suites passed` (or more tests).
4. **If you fix a bug,** add a test that fails without your fix. Most behaviour lives in
   `RotationEngine`, which can be tested without any view.
5. **If you change how dragging feels,** try it in the demo: open the package in Xcode and run
   `OneFingerRotationDemo` in the canvas (Live mode) or a simulator.
6. **Open a pull request.** The template has a short checklist. CI runs the tests and builds the
   library for iOS, macOS and watchOS, and with the oldest Xcode on GitHub's runners.

### Style

- No dependencies: the package uses only SwiftUI and Foundation.
- Gesture maths goes in `RotationMath` (pure functions), behaviour in `RotationEngine`, and the
  view layer stays thin.
- Comments must say what the code does; check them when you change the code.
- Keep commits small, with messages that explain what changed and how you checked it.

## License

OneFingerRotation is MIT-licensed. By contributing, you agree that your contribution is released
under the same license.
