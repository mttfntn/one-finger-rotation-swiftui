# Security policy

## Supported versions

Only the latest release of OneFingerRotation receives fixes. It supports iOS 14, macOS 11 and
watchOS 7 or newer.

## What counts as a security problem

OneFingerRotation is a SwiftUI view modifier: it reads touch input and writes an angle. It does
no networking and reads no files. A security problem would be something like a crash or a hang
that another app or a web page could trigger through it.

## Reporting a problem

**Please don't open a public issue.** Report it privately instead: go to the repository's
**Security** tab and choose **Report a vulnerability**
([direct link](https://github.com/mttfntn/one-finger-rotation-swiftui/security/advisories/new)).

Please describe the problem and how to reproduce it. You'll get a reply as soon as possible, and
the fix will be released before the details are made public.
