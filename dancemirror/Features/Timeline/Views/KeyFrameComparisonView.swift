//
//  KeyFrameComparisonView.swift
//  DanceMirror
//
//  关键帧差异对比视图（左右分屏静态关键帧对比，带差异标注）
//

import SwiftUI
import SwiftData

/// 关键帧差异对比视图
struct KeyFrameComparisonView: View {
    @Environment(\.modelContext) private var modelContext

    @Bindable var record: TrainingRecord
    let analysis: AIAnalysisResult

    @State private var selectedKeyFrameIndex = 0
    @State private var showDeleteConfirmation = false
    @State private var pendingDeleteTarget: PendingDeleteTarget?
    @State private var deleteErrorMessage: String?

    var body: some View {
        VStack(spacing: 12) {
            if analysis.keyFrameDifferences.isEmpty {
                emptyStateView
            } else {
                let safeIndex = min(selectedKeyFrameIndex, analysis.keyFrameDifferences.count - 1)
                let keyFrame  = analysis.keyFrameDifferences[safeIndex]

                // 关键帧缩略图导航条（顶部更直观）
                keyFrameThumbnailStrip

                // 左右分屏：老师（左）vs 我的练习（右）
                HStack(alignment: .top, spacing: 6) {
                    keyFramePanel(
                        title: "老师示范",
                        labelColor: .orange,
                        isTeacher: true,
                        imageURL: keyFrame.teacherFrameURL,
                        differences: keyFrame.differences
                    )

                    keyFramePanel(
                        title: "我的练习",
                        labelColor: .purple,
                        isTeacher: false,
                        imageURL: keyFrame.practiceFrameURL,
                        differences: keyFrame.differences
                    )
                }

                // 时间戳
                HStack {
                    Label("时间点：\(formatTime(keyFrame.timestamp))", systemImage: "clock")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("\(safeIndex + 1) / \(analysis.keyFrameDifferences.count) 帧")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Button {
                        deleteKeyFrame(at: safeIndex)
                    } label: {
                        Label("删除关键帧", systemImage: "trash")
                    }
                    .font(.caption)
                    .buttonStyle(.bordered)
                    .tint(.secondary)
                    .accessibilityLabel("删除关键帧")
                }

                // 差异点列表
                if !keyFrame.differences.isEmpty {
                    differencePointsList(keyFrame.differences)
                }

                // 每帧独立笔记
                KeyFrameReflectionEditor(
                    note: noteBinding(for: safeIndex),
                    frameIndex: safeIndex
                )
            }
        }
        .padding(.horizontal)
        .alert("删除关键帧", isPresented: $showDeleteConfirmation) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                performDeleteSelectedKeyFrame()
            }
        } message: {
            Text("删除后这帧的笔记也会移除")
        }
        .alert("删除失败", isPresented: Binding(
            get: { deleteErrorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    deleteErrorMessage = nil
                }
            }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(deleteErrorMessage ?? "")
        }
        .onChange(of: analysis.keyFrameDifferences.count) { _, count in
            selectedKeyFrameIndex = safeSelectedIndex(selectedKeyFrameIndex, count: count)
        }
    }

    // MARK: - 关键帧面板（单侧）

    private func keyFramePanel(
        title: String,
        labelColor: Color,
        isTeacher: Bool,
        imageURL: String?,
        differences: [DifferencePoint]
    ) -> some View {
        VStack(spacing: 5) {
            // 标签行
            HStack(spacing: 4) {
                Circle()
                    .fill(labelColor)
                    .frame(width: 6, height: 6)
                Text(title)
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                Spacer()
            }

            // 图片容器：用 Color.clear 作尺寸锚点，overlay 叠加图片
            // 这样 aspectRatio 只控制容器尺寸，不与图片 scaledToFill 冲突
            Color.clear
                .aspectRatio(9/16, contentMode: .fit)
                .overlay(
                    imageContent(
                        imageURL: imageURL,
                        labelColor: labelColor,
                        isTeacher: isTeacher,
                        differences: differences
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(labelColor.opacity(0.3), lineWidth: 1)
                )
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func imageContent(
        imageURL: String?,
        labelColor: Color,
        isTeacher: Bool,
        differences: [DifferencePoint]
    ) -> some View {
        if let path = imageURL,
           let image = UIImage(contentsOfFile: VideoService.shared.resolvedThumbnailURL(for: path).path) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .overlay(
                    GeometryReader { geo in
                        ForEach(differences) { diff in
                            differenceMarker(diff: diff, in: geo.size)
                        }
                    }
                )
        } else {
            labelColor.opacity(0.08)
                .overlay(
                    VStack(spacing: 8) {
                        Image(systemName: isTeacher ? "figure.dance" : "figure.walk")
                            .font(.system(size: 32))
                            .foregroundColor(labelColor.opacity(0.4))
                        Text("暂无截图")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                )
        }
    }

    /// 差异点标注圆圈（叠加在图片上）
    private func differenceMarker(diff: DifferencePoint, in size: CGSize) -> some View {
        ZStack {
            Circle()
                .fill(Color.red.opacity(0.8))
                .frame(width: 24, height: 24)
            Text(String(format: "%.0f°", diff.angle))
                .font(.system(size: 8, weight: .bold))
                .foregroundColor(.white)
        }
        .position(x: diff.x * size.width, y: diff.y * size.height)
    }

    // MARK: - 差异点列表

    private func differencePointsList(_ differences: [DifferencePoint]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("差异点", systemImage: "mappin.circle.fill")
                .font(.subheadline)
                .fontWeight(.medium)

            ForEach(differences) { diff in
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(Color.red.opacity(0.12))
                            .frame(width: 34, height: 34)
                        Text("\(Int(diff.angle))°")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(.red)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(diff.joint)
                            .font(.subheadline)
                            .fontWeight(.medium)
                        Text(diff.description)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                }
            }
        }
        .padding(12)
        .background(Color(.systemGray6).opacity(0.7))
        .cornerRadius(10)
    }

    // MARK: - 关键帧缩略图导航条

    private var keyFrameThumbnailStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(analysis.keyFrameDifferences.enumerated()), id: \.element.id) { index, kf in
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedKeyFrameIndex = index
                        }
                    } label: {
                        VStack(spacing: 3) {
                            ZStack {
                                // 实际截图或占位
                                if let path = kf.teacherFrameURL,
                                   let img  = UIImage(contentsOfFile: VideoService.shared.resolvedThumbnailURL(for: path).path) {
                                    Image(uiImage: img)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 48, height: 64)
                                        .clipped()
                                        .cornerRadius(6)
                                } else {
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(Color(.systemGray5))
                                        .frame(width: 48, height: 64)
                                        .overlay(
                                            Text(formatTime(kf.timestamp))
                                                .font(.system(size: 8))
                                                .foregroundColor(.secondary)
                                        )
                                }

                                // 选中高亮边框
                                if selectedKeyFrameIndex == index {
                                    RoundedRectangle(cornerRadius: 6)
                                        .stroke(Color.themePrimary, lineWidth: 2)
                                        .frame(width: 48, height: 64)
                                }
                            }

                            Text("第\(index + 1)帧")
                                .font(.system(size: 9))
                                .foregroundColor(selectedKeyFrameIndex == index
                                                 ? .themePrimary : .secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - 空状态

    private var emptyStateView: some View {
        VStack(spacing: 12) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.largeTitle)
                .foregroundColor(.secondary)
            Text("暂无关键帧差异数据")
                .font(.headline)
            Text("完成 AI 分析后将自动生成关键帧对比")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }

    // MARK: - 每帧笔记绑定

    private func noteBinding(for index: Int) -> Binding<String> {
        Binding(
            get: {
                guard analysis.keyFrameDifferences.indices.contains(index) else { return "" }
                return analysis.keyFrameDifferences[index].note ?? ""
            },
            set: { newValue in
                var frames = analysis.keyFrameDifferences
                guard frames.indices.contains(index) else { return }
                frames[index].note = newValue.isEmpty ? nil : newValue
                analysis.keyFrameDifferences = frames
            }
        )
    }

    // MARK: - 工具

    private func deleteSelectedKeyFrame() {
        deleteKeyFrame(at: safeSelectedIndex(selectedKeyFrameIndex, count: analysis.keyFrameDifferences.count))
    }

    private func deleteKeyFrame(at displayedIndex: Int) {
        let frames = analysis.keyFrameDifferences
        guard frames.indices.contains(displayedIndex) else { return }
        let frame = frames[displayedIndex]
        let target = PendingDeleteTarget(
            id: frame.id,
            displayedIndex: displayedIndex,
            timestamp: frame.timestamp,
            requiresConfirmation: KeyFrameListEditing.deleteRequiresConfirmation(frame)
        )
        pendingDeleteTarget = target
        if target.requiresConfirmation {
            showDeleteConfirmation = true
        } else {
            performDelete(target)
        }
    }

    private func performDeleteSelectedKeyFrame() {
        guard let pendingDeleteTarget else {
            showDeleteConfirmation = false
            return
        }
        performDelete(pendingDeleteTarget)
    }

    private func performDelete(_ target: PendingDeleteTarget) {
        guard let currentIndex = analysis.keyFrameDifferences.firstIndex(where: { $0.id == target.id }) else {
            pendingDeleteTarget = nil
            showDeleteConfirmation = false
            return
        }

        let previousFrames = analysis.keyFrameDifferences
        let previousSelectedIndex = selectedKeyFrameIndex
        let previousUpdatedAt = record.updatedAt

        let result = KeyFrameListEditing.deleting(at: currentIndex, from: analysis.keyFrameDifferences)
        analysis.keyFrameDifferences = result.frames
        selectedKeyFrameIndex = result.selectedIndex
        record.updatedAt = Date()

        do {
            try modelContext.save()
            pendingDeleteTarget = nil
            showDeleteConfirmation = false
        } catch {
            analysis.keyFrameDifferences = previousFrames
            selectedKeyFrameIndex = previousSelectedIndex
            record.updatedAt = previousUpdatedAt
            pendingDeleteTarget = nil
            showDeleteConfirmation = false
            deleteErrorMessage = "删除失败，请稍后再试"
        }
    }

    private func safeSelectedIndex(_ index: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        return min(max(index, 0), count - 1)
    }

    private func formatTime(_ seconds: Double) -> String {
        guard seconds.isFinite && seconds >= 0 else { return "0:00" }
        let s = Int(seconds)
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

private struct PendingDeleteTarget {
    let id: UUID
    let displayedIndex: Int
    let timestamp: Double
    let requiresConfirmation: Bool
}

// MARK: - 每帧心得输入

private struct KeyFrameReflectionEditor: View {
    @Binding var note: String
    let frameIndex: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("第 \(frameIndex + 1) 帧心得", systemImage: "square.and.pencil")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.textPrimary)

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.themeSoftSurface.opacity(0.48))

                if note.isEmpty {
                    Text("对比这帧，记录动作差异、发力感或下次要注意的点")
                        .font(.subheadline)
                        .foregroundColor(.secondary.opacity(0.72))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 12)
                }

                TextEditor(text: $note)
                    .font(.subheadline)
                    .lineSpacing(3)
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 7)
                    .toolbar {
                        ToolbarItemGroup(placement: .keyboard) {
                            Spacer()
                            Button("完成") {
                                UIApplication.shared.sendAction(
                                    #selector(UIResponder.resignFirstResponder),
                                    to: nil, from: nil, for: nil
                                )
                            }
                            .fontWeight(.semibold)
                        }
                    }
            }
            .frame(minHeight: 96)
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color.themeBorder.opacity(0.32), lineWidth: 1)
            )
        }
        .padding(12)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.themeSubtleBorder, lineWidth: 1)
        )
    }
}

// MARK: - 预览包装（供 AIAnalysisSummary 使用）

struct KeyFrameComparisonPreview: View {
    @Bindable var record: TrainingRecord
    let analysis: AIAnalysisResult

    var body: some View {
        KeyFrameComparisonView(record: record, analysis: analysis)
    }
}

// MARK: - Canvas 预览

#Preview {
    let record = TrainingRecord(danceStyle: "Jazz", classDuration: "1.5h", note: "Test")
    let analysis = AIAnalysisResult(
        status: .completed,
        similarityScore: 72,
        differenceScore: 25,
        suggestions: ["手臂抬高", "膝盖弯曲"],
        keyFrameDifferences: [
            KeyFrameDifference(
                id: UUID(), timestamp: 2.0,
                teacherFrameURL: nil, practiceFrameURL: nil,
                differences: [DifferencePoint(joint: "左手臂", angle: 15,
                                              description: "手臂角度偏差", x: 0.3, y: 0.4)],
                suggestions: ["手臂抬高至头部"]
            ),
            KeyFrameDifference(
                id: UUID(), timestamp: 4.5,
                teacherFrameURL: nil, practiceFrameURL: nil,
                differences: [DifferencePoint(joint: "右膝盖", angle: 22,
                                              description: "膝盖弯曲度不足", x: 0.6, y: 0.7)],
                suggestions: ["增加膝盖弯曲角度约 20°"]
            )
        ]
    )
    return ScrollView {
        KeyFrameComparisonView(record: record, analysis: analysis)
            .padding(.vertical)
    }
}
