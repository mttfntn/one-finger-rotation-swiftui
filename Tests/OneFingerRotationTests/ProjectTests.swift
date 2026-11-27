import Foundation
import Testing

/// Checks that facts repeated in several files agree, so a release can't ship
/// with a README that contradicts Package.swift.
@Suite struct ProjectTests {
    /// The repository root, found from this file's location.
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static func read(_ name: String) throws -> String {
        try String(contentsOf: root.appendingPathComponent(name), encoding: .utf8)
    }

    private static func firstMatch(_ pattern: String, in text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let m = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (1..<m.numberOfRanges).compactMap { Range(m.range(at: $0), in: text).map { String(text[$0]) } }
    }

    @Test func readmePlatformsMatchPackageSwift() throws {
        let package = try Self.read("Package.swift")
        let readme = try Self.read("README.md")
        let ios = Self.firstMatch(#"\.iOS\(\.v(\d+)\)"#, in: package)?.first
        let mac = Self.firstMatch(#"\.macOS\(\.v(\d+)\)"#, in: package)?.first
        let watch = Self.firstMatch(#"\.watchOS\(\.v(\d+)\)"#, in: package)?.first
        #expect(ios != nil && mac != nil && watch != nil)
        let line = "Requires iOS \(ios ?? "?"), macOS \(mac ?? "?") or watchOS \(watch ?? "?") or newer"
        #expect(readme.contains(line), "README should say: \(line)")
    }

    @Test func installLineMatchesLatestVersion() throws {
        let readme = try Self.read("README.md")
        let install = Self.firstMatch(#"\.package\(url: "[^"]+", from: "([0-9.]+)"\)"#, in: readme)?.first
        let latest = Self.firstMatch(#"## Versions\n\* ([0-9]+\.[0-9]+\.[0-9]+):"#, in: readme)?.first
        #expect(install != nil && install == latest, "install line \(install ?? "-") vs latest version \(latest ?? "-")")
    }
}
