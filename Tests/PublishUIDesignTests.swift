import Foundation

try testHomepageKeepsRecoveredNavigationArchitecture()
try testThemeUsesMoonlightPurplePrimary()
try testThemeUsesDynamicDarkModeSurfaces()
try testPublishFlowUsesSharedUploadAndSkipComponents()
try testTeacherUploadDoesNotUseOrangeInteractionStyling()
try testStepIndicatorKeepsCircleAndLabelGrouped()
try testTrainingDateRowUsesCompactPickerInCapsule()
try testDanceStyleSelectionUsesSemanticIcons()
try testTimelineCardsRemoveMetricChipRow()
try testTimelineCardsUseCompactTextToVideoSpacing()
try testRecordDetailUsesCalmerVisualHierarchy()
try testAIEmptyStateUsesQuietPrompt()
try testNoteCardAlignsWithDetailCards()
try testKeyFrameComparisonUsesReflectionEditorInsteadOfSuggestions()
try testSidebarLinksToProjectFeedback()
print("PublishUIDesignTests passed")

private func testHomepageKeepsRecoveredNavigationArchitecture() throws {
    let contentView = try read("dancemirror/ContentView.swift")

    try expect(contentView.contains("SidebarView("), "ContentView should keep the recovered sidebar architecture")
    try expect(contentView.contains("TimelineViewSwitcher(mode: timelineMode)"), "ContentView should keep the timeline/grid switcher")
    try expect(contentView.contains("PublishFloatingButton"), "ContentView should keep the floating publish button")
    try expect(!contentView.contains("BottomTabBar("), "ContentView must not return to the old BottomTabBar homepage")
    try expect(!contentView.contains("TabView(selection:"), "ContentView must not return to the old tab-based homepage")
}

private func testThemeUsesMoonlightPurplePrimary() throws {
    let theme = try read("dancemirror/Shared/Themes/Color+Theme.swift")
    try expect(theme.contains("static let themePrimary = Color(\"#6F4BD8\")"), "themePrimary should use moonlight purple #6F4BD8")
    try expect(theme.contains("static let themeAction = adaptiveColor(light: \"#5B42B6\", dark: \"#C8B8FF\")"), "themeAction should exist for strong navigation actions")
    try expect(theme.contains("static let themeSoftSurface = adaptiveColor(light: \"#F7F3FC\", dark: \"#241E30\")"), "themeSoftSurface should exist for lavender upload/info surfaces")
    try expect(theme.contains("static let themeBorder = adaptiveColor(light: \"#B7A4EA\", dark: \"#8C74D6\")"), "themeBorder should exist for dashed lavender upload borders")
}

private func testThemeUsesDynamicDarkModeSurfaces() throws {
    let theme = try read("dancemirror/Shared/Themes/Color+Theme.swift")
    try expect(theme.contains("UIColor(dynamicProvider:"), "theme colors should resolve through dynamic UIColor providers")
    try expect(theme.contains("static let backgroundPrimary = adaptiveColor(light: \"#FFFFFF\", dark: \"#111014\")"), "primary background should have a dark-mode value")
    try expect(theme.contains("static let themeBackground = adaptiveColor(light: \"#FBFAFF\", dark: \"#17131F\")"), "AI/detail backgrounds should not stay pale in dark mode")
    try expect(theme.contains("static let textPrimary = adaptiveColor(light: \"#211833\", dark: \"#F7F2FF\")"), "primary text should switch to a light readable dark-mode value")
    try expect(theme.contains("static let textSecondary = adaptiveColor(light: \"#8B8299\", dark: \"#B7AFC5\")"), "secondary text should stay readable in dark mode")
}

private func testPublishFlowUsesSharedUploadAndSkipComponents() throws {
    let step2 = try read("dancemirror/Features/Publish/Views/Step2VideoUpload.swift")
    let step3 = try read("dancemirror/Features/Publish/Views/Step3TeacherVideo.swift")
    let components = try read("dancemirror/Features/Publish/Views/PublishFlowComponents.swift")

    try expect(components.contains("struct PublishUploadPickerLabel"), "shared upload picker label component should exist")
    try expect(components.contains("struct PublishSkipHint"), "shared skip hint component should exist")
    try expect(components.contains("也可以跳过此步骤，稍后在记录详情里补充"), "skip hint copy should live in the shared component")
    try expect(step2.contains("PublishUploadPickerLabel(title: videoAttachments.isEmpty ? \"选择视频\" : \"继续添加视频\")"), "Step 2 should use shared upload label")
    try expect(step3.contains("PublishUploadPickerLabel(title: \"选择老师示范视频\")"), "Step 3 should use shared upload label")
    try expect(step2.contains("PublishSkipHint()"), "Step 2 should use shared skip hint")
    try expect(step3.contains("PublishSkipHint()"), "Step 3 should use shared skip hint")
    try expect(!step2.contains("暂无练习视频"), "Step 2 should not show redundant empty-state title")
    try expect(!step3.contains("可以跳过此步骤，稍后在记录中添加"), "old teacher skip copy should be removed")
}

private func testTeacherUploadDoesNotUseOrangeInteractionStyling() throws {
    let step3 = try read("dancemirror/Features/Publish/Views/Step3TeacherVideo.swift")
    try expect(!step3.contains(".orange"), "Step 3 should not use orange for upload, teacher card, or AI info styling")
    try expect(!step3.contains("Color.orange"), "Step 3 should not use Color.orange in the refreshed publish flow")
}

private func testStepIndicatorKeepsCircleAndLabelGrouped() throws {
    let components = try read("dancemirror/Features/Publish/Views/PublishFlowComponents.swift")
    try expect(components.contains("struct PublishStepIndicator"), "shared step indicator should exist")
    try expect(components.contains("PublishStepNode("), "step indicator should render circle and label through a grouped node component")
    try expect(components.contains("struct PublishStepNode"), "grouped step node component should exist")
    try expect(components.contains("ZStack(alignment: .top)"), "connector line should be drawn behind grouped nodes")
    try expect(components.contains("PublishStepConnectorLine"), "step connector should be a separate background layer")
    try expect(components.contains(".frame(height: 26)"), "connector geometry should have a fixed height so the step area cannot expand")
}

private func testTrainingDateRowUsesCompactPickerInCapsule() throws {
    let components = try read("dancemirror/Features/Publish/Views/PublishFlowComponents.swift")
    guard let start = components.range(of: "struct TrainingDateRow: View"),
          let end = components.range(of: "struct PublishSectionHeader: View") else {
        throw TestFailure("training date row should be present")
    }
    let row = components[start.lowerBound..<end.lowerBound]
    try expect(row.contains("selection: $recordDate"), "date picker should update the training date")
    try expect(row.contains("in: ...Date()"), "training date should not allow future days")
    try expect(row.contains(".datePickerStyle(.compact)"), "training date should use the compact picker")
    try expect(row.contains(".clipShape(Capsule())"), "date picker should retain its capsule style")
}

private func testDanceStyleSelectionUsesSemanticIcons() throws {
    let step1 = try read("dancemirror/Features/Publish/Views/Step1DanceSelection.swift")
    let icons = try read("dancemirror/Shared/Components/DanceStyleIcon.swift")

    try expect(step1.contains("DanceStyleIcon(style: style"), "dance style grid should use semantic icon rendering")
    try expect(icons.contains("struct DanceStyleIcon"), "dance style icons should live in a shared component")
    try expect(icons.contains("private struct HeelsGlyph"), "Heels should have a purpose-built high heel icon")
    try expect(icons.contains("private struct WaackingGlyph"), "Waacking should have arm-pose/rotation iconography")
    try expect(icons.contains("private struct BreakingGlyph"), "Breaking should have floor/freeze iconography")
    try expect(icons.contains("private struct PoppingGlyph"), "Popping should have hit/isolation iconography")
    try expect(icons.contains("private struct HouseGlyph"), "House should have footwork iconography")
    try expect(!icons.contains("Image(systemName:"), "dance style icons should not rely on generic SF Symbols")
    try expect(!step1.contains("case \"Heels\": return \"shoe.2\""), "Heels should not use the generic shoe symbol")
}

private func testTimelineCardsRemoveMetricChipRow() throws {
    let card = try read("dancemirror/Features/Timeline/Views/RecordCardView.swift")
    try expect(!card.contains("RecordMetricChip"), "record card should remove the metric chip row for a cleaner homepage")
    try expect(!card.contains("个练习视频"), "record card should not show the homepage metric chip row")
    try expect(!card.contains("个老师视频"), "record card should not show the homepage metric chip row")
    try expect(card.contains("VideoTypeBadge"), "thumbnail video type badges should be centralized")
    try expect(!card.contains(".foregroundColor(.purple)"), "timeline cards should avoid saturated ad hoc purple labels")
    try expect(!card.contains(".foregroundColor(.orange)"), "timeline cards should avoid saturated orange labels")
    try expect(!card.contains("Color.orange.opacity(0.2)"), "timeline cards should avoid orange AI badge surfaces")
}

private func testTimelineCardsUseCompactTextToVideoSpacing() throws {
    let card = try read("dancemirror/Features/Timeline/Views/RecordCardView.swift")
    try expect(card.contains("VStack(alignment: .leading, spacing: 10)"), "record cards should keep text-to-video spacing compact")
    try expect(card.contains(".frame(height: 64)"), "record card thumbnails should use a compact fixed height")
}

private func testRecordDetailUsesCalmerVisualHierarchy() throws {
    let detail = try read("dancemirror/Features/Timeline/Views/RecordDetailView.swift")
    try expect(detail.contains("DetailVideoSection"), "record detail should use calmer video sections")
    try expect(detail.contains("DetailInfoCard"), "record detail should use a shared quiet card shell")
    try expect(!detail.contains("color: .orange"), "record detail should avoid saturated orange video sections")
    try expect(!detail.contains("color: .purple"), "record detail should avoid saturated purple video sections")
    try expect(!detail.contains("Color.orange.opacity(0.2)"), "record detail should avoid orange placeholder surfaces")
    try expect(!detail.contains("Color.purple.opacity(0.2)"), "record detail should avoid purple placeholder surfaces")
}

private func testAIEmptyStateUsesQuietPrompt() throws {
    let summary = try read("dancemirror/Features/Timeline/Views/AIAnalysisSummary.swift")
    try expect(summary.contains("补齐老师和练习视频后即可分析"), "AI empty state should use a short prompt")
    try expect(!summary.contains("Color.orange.opacity(0.08)"), "AI empty state should not use orange warning background")
    try expect(!summary.contains("上传老师示范视频和你的练习视频后，即可开始 AI 分析"), "AI empty state copy should be simplified")
}

private func testNoteCardAlignsWithDetailCards() throws {
    let detail = try read("dancemirror/Features/Timeline/Views/RecordDetailView.swift")
    try expect(detail.contains(".frame(maxWidth: .infinity, alignment: .leading)"), "detail cards should fill available width so note borders align")
}

private func testKeyFrameComparisonUsesReflectionEditorInsteadOfSuggestions() throws {
    let keyframe = try read("dancemirror/Features/Timeline/Views/KeyFrameComparisonView.swift")
    let summary = try read("dancemirror/Features/Timeline/Views/AIAnalysisSummary.swift")
    let model = try read("dancemirror/Core/Models/TrainingRecord.swift")

    try expect(model.contains("var keyFrameReflection: String?"), "training records should persist key frame reflection separately from the general note")
    try expect(keyframe.contains("KeyFrameReflectionEditor"), "key frame comparison should include a reflection editor below the image comparison")
    try expect(keyframe.contains("note: noteBinding(for: safeIndex)"), "reflection editor should receive the selected frame note")
    try expect(keyframe.contains("analysis.keyFrameDifferences = frames"), "reflection editor should persist updated frame notes")
    try expect(!keyframe.contains("suggestionsList("), "key frame comparison should not show frame-level suggestions")
    try expect(!keyframe.contains("Label(\"改进建议\""), "key frame comparison should remove the improvement suggestion block")
    try expect(!summary.contains("Text(\"训练建议\")"), "completed keyframe analysis should not append generic training suggestions below the comparison")
}

private func testSidebarLinksToProjectFeedback() throws {
    let sidebar = try read("dancemirror/Shared/Components/SidebarView.swift")
    let constants = try read("dancemirror/Core/Utilities/Constants.swift")

    try expect(!sidebar.contains("舞种管理"), "sidebar should remove the dance style management entry")
    try expect(sidebar.contains("反馈建议"), "sidebar should show feedback suggestions instead of about")
    try expect(sidebar.contains("@Environment(\\.openURL)"), "sidebar should use SwiftUI openURL for the feedback page")
    try expect(sidebar.contains("AppConstants.feedbackSurveyURL"), "sidebar should open the configured feedback page URL")
    try expect(constants.contains("feedbackSurveyURL"), "feedback page URL should live in app constants")
    try expect(
        constants.contains("https://github.com/ArielHe16/dancemirror-ios/issues"),
        "feedback URL should open the public GitHub Issues page"
    )
}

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

    init(_ description: String) {
        self.description = description
    }
}
