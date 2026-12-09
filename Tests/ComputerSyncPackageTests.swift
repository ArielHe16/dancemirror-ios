import Foundation

try testComputerSyncServiceDefinesPackageContract()
try testComputerSyncServiceWritesBrowsableLibraryAndRestorePackage()
try testComputerSyncServiceWritesChineseReadmeAndWarnings()
try testSettingsUsesChineseComputerSyncCopy()
try testComputerSyncUsesOfflineGenerationCopy()
try testComputerSyncDoesNotAutoOpenResultOrFiles()
try testComputerSyncAvoidsExpensiveHistoryRescan()
try testComputerSyncHistorySupportsShareAndDelete()
try testComputerSyncSeparatesExportAndImportButtons()
try testLocalZipArchiveStreamsLargeFiles()
try testProjectEnablesIOSFileSharing()
try testProjectDisablesDebugDylibForDeviceLaunch()
try testSidebarDataSyncEntryOpensComputerSync()
try testComputerSyncShowsResultPageAndHistory()
print("ComputerSyncPackageTests passed")

private func testComputerSyncServiceDefinesPackageContract() throws {
    let service = try read("dancemirror/Core/Services/ComputerSyncPackageService.swift")

    try expect(service.contains("actor ComputerSyncPackageService"), "ComputerSyncPackageService should be an actor")
    try expect(service.contains("static let shared = ComputerSyncPackageService()"), "service should expose a shared instance")
    try expect(service.contains("struct ComputerSyncExportResult"), "export should return a typed result")
    try expect(service.contains("let packageDirectoryURL: URL"), "result should expose Finder package folder URL")
    try expect(service.contains("let shareArchiveURL: URL"), "result should expose a shareable restore archive URL")
    try expect(service.contains("let warnings: [String]"), "result should expose export warnings")
}

private func testComputerSyncServiceWritesBrowsableLibraryAndRestorePackage() throws {
    let service = try read("dancemirror/Core/Services/ComputerSyncPackageService.swift")

    try expect(service.contains("DanceMirror Sync"), "package should use DanceMirror Sync naming")
    try expect(service.contains("Restore"), "package should create a Restore folder")
    try expect(service.contains("Library"), "package should create a Library folder")
    try expect(service.contains("DanceMirror-restore-"), "restore zip should use a clear restore name")
    try expect(service.contains("record.json"), "library records should include record.json")
    try expect(service.contains("VideoImportExportService.shared.exportRecords"), "service should reuse existing restore export")
    try expect(!service.contains("LocalZipArchive.createArchive(from: packageDirectoryURL"), "service must not zip the whole sync package into memory")
    try expect(service.contains("shareArchiveURL: restoreArchiveURL"), "share sheet should use the restore zip instead of a second full-package archive")
}

private func testComputerSyncServiceWritesChineseReadmeAndWarnings() throws {
    let service = try read("dancemirror/Core/Services/ComputerSyncPackageService.swift")

    try expect(service.contains("电脑同步包"), "README should use Chinese computer sync wording")
    try expect(service.contains("换手机恢复"), "README should explain restore usage in Chinese")
    try expect(service.contains("可浏览视频库"), "README should explain library usage in Chinese")
    try expect(service.contains("部分视频文件缺失"), "service should warn in Chinese when videos are missing")
}

private func testSettingsUsesChineseComputerSyncCopy() throws {
    let settings = try read("dancemirror/Features/Settings/Views/SyncSettingsView.swift")

    try expect(settings.contains("电脑同步"), "settings title should describe computer sync in Chinese")
    try expect(settings.contains("生成电脑同步包"), "export action should use Chinese computer sync copy")
    try expect(settings.contains("导入恢复备份"), "import action should use Chinese restore-backup copy")
    try expect(settings.contains("电脑同步包已生成"), "result page should confirm package generation in Chinese")
    try expect(settings.contains("Finder"), "success copy should mention Finder")
    try expect(settings.contains("Apple Devices"), "success copy should mention Apple Devices")
    try expect(settings.contains("ComputerSyncPackageService.shared.createPackage"), "settings should use the computer sync package service")
    try expect(settings.contains("result.shareArchiveURL"), "result page should expose the shareable restore archive")
}

private func testComputerSyncUsesOfflineGenerationCopy() throws {
    let settings = try read("dancemirror/Features/Settings/Views/SyncSettingsView.swift")

    try expect(settings.contains("开始离线生成电脑同步包"), "sync settings should start computer sync as an offline generation job")
    try expect(settings.contains("已开始离线生成"), "sync settings should immediately tell the user the offline job has started")
    try expect(settings.contains("稍后回来"), "sync settings should tell users they can come back later for the result")
    try expect(settings.contains("Task(priority: .utility)"), "computer sync generation should run as a utility-priority task")
}

private func testComputerSyncDoesNotAutoOpenResultOrFiles() throws {
    let settings = try read("dancemirror/Features/Settings/Views/SyncSettingsView.swift")

    try expect(settings.contains("查看生成结果"), "result details should be opened only by an explicit in-app button")
    try expect(!settings.contains("generationMessage = \"电脑同步包已生成。可以连接电脑复制 DanceMirror Sync 文件夹。\"\n                    showingExportResult = true"), "offline generation completion should not automatically present result or system file UI")
    try expect(!settings.contains("showingExportResult = true\n                }\n\n                await loadHistory()"), "offline generation completion should refresh history without auto-opening the result sheet")
}


private func testComputerSyncAvoidsExpensiveHistoryRescan() throws {
    let service = try read("dancemirror/Core/Services/ComputerSyncPackageService.swift")

    try expect(service.contains("let totalSizeBytes = manifest[\"totalSizeBytes\"]"), "history loading should read the stored package size from sync-summary.json")
    try expect(service.contains("totalSizeBytes: totalSizeBytes"), "readSummary should not recursively rescan package directories for size")
    try expect(service.contains("restoreArchiveSize + libraryResult.totalSizeBytes"), "package creation should accumulate copied file sizes instead of scanning the full package at the end")
}

private func testComputerSyncHistorySupportsShareAndDelete() throws {
    let service = try read("dancemirror/Core/Services/ComputerSyncPackageService.swift")
    let settings = try read("dancemirror/Features/Settings/Views/SyncSettingsView.swift")

    try expect(service.contains("func deletePackage(_ summary: ComputerSyncPackageSummary)"), "sync service should delete an existing phone-side package")
    try expect(service.contains("fileManager.removeItem(at: packageURL)"), "deletePackage should remove the package folder from the phone")
    try expect(service.contains("packageURL.lastPathComponent.hasPrefix(\"DanceMirror Sync \")"), "deletePackage should only delete DanceMirror sync package folders")
    try expect(settings.contains("pendingDeletePackage"), "settings UI should track the package pending deletion")
    try expect(settings.contains(".alert(\"删除同步包\""), "deleting a sync package should require confirmation")
    try expect(settings.contains("ComputerSyncPackageService.shared.deletePackage(package)"), "confirmed deletion should call the sync package service")
    try expect(settings.contains("ShareLink(item: summary.restoreArchiveURL)"), "history rows should let users share a generated package file through cloud apps")
    try expect(settings.contains("分享到云盘或其他 App"), "result page should make cloud upload sharing explicit")
}

private func testComputerSyncSeparatesExportAndImportButtons() throws {
    let settings = try read("dancemirror/Features/Settings/Views/SyncSettingsView.swift")
    let exportButton = "Button(action: exportData)"
    let importButton = "Button(action: importData)"

    try expect(settings.contains(exportButton), "sync settings should keep export as its own explicit button")
    try expect(settings.contains(importButton), "sync settings should keep import as its own explicit button")
    try expect(!settings.contains("VStack(alignment: .leading, spacing: 8) {\n                    Text(\"电脑同步\")"), "export and import buttons must not share one automatic Form row")
    try expect(settings.components(separatedBy: ".buttonStyle(.borderless)").count >= 3, "Form action buttons should opt out of automatic row button behavior")
}


private func testLocalZipArchiveStreamsLargeFiles() throws {
    let archive = try read("dancemirror/Core/Utilities/LocalZipArchive.swift")

    try expect(archive.contains("FileHandle(forWritingTo: archiveURL)"), "zip creation should stream output through a file handle")
    try expect(archive.contains("streamFile("), "zip creation should stream file bodies instead of appending them to one archive Data")
    try expect(archive.contains("checksumAndSize(of:"), "zip creation should compute CRC in chunks")
    try expect(!archive.contains("var archiveData = Data()"), "zip creation should not keep the full archive in memory")
    try expect(!archive.contains("let fileData = try Data(contentsOf: fileURL)"), "zip creation should not read each video fully into memory")
}

private func testProjectEnablesIOSFileSharing() throws {
    let project = try read("dancemirror.xcodeproj/project.pbxproj")
    let plist = try read("Config/dancemirror-Info.plist")

    try expect(project.contains("GENERATE_INFOPLIST_FILE = NO"), "project should use the explicit Info.plist for Finder-visible file sharing keys")
    try expect(project.contains("INFOPLIST_FILE = \"Config/dancemirror-Info.plist\""), "project should point at the explicit Info.plist")
    try expect(plist.contains("<key>UIFileSharingEnabled</key>"), "Info.plist should expose Documents in Finder")
    try expect(plist.contains("<key>LSSupportsOpeningDocumentsInPlace</key>"), "Info.plist should support opening documents in place")
    try expect(plist.contains("<key>CFBundleDisplayName</key>"), "Finder should show a recognizable app display name")
    try expect(plist.contains("<string>DanceMirror</string>"), "Finder should show DanceMirror instead of the lowercase target name")
}

private func testProjectDisablesDebugDylibForDeviceLaunch() throws {
    let project = try read("dancemirror.xcodeproj/project.pbxproj")

    try expect(
        project.contains("ENABLE_DEBUG_DYLIB = NO"),
        "Debug device builds should opt out of the Xcode debug dylib launcher layout"
    )
}

private func testSidebarDataSyncEntryOpensComputerSync() throws {
    let sidebar = try read("dancemirror/Shared/Components/SidebarView.swift")
    let content = try read("dancemirror/ContentView.swift")

    try expect(!sidebar.contains("TODO: 导航到同步设置"), "sidebar data sync entry must not be a no-op TODO")
    try expect(sidebar.contains("let onOpenComputerSync: () -> Void"), "sidebar should accept a computer sync navigation action")
    try expect(sidebar.contains("onOpenComputerSync()"), "sidebar data sync entry should call the computer sync action")
    try expect(content.contains("@State private var showComputerSync = false"), "ContentView should own computer sync presentation state")
    try expect(content.contains("showComputerSync = true"), "ContentView should open computer sync from the sidebar")
    try expect(content.contains(".sheet(isPresented: $showComputerSync)"), "ContentView should present computer sync from the sidebar")
    try expect(content.contains("SyncSettingsView()"), "computer sync sheet should show SyncSettingsView")
}

private func testComputerSyncShowsResultPageAndHistory() throws {
    let service = try read("dancemirror/Core/Services/ComputerSyncPackageService.swift")
    let settings = try read("dancemirror/Features/Settings/Views/SyncSettingsView.swift")

    try expect(service.contains("struct ComputerSyncPackageSummary"), "service should expose package summaries for results and history")
    try expect(service.contains("let recordCount: Int"), "summary should include record count")
    try expect(service.contains("let videoCount: Int"), "summary should include video count")
    try expect(service.contains("let totalSizeBytes: Int64"), "summary should include total package size")
    try expect(service.contains("func listExistingPackages() async -> [ComputerSyncPackageSummary]"), "service should scan existing package folders for history")
    try expect(service.contains("sync-summary.json"), "service should write summary metadata into each package")

    try expect(settings.contains("@State private var exportResult: ComputerSyncExportResult?"), "settings should store the latest export result")
    try expect(settings.contains("@State private var syncHistory: [ComputerSyncPackageSummary]"), "settings should store visible package history")
    try expect(settings.contains("ComputerSyncResultView"), "settings should show a first-party result page")
    try expect(settings.contains("历史同步包"), "settings should show package history in Chinese")
    try expect(settings.contains("分享到云盘或其他 App"), "result page should offer explicit cloud-app sharing")
    try expect(settings.contains("已生成在手机中"), "result page should clarify package is still on the phone")
    try expect(settings.contains("请连接电脑复制"), "result page should explain the real computer-backup step")
    try expect(!settings.contains("rootVC.present(activityVC, animated: true)"), "export should not automatically launch a system share or file sheet")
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
