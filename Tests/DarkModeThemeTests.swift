import Foundation

let theme = try read("dancemirror/Shared/Themes/Color+Theme.swift")
let detail = try read("dancemirror/Features/Timeline/Views/RecordDetailView.swift")
let aiSummary = try read("dancemirror/Features/Timeline/Views/AIAnalysisSummary.swift")

try expect(
    theme.contains("UIColor(dynamicProvider:"),
    "theme colors should resolve through dynamic UIColor providers"
)

try expect(
    theme.contains("static let backgroundPrimary = adaptiveColor(light: \"#FFFFFF\", dark: \"#111014\")"),
    "primary background should have a dark-mode value"
)

try expect(
    theme.contains("static let themeBackground = adaptiveColor(light: \"#FBFAFF\", dark: \"#17131F\")"),
    "AI and detail backgrounds should not stay pale in dark mode"
)

try expect(
    theme.contains("static let textPrimary = adaptiveColor(light: \"#211833\", dark: \"#F7F2FF\")"),
    "primary text should switch to a readable dark-mode value"
)

try expect(
    theme.contains("static let textSecondary = adaptiveColor(light: \"#8B8299\", dark: \"#B7AFC5\")"),
    "secondary text should stay readable in dark mode"
)

try expect(
    detail.contains(".background(Color.themeGroupedSurface.ignoresSafeArea())"),
    "record detail should paint a semantic dark-mode aware page background"
)

try expect(
    detail.contains(".background(Color.backgroundPrimary)"),
    "record detail cards should use the semantic primary surface"
)

try expect(
    aiSummary.contains(".foregroundColor(.textPrimary)"),
    "AI analysis title and state text should use semantic readable text colors"
)

print("DarkModeThemeTests passed")

private func read(_ path: String) throws -> String {
    let url = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(path)
    return try String(contentsOf: url, encoding: .utf8)
}

private func expect(_ condition: Bool, _ message: String) throws {
    if !condition {
        throw TestFailure(message)
    }
}

private struct TestFailure: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}
