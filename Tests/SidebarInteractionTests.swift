import Foundation

let heatmap = try read("dancemirror/Shared/Components/AdvancedCalendarHeatmapView.swift")
let sidebar = try read("dancemirror/Shared/Components/SidebarView.swift")
let shareStats = try read("dancemirror/Features/Share/Views/TrainingShareStatsView.swift")
let sharePreview = try read("dancemirror/Shared/Components/ShareButton.swift")
let syncSettings = try read("dancemirror/Features/Settings/Views/SyncSettingsView.swift")
let modalDismissButton = try read("dancemirror/Shared/Components/ModalDismissButton.swift")

try expect(
    heatmap.contains("CurrentMonthView(records: records, trainingDates: trainingDates)"),
    "training heatmap should render only the current month"
)

try expect(
    !heatmap.contains("Picker(\"视图\"") && !heatmap.contains("YearView("),
    "training heatmap should not expose month/year switching or yearly listing"
)

try expect(
    heatmap.contains("Image(systemName: \"chevron.right\")") &&
    !heatmap.contains("SharePreviewSheet("),
    "heatmap should be a pure entry point and leave filtered sharing to the statistics page"
)

try expect(
    sidebar.contains(".frame(maxWidth: .infinity, alignment: .leading)") &&
    sidebar.contains(".contentShape(Rectangle())") &&
    sidebar.contains("Button(action: action)"),
    "settings sidebar rows should make the whole row a tappable navigation target"
)

try expect(
    sidebar.contains("@State private var showingShareStats = false") &&
    sidebar.contains("TrainingShareStatsView(records: records)") &&
    sidebar.contains(".onTapGesture { showingShareStats = true }"),
    "calendar heatmap should open the share statistics page when the user taps the heatmap area"
)

try expect(
    shareStats.contains("struct TrainingShareStatsView: View") &&
    shareStats.contains("enum TrainingShareRangeMode") &&
    shareStats.contains("Picker(\"统计范围\", selection: $rangeMode)") &&
    shareStats.contains("SharePreviewSheet(") &&
    shareStats.contains("initialMode: rangeMode == .monthly ? .monthly : .yearly"),
    "share statistics page should provide month/year filters and launch the image preview from the selected range"
)

try expect(
    shareStats.contains("stepSelectedRange(by delta: Int)") &&
    shareStats.contains("selectedMonthStart") &&
    shareStats.contains("selectedYear"),
    "share statistics page should let users move to previous or next month/year, including last month"
)

try expect(
    sharePreview.contains("@State private var selectedMonthStart") &&
    sharePreview.contains("@State private var selectedYear") &&
    sharePreview.contains("initialMode: ShareMode = .monthly") &&
    sharePreview.contains("stepSelectedPeriod(by delta: Int)") &&
    sharePreview.contains("selectedDateControls"),
    "share preview should preserve month/year filtering controls for direct preview adjustments"
)

try expect(
    modalDismissButton.contains("struct ModalDismissButton: View") &&
    modalDismissButton.contains("Image(systemName: \"chevron.down\")") &&
    modalDismissButton.contains("accessibilityLabel(\"关闭\")"),
    "modal sheets should share one explicit chevron-down close control"
)

try expect(
    shareStats.contains("ModalDismissButton { dismiss() }") &&
    !shareStats.contains("Button(\"关闭\")"),
    "training statistics sheet should use the shared modal dismiss control instead of a text close button"
)

try expect(
    sharePreview.contains("ModalDismissButton { dismiss() }") &&
    !sharePreview.contains("Image(systemName: \"chevron.down\")"),
    "share preview sheet should reuse the shared modal dismiss control instead of inlining its own close icon"
)

try expect(
    syncSettings.contains("@Environment(\\.dismiss) private var dismiss") &&
    syncSettings.contains("ModalDismissButton { dismiss() }"),
    "computer sync sheet should expose the same shared modal dismiss control"
)

print("SidebarInteractionTests passed")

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
