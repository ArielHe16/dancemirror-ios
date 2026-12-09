//
//  AIAnalysisSummary.swift
//  DanceMirror
//
//  AI 分析摘要卡片（带动画和模式切换）
//

import SwiftUI
import SwiftData
import Combine

/// AI 分析摘要视图
struct AIAnalysisSummary: View {
    let record: TrainingRecord
    @Environment(\.modelContext) private var modelContext
    @StateObject private var viewModel: AIAnalysisSummaryViewModel

    init(record: TrainingRecord) {
        self.record = record
        _viewModel = StateObject(wrappedValue: AIAnalysisSummaryViewModel(record: record))
    }

    var body: some View {
        VStack(spacing: 16) {
            // 标题行
            HStack {
                Text("✨ AI 对比分析")
                    .font(.headline)
                    .foregroundColor(.textPrimary)
                Spacer()
                if viewModel.analysis?.status == .processing {
                    ProgressView()
                        .scaleEffect(0.8)
                }
            }

            switch viewModel.analysisState {
            case .noVideos:
                missingVideosView
            case .pending:
                startAnalysisButton
            case .processing:
                analysisProgressView
            case .completed:
                analysisResultView
            case .failed:
                analysisFailedView
            }
        }
        .padding()
        .background(Color.themeBackground)
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.themePrimary.opacity(0.3), lineWidth: 1)
        )
        .onAppear {
            viewModel.refreshAnalysis(context: modelContext)
            // 有老师 + 练习视频但尚未分析时，自动触发 AI 分析
            if viewModel.analysisState == .pending {
                viewModel.startAnalysis(context: modelContext)
            }
        }
    }

    // MARK: - 子视图

    /// 缺少视频时的提示
    private var missingVideosView: some View {
        HStack(spacing: 8) {
            Image(systemName: "video.badge.plus")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.themePrimary.opacity(0.85))

            Text("补齐老师和练习视频后即可分析")
                .font(.subheadline)
                .foregroundColor(.textSecondary)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.themeSoftSurface.opacity(0.56))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    /// 开始分析按钮
    private var startAnalysisButton: some View {
        Button {
            viewModel.startAnalysis(context: modelContext)
        } label: {
            HStack {
                Image(systemName: "wand.and.stars")
                    .font(.title2)
                Text("开始 AI 分析")
                    .font(.headline)
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.themePrimary)
            .cornerRadius(12)
        }
    }

    /// 分析进度视图
    private var analysisProgressView: some View {
        let progress = viewModel.analysis?.progress ?? 0

        let stepText: String
        switch progress {
        case 0..<0.2: stepText = "准备中..."
        case 0.2..<0.4: stepText = "正在对齐音频..."
        case 0.4..<0.7: stepText = "正在提取关键帧..."
        case 0.7..<1.0: stepText = "正在分析动作差异..."
        default:         stepText = "即将完成..."
        }

        return VStack(spacing: 12) {
            HStack {
                Text(stepText)
                    .font(.subheadline)
                    .foregroundColor(.textSecondary)
                Spacer()
                Text("\(Int(progress * 100))%")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.themePrimary)
            }

            ProgressView(value: progress)
                .tint(.themePrimary)
        }
    }

    /// 分析结果视图
    @ViewBuilder
    private var analysisResultView: some View {
        if let analysis = viewModel.analysis {
            VStack(spacing: 16) {
                // 对比模式切换
                Picker("对比模式", selection: $viewModel.comparisonMode) {
                    Text("🎬 视频对比").tag(ComparisonMode.video)
                    Text("📸 关键帧对比").tag(ComparisonMode.keyframe)
                }
                .pickerStyle(.segmented)

                // 内容区域
                if viewModel.comparisonMode == .video {
                    VideoComparisonPreview(
                        record: record,
                        alignmentOffset: analysis.alignmentOffset,
                        confidence: analysis.alignmentConfidence,
                        onRestartAlignment: {
                            viewModel.restartAnalysis(context: modelContext)
                        }
                    )
                } else {
                    KeyFrameComparisonPreview(record: record, analysis: analysis)
                }

            }
        }
    }

    /// 分析失败视图
    private var analysisFailedView: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.largeTitle)
                .foregroundColor(.red)
            Text("分析失败")
                .font(.headline)
                .foregroundColor(.textPrimary)
            Text("请检查视频文件是否完整，然后重试")
                .font(.subheadline)
                .foregroundColor(.textSecondary)
                .multilineTextAlignment(.center)
            Button("重新分析") {
                viewModel.startAnalysis(context: modelContext)
            }
            .buttonStyle(.bordered)
            .tint(.themePrimary)
        }
        .padding()
    }
}

// MARK: - ViewModel

class AIAnalysisSummaryViewModel: ObservableObject {
    @Published var analysis: AIAnalysisResult?
    @Published var comparisonMode: ComparisonMode = .video

    private let record: TrainingRecord
    private var pollingTimer: Timer?

    enum AnalysisUIState {
        case noVideos     // 缺少视频
        case pending      // 未开始
        case processing   // 分析中
        case completed    // 完成
        case failed       // 失败
    }

    var analysisState: AnalysisUIState {
        let hasTeacher = record.videos.contains { $0.videoType == .teacher }
        let hasPractice = record.videos.contains { $0.videoType == .practice }
        guard hasTeacher && hasPractice else { return .noVideos }

        switch analysis?.status {
        case .processing: return .processing
        case .completed:  return .completed
        case .failed:     return .failed
        default:          return .pending
        }
    }

    init(record: TrainingRecord) {
        self.record = record
        self.analysis = record.aiAnalysisResult
    }

    deinit {
        pollingTimer?.invalidate()
    }

    @MainActor
    func refreshAnalysis(context: ModelContext) {
        let recordID = record.id
        let descriptor = FetchDescriptor<TrainingRecord>(
            predicate: #Predicate<TrainingRecord> { $0.id == recordID }
        )
        if let updated = try? context.fetch(descriptor).first {
            analysis = updated.aiAnalysisResult
        }
    }

    func startAnalysis(context: ModelContext) {
        let recordID = record.id

        // 启动轮询定时器（在 Task 开始前，确保 UI 立即响应）
        pollingTimer?.invalidate()
        pollingTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }

            Task { @MainActor in
                let descriptor = FetchDescriptor<TrainingRecord>(
                    predicate: #Predicate<TrainingRecord> { $0.id == recordID }
                )
                if let updated = try? context.fetch(descriptor).first {
                    self.analysis = updated.aiAnalysisResult
                }
                if self.analysis?.status == .completed || self.analysis?.status == .failed {
                    timer.invalidate()
                    self.pollingTimer = nil
                }
            }
        }

        Task {
            await AIAnalysisService.shared.analyze(record: record, context: context)

            await MainActor.run {
                let descriptor = FetchDescriptor<TrainingRecord>(
                    predicate: #Predicate<TrainingRecord> { $0.id == recordID }
                )
                if let updated = try? context.fetch(descriptor).first {
                    self.analysis = updated.aiAnalysisResult
                }
                // 分析结束后停止轮询
                self.pollingTimer?.invalidate()
                self.pollingTimer = nil
            }
        }
    }

    @MainActor
    func restartAnalysis(context: ModelContext) {
        analysis?.resetForReanalysis()
        try? context.save()
        startAnalysis(context: context)
    }
}

// MARK: - 对比模式枚举

enum ComparisonMode {
    case video
    case keyframe
}

// MARK: - Date 扩展（短日期）

private extension Date {
    var shortDateString: String {
        let f = DateFormatter()
        f.dateFormat = "MM/dd"
        return f.string(from: self)
    }
}

// MARK: - 预览

#Preview {
    let record = TrainingRecord(
        danceStyle: "Jazz",
        classDuration: "1.5h",
        note: "Test"
    )

    return AIAnalysisSummary(record: record)
        .padding()
}
