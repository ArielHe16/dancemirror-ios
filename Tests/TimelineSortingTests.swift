import Foundation

let listSourceURL = URL(fileURLWithPath: "dancemirror/Features/Timeline/Views/TimelineListView.swift")
let listSource = try String(contentsOf: listSourceURL, encoding: .utf8)

try expect(
    listSource.contains("private var groupedRecords: [(date: Date, records: [TrainingRecord])]"),
    "Timeline list groups should keep Date keys so date ordering is chronological, not lexicographic"
)

try expect(
    listSource.contains("return date") && !listSource.contains("return date.formattedString()"),
    "Timeline list grouping should return the normalized Date key before formatting for display"
)

try expect(
    listSource.contains("group.date.formattedString()"),
    "Timeline list should format dates only when rendering the section title"
)

try expect(
    listSource.contains("grouped.sorted { $0.key > $1.key }"),
    "Timeline list should sort normalized Date keys descending so May 16 appears above May 3 and May 1"
)

let legacySourceURL = URL(fileURLWithPath: "dancemirror/Features/Timeline/Views/TimelineView.swift")
let legacySource = try String(contentsOf: legacySourceURL, encoding: .utf8)

try expect(
    legacySource.contains("private var groupedRecords: [(date: Date, records: [TrainingRecord])]"),
    "Legacy timeline view should use the same Date-key grouping if it is rendered directly"
)

try expect(
    legacySource.contains("group.date.formattedString()"),
    "Legacy timeline view should format dates only at the DateSection boundary"
)

print("TimelineSortingTests passed")

private func expect(_ condition: Bool, _ message: String) throws {
    if !condition {
        throw TestFailure(message)
    }
}

private struct TestFailure: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}
