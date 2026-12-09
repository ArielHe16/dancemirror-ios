//
//  ShareButton.swift
//  DanceMirror
//
//  分享按钮 + 分享预览面板
//
//  面板内置月度 / 年度切换 Segmented Picker，
//  切换后自动重新生成对应分享卡片图片。
//

import SwiftUI
import Photos

// MARK: - 分享模式

enum ShareMode: String, CaseIterable {
    case monthly = "月度"
    case yearly  = "年度"
}

// MARK: - 分享按钮

struct ShareButton: View {
    let records:   [TrainingRecord]
    let startDate: Date   // 通常是当前月的月初
    let endDate:   Date   // 通常是今天

    @State private var showingPreview = false
    @State private var isGenerating   = false

    var body: some View {
        Button {
            guard !isGenerating else { return }
            isGenerating = true
            // 先在主线程生成图片，确保 ImageRenderer 可用，成功后再打开预览 sheet
            Task { @MainActor in
                // 预热：仅触发 sheet 展示（sheet 内部会再生成，但这里确认流程可进入）
                isGenerating = false
                showingPreview = true
            }
        } label: {
            if isGenerating {
                ProgressView()
                    .scaleEffect(0.85)
                    .tint(.themePrimary)
                    .frame(width: 28, height: 28)
            } else {
                Image(systemName: "square.and.arrow.up")
                    .font(.title3)
                    .foregroundColor(.themePrimary)
            }
        }
        .disabled(isGenerating)
        .sheet(isPresented: $showingPreview) {
            SharePreviewSheet(
                records:    records,
                monthStart: startDate,
                monthEnd:   endDate
            )
        }
    }
}

// MARK: - 分享预览面板

struct SharePreviewSheet: View {
    let records:    [TrainingRecord]
    let monthStart: Date
    let monthEnd:   Date

    @Environment(\.dismiss) private var dismiss

    @State private var shareMode:      ShareMode
    @State private var selectedMonthStart: Date
    @State private var selectedYear: Int
    @State private var generatedImage: UIImage?
    @State private var isGenerating    = false
    @State private var saveStatus:     SaveStatus = .idle
    @State private var showPermAlert   = false

    enum SaveStatus { case idle, saving, saved, failed }

    init(records: [TrainingRecord], monthStart: Date, monthEnd: Date, initialMode: ShareMode = .monthly) {
        self.records = records
        self.monthStart = monthStart
        self.monthEnd = monthEnd
        _shareMode = State(initialValue: initialMode)
        _selectedMonthStart = State(initialValue: Calendar.current.dateInterval(of: .month, for: monthStart)?.start ?? monthStart)
        _selectedYear = State(initialValue: Calendar.current.component(.year, from: monthStart))
    }

    private var selectedMonthEnd: Date {
        let end = Calendar.current.dateInterval(of: .month, for: selectedMonthStart)?.end.addingTimeInterval(-1) ?? monthEnd
        return min(end, Date())
    }

    // ── 年度日期范围 ──────────────────────────
    private var yearStart: Date {
        return Calendar.current.date(
            from: DateComponents(year: selectedYear, month: 1, day: 1)
        ) ?? selectedMonthStart
    }

    private var yearEnd: Date {
        let end = Calendar.current.date(
            from: DateComponents(year: selectedYear, month: 12, day: 31,
                                  hour: 23, minute: 59, second: 59)
        ) ?? selectedMonthEnd
        return min(end, Date())
    }

    private var selectedPeriodTitle: String {
        switch shareMode {
        case .monthly:
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy 年 M 月"
            return formatter.string(from: selectedMonthStart)
        case .yearly:
            return "\(selectedYear) 年"
        }
    }

    private var canStepForward: Bool {
        let calendar = Calendar.current
        switch shareMode {
        case .monthly:
            let currentMonth = calendar.dateInterval(of: .month, for: Date())?.start ?? Date()
            return selectedMonthStart < currentMonth
        case .yearly:
            return selectedYear < calendar.component(.year, from: Date())
        }
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {

                // ── 卡片预览 ──────────────────────────
                ScrollView {
                    VStack(spacing: 16) {
                        selectedDateControls

                        if isGenerating {
                            generatingPlaceholder
                        } else if let img = generatedImage {
                            Image(uiImage: img)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .shadow(color: .black.opacity(0.14), radius: 20, y: 8)
                                .padding(.horizontal, 24)
                                .padding(.vertical, 4)
                        } else {
                            // 生成失败时的占位
                            VStack(spacing: 12) {
                                Image(systemName: "exclamationmark.triangle")
                                    .font(.largeTitle)
                                    .foregroundColor(.secondary)
                                Text("卡片生成失败，请重试")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                Button("重新生成") { generateImage() }
                                    .buttonStyle(.bordered)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.top, 80)
                        }
                    }
                }
                .frame(maxHeight: .infinity)

                // ── 操作区 ────────────────────────────
                actionBar
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    ModalDismissButton { dismiss() }
                }
                // 中：月 / 年 胶囊切换（Flomo 风格）
                ToolbarItem(placement: .principal) {
                    ShareModePill(selection: $shareMode)
                }
            }
        }
        .onAppear { generateImage() }
        .onChange(of: shareMode) { _, _ in generateImage() }
        .onChange(of: selectedMonthStart) { _, _ in generateImage() }
        .onChange(of: selectedYear) { _, _ in generateImage() }
        .alert("需要相册权限", isPresented: $showPermAlert) {
            Button("去设置") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("请在「设置 → 隐私与安全性 → 照片」中允许 DanceMirror 添加照片")
        }
    }

    // MARK: - 子视图

    private var selectedDateControls: some View {
        HStack(spacing: 12) {
            Button {
                stepSelectedPeriod(by: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .frame(width: 36, height: 36)
                    .background(Color(.systemBackground), in: Circle())
            }
            .buttonStyle(.plain)

            Text(selectedPeriodTitle)
                .font(.headline)
                .frame(maxWidth: .infinity)

            Button {
                stepSelectedPeriod(by: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .frame(width: 36, height: 36)
                    .background(Color(.systemBackground), in: Circle())
                    .opacity(canStepForward ? 1 : 0.35)
            }
            .buttonStyle(.plain)
            .disabled(!canStepForward)
        }
        .padding(.horizontal, 24)
        .padding(.top, 18)
    }

    private var generatingPlaceholder: some View {
        VStack(spacing: 14) {
            ProgressView().scaleEffect(1.2)
            Text("生成中…")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
    }

    private var actionBar: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 0) {
                actionButton(
                    icon:    saveIcon,
                    label:   saveLabel,
                    color:   saveStatus == .saved ? .green : .blue,
                    enabled: saveStatus == .idle || saveStatus == .failed
                ) { saveToPhotos() }

                Divider().frame(height: 60)

                actionButton(
                    icon:    "square.and.arrow.up",
                    label:   "分享",
                    color:   .themePrimary,
                    enabled: generatedImage != nil
                ) {
                    if let img = generatedImage {
                        TrainingShareImageGenerator.shared.showShareSheet(image: img)
                    }
                }
            }
            .padding(.vertical, 16)
            .padding(.horizontal, 8)
        }
        .background(.regularMaterial)
    }

    private func actionButton(
        icon: String, label: String,
        color: Color, enabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundColor(enabled ? color : .secondary)
                    .frame(width: 56, height: 56)
                    .background((enabled ? color : Color.secondary).opacity(0.10))
                    .clipShape(Circle())
                Text(label)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(enabled ? .primary : .secondary)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    // MARK: - 图标 / 文案

    private var saveIcon: String {
        switch saveStatus {
        case .idle:   return "square.and.arrow.down"
        case .saving: return "arrow.triangle.2.circlepath"
        case .saved:  return "checkmark.circle.fill"
        case .failed: return "xmark.circle.fill"
        }
    }

    private var saveLabel: String {
        switch saveStatus {
        case .idle:   return "保存到相册"
        case .saving: return "保存中..."
        case .saved:  return "已保存"
        case .failed: return "保存失败"
        }
    }

    // MARK: - 生成图片

    private func generateImage() {
        isGenerating = true
        saveStatus   = .idle
        generatedImage = nil
        // 显式声明 @MainActor，确保 ImageRenderer 在主线程执行（非主线程调用会静默返回 nil）
        Task { @MainActor in
            let (start, end) = shareMode == .monthly
                ? (selectedMonthStart, selectedMonthEnd)
                : (yearStart,  yearEnd)
            generatedImage = TrainingShareImageGenerator.shared.generateImage(
                records:   records,
                startDate: start,
                endDate:   end,
                mode:      shareMode
            )
            isGenerating = false
        }
    }

    private func stepSelectedPeriod(by delta: Int) {
        let calendar = Calendar.current
        switch shareMode {
        case .monthly:
            if let next = calendar.date(byAdding: .month, value: delta, to: selectedMonthStart) {
                let currentMonth = calendar.dateInterval(of: .month, for: Date())?.start ?? Date()
                selectedMonthStart = min(next, currentMonth)
            }
        case .yearly:
            let currentYear = calendar.component(.year, from: Date())
            selectedYear = min(selectedYear + delta, currentYear)
        }
    }

    // MARK: - 保存相册

    private func saveToPhotos() {
        saveStatus = .saving
        Task {
            let ok = await TrainingShareImageGenerator.shared.saveToPhotoLibrary(
                generatedImage ?? UIImage()
            )
            if ok {
                saveStatus = .saved
            } else {
                let status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
                if status == .denied || status == .restricted { showPermAlert = true }
                saveStatus = .failed
            }
        }
    }
}

// MARK: - 月 / 年 胶囊切换（Flomo 风格）

private struct ShareModePill: View {
    @Binding var selection: ShareMode

    var body: some View {
        HStack(spacing: 2) {
            ForEach(ShareMode.allCases, id: \.self) { mode in
                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        selection = mode
                    }
                } label: {
                    Text(mode.rawValue)
                        .font(.subheadline)
                        .fontWeight(selection == mode ? .semibold : .regular)
                        .foregroundColor(selection == mode ? .primary : .secondary)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 7)
                        .background {
                            if selection == mode {
                                Capsule()
                                    .fill(Color(.systemBackground))
                                    .shadow(color: .black.opacity(0.08), radius: 4, y: 1)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(Color(.systemGray5), in: Capsule())
    }
}

// MARK: - Preview

#Preview {
    ShareButton(
        records:   [],
        startDate: Calendar.current.date(
            from: Calendar.current.dateComponents([.year, .month], from: Date())
        )!,
        endDate: Date()
    )
}
