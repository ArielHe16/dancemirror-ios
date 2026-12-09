//
//  SyncSettingsView.swift
//  DanceMirror
//
//  电脑同步设置页面
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct SyncSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) var modelContext
    @Query var records: [TrainingRecord]
    @State private var showingImportPicker = false
    @State private var importProgress: Double = 0
    @State private var showingAlert = false
    @State private var alertMessage = ""
    @State private var isExporting = false
    @State private var exportResult: ComputerSyncExportResult?
    @State private var syncHistory: [ComputerSyncPackageSummary] = []
    @State private var showingExportResult = false
    @State private var generationMessage: String?
    @State private var pendingDeletePackage: ComputerSyncPackageSummary?
    
    var body: some View {
        Form {
            Section {
                Text("电脑同步")
                    .font(.headline)

                Button(action: exportData) {
                    HStack {
                        Image(systemName: "externaldrive.badge.plus")
                            .foregroundColor(.blue)
                        Text(isExporting ? "离线生成中..." : "开始离线生成电脑同步包")
                        Spacer()
                        Text("可稍后回来查看结果")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .buttonStyle(.borderless)
                .disabled(isExporting)

                if let generationMessage {
                    HStack(alignment: .top, spacing: 10) {
                        if isExporting {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                        }
                        Text(generationMessage)
                            .font(.footnote)
                            .foregroundColor(.textSecondary)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.themeSoftSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }

                if exportResult != nil && !isExporting {
                    Button {
                        showingExportResult = true
                    } label: {
                        Label("查看生成结果", systemImage: "doc.text.magnifyingglass")
                            .font(.subheadline)
                    }
                    .buttonStyle(.borderless)
                    .tint(.themePrimary)
                }

                Button(action: importData) {
                    HStack {
                        Image(systemName: "square.and.arrow.down")
                            .foregroundColor(.green)
                        Text("导入恢复备份")
                        Spacer()
                        Text("从 Restore 文件夹里的 zip 恢复数据")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .buttonStyle(.borderless)
            } footer: {
                Text("完整电脑同步包会保存在 App 文件共享目录。连接电脑后，可在 Finder 或 Windows 的 Apple Devices 中复制；分享面板只发送换机恢复用的 zip。")
            }

            Section {
                if syncHistory.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("暂无同步包", systemImage: "externaldrive")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.textPrimary)
                        Text("生成后会在这里显示历史记录。如果你在电脑上删除了同步包，它也会从这里消失。")
                            .font(.caption)
                            .foregroundColor(.textSecondary)
                    }
                    .padding(.vertical, 4)
                } else {
                    ForEach(syncHistory) { package in
                        ComputerSyncHistoryRow(
                            summary: package,
                            onDelete: {
                                pendingDeletePackage = package
                            }
                        )
                    }
                }
            } header: {
                Text("历史同步包")
            } footer: {
                Text("历史记录来自手机中实际存在的 DanceMirror Sync 文件夹。")
            }
        }
        .navigationTitle("电脑同步")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                ModalDismissButton { dismiss() }
            }
        }
        .task {
            await loadHistory()
        }
        .refreshable {
            await loadHistory()
        }
        .sheet(isPresented: $showingExportResult) {
            if let exportResult {
                ComputerSyncResultView(result: exportResult)
            }
        }
        .fileImporter(
            isPresented: $showingImportPicker,
            allowedContentTypes: [.zip],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    Task {
                        let count = await VideoImportExportService.shared.importRecords(from: url, context: modelContext)
                        await MainActor.run {
                            alertMessage = "成功导入 \(count) 条记录"
                            showingAlert = true
                        }
                    }
                }
            case .failure(let error):
                alertMessage = "导入失败: \(error.localizedDescription)"
                showingAlert = true
            }
        }
        .alert("提示", isPresented: $showingAlert) {
            Button("确定", role: .cancel) { }
        } message: {
            Text(alertMessage)
        }
        .alert("删除同步包", isPresented: deleteConfirmationBinding) {
            Button("删除", role: .destructive) {
                deletePendingPackage()
            }
            Button("取消", role: .cancel) {
                pendingDeletePackage = nil
            }
        } message: {
            Text("会从手机中删除这个 DanceMirror Sync 文件夹。删除后不会影响已导入 App 的训练记录。")
        }
    }
    
    private func exportData() {
        guard !isExporting else { return }
        isExporting = true
        generationMessage = "已开始离线生成。视频较多时可能需要一会儿，可以先离开这个页面，稍后回来在历史同步包里查看结果。"

        Task(priority: .utility) {
            do {
                let result = try await ComputerSyncPackageService.shared.createPackage(
                    records: records,
                    context: modelContext
                )

                await MainActor.run {
                    isExporting = false
                    exportResult = result
                    generationMessage = "电脑同步包已生成。可以连接电脑复制 DanceMirror Sync 文件夹。"
                }

                await loadHistory()
            } catch {
                await MainActor.run {
                    isExporting = false
                    generationMessage = nil
                    alertMessage = "生成电脑同步包失败：\(error.localizedDescription)"
                    showingAlert = true
                }
            }
        }
    }

    private func loadHistory() async {
        let packages = await ComputerSyncPackageService.shared.listExistingPackages()
        await MainActor.run {
            syncHistory = packages
        }
    }

    private func importData() {
        showingImportPicker = true
    }

    private var deleteConfirmationBinding: Binding<Bool> {
        Binding(
            get: { pendingDeletePackage != nil },
            set: { isPresented in
                if !isPresented {
                    pendingDeletePackage = nil
                }
            }
        )
    }

    private func deletePendingPackage() {
        guard let package = pendingDeletePackage else { return }
        pendingDeletePackage = nil

        Task {
            do {
                try await ComputerSyncPackageService.shared.deletePackage(package)
                await loadHistory()
            } catch {
                await MainActor.run {
                    alertMessage = "删除同步包失败：\(error.localizedDescription)"
                    showingAlert = true
                }
            }
        }
    }
}

private struct ComputerSyncResultView: View {
    let result: ComputerSyncExportResult
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 12) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 44, weight: .semibold))
                            .foregroundColor(.themePrimary)

                        Text("电脑同步包已生成")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(.textPrimary)

                        Text("已生成在手机中。请连接电脑复制 DanceMirror Sync 文件夹，才算完成电脑备份。")
                            .font(.subheadline)
                            .foregroundColor(.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                    .background(Color.themeSoftSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                    VStack(alignment: .leading, spacing: 12) {
                        Text("本次包含")
                            .font(.headline)
                            .foregroundColor(.textPrimary)

                        HStack(spacing: 12) {
                            ComputerSyncMetricView(value: "\(result.summary.recordCount)", label: "训练记录")
                            ComputerSyncMetricView(value: "\(result.summary.videoCount)", label: "视频文件")
                            ComputerSyncMetricView(value: formattedSize(result.summary.totalSizeBytes), label: "同步包大小")
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("电脑复制")
                            .font(.headline)
                            .foregroundColor(.textPrimary)
                        Text(result.summary.packageName)
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.themeAction)
                        Text("Mac：连接 iPhone 后，在 Finder 中复制这个文件夹。\nWindows：打开 Apple Devices，复制这个文件夹。")
                            .font(.footnote)
                            .foregroundColor(.textSecondary)
                    }
                    .padding(16)
                    .background(Color.backgroundSecondary)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                    if !result.warnings.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("导出提醒", systemImage: "exclamationmark.triangle.fill")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.themeAction)
                            ForEach(result.warnings, id: \.self) { warning in
                                Text(warning)
                                    .font(.caption)
                                    .foregroundColor(.textSecondary)
                            }
                        }
                        .padding(16)
                        .background(Color.themeGroupedSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }

                    ShareLink(item: result.shareArchiveURL) {
                        Label("分享到云盘或其他 App", systemImage: "square.and.arrow.up")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.themePrimary)

                    Button("完成") {
                        dismiss()
                    }
                    .font(.headline)
                    .foregroundColor(.themeAction)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }
                .padding(20)
            }
            .background(Color.themeBackground)
            .navigationTitle("生成结果")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    ModalDismissButton { dismiss() }
                }
            }
        }
    }

    private func formattedSize(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

private struct ComputerSyncMetricView: View {
    let value: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.headline)
                .fontWeight(.bold)
                .foregroundColor(.themePrimary)
            Text(label)
                .font(.caption)
                .foregroundColor(.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.themeSoftSurface)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct ComputerSyncHistoryRow: View {
    let summary: ComputerSyncPackageSummary
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "externaldrive.fill")
                    .foregroundColor(.themePrimary)
                    .frame(width: 24)

                VStack(alignment: .leading, spacing: 4) {
                    Text(summary.packageName)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.textPrimary)

                    Text("\(summary.recordCount) 条记录 · \(summary.videoCount) 个视频 · \(ByteCountFormatter.string(fromByteCount: summary.totalSizeBytes, countStyle: .file))")
                        .font(.caption)
                        .foregroundColor(.textSecondary)
                }
            }

            HStack(spacing: 10) {
                ShareLink(item: summary.restoreArchiveURL) {
                    Label("分享", systemImage: "square.and.arrow.up")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(.themePrimary)

                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Label("删除", systemImage: "trash")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Spacer()
            }
        }
        .padding(.vertical, 6)
    }
}

// MARK: - Preview

#Preview {
    NavigationView {
        SyncSettingsView()
    }
}
