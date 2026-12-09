//
//  PublishSheetView.swift
//  DanceMirror
//
//  发布器主视图（骨架）
//

import SwiftUI
import SwiftData

struct PublishSheetView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.modelContext) var modelContext

    // 发布流程状态
    @State private var currentStep: Int = 1
    @State private var danceStyle: String = ""
    @State private var classDuration: String = "1h"
    @State private var recordDate: Date = Date()          // 支持补录历史日期
    @State private var practiceVideos: [VideoAttachment] = []
    @State private var teacherVideo: VideoAttachment?
    @State private var note: String = ""
    @State private var isSubmitting = false
    @State private var showAlert = false
    @State private var alertMessage = ""

    @AppStorage(AppConstants.lastSelectedDanceStyle) var lastDanceStyle: String = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 步骤指示器
                PublishStepIndicator(currentStep: currentStep)

                // 训练日期选择（常驻行，支持补录）
                TrainingDateRow(recordDate: $recordDate)

                Divider()
                    .overlay(Color.themeSubtleBorder)

                // 步骤内容
                ScrollView {
                    VStack(spacing: 20) {
                        switch currentStep {
                        case 1:
                            Step1DanceSelection(
                                selectedStyle: $danceStyle,
                                selectedDuration: $classDuration
                            )
                        case 2:
                            Step2VideoUpload(videoAttachments: $practiceVideos)
                        case 3:
                            Step3TeacherVideo(teacherVideo: $teacherVideo)
                        case 4:
                            Step4Note(note: $note)
                        default:
                            EmptyView()
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("记录训练")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if currentStep > 1 {
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                currentStep -= 1
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 14, weight: .semibold))
                                Text("上一步")
                            }
                        }
                        .disabled(isSubmitting)
                    } else {
                        Button("取消") {
                            dismiss()
                        }
                        .disabled(isSubmitting)
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    if isSubmitting {
                        ProgressView()
                    } else if currentStep < 4 {
                        Button("下一步") {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                currentStep += 1
                            }
                        }
                        .fontWeight(.semibold)
                        .disabled(currentStep == 1 && danceStyle.isEmpty)
                    } else {
                        Button("提交") {
                            submitRecord()
                        }
                        .fontWeight(.semibold)
                        .disabled(danceStyle.isEmpty)
                    }
                }
            }
            .tint(.themeAction)
            .alert("提示", isPresented: $showAlert) {
                Button("确定", role: .cancel) { }
            } message: {
                Text(alertMessage)
            }
        }
    }

    // MARK: - 提交记录

    private func submitRecord() {
        guard !danceStyle.isEmpty else {
            alertMessage = "请选择舞种"
            showAlert = true
            return
        }

        isSubmitting = true

        Task {
            do {
                let record = TrainingRecord(
                    danceStyle: danceStyle,
                    classDuration: classDuration,
                    note: note.isEmpty ? nil : note
                )
                // 支持补录：将用户选择的训练日期写入（保留今天的时分秒以维持唯一性）
                let calendar = Calendar.current
                let selectedComponents = calendar.dateComponents([.year, .month, .day], from: recordDate)
                let nowComponents = calendar.dateComponents([.hour, .minute, .second], from: Date())
                if let combined = calendar.date(from: DateComponents(
                    year:   selectedComponents.year,
                    month:  selectedComponents.month,
                    day:    selectedComponents.day,
                    hour:   nowComponents.hour,
                    minute: nowComponents.minute,
                    second: nowComponents.second
                )) {
                    record.createdAt = combined
                }

                for video in practiceVideos {
                    record.addVideo(video)
                }

                if let teacherVideo = teacherVideo {
                    record.addVideo(teacherVideo)

                    let analysisResult = AIAnalysisResult(status: .pending)
                    record.setAIAnalysisResult(analysisResult)
                }

                modelContext.insert(record)
                try modelContext.save()

                if teacherVideo != nil {
                    print("TODO: 触发 AI 分析")
                }

                await MainActor.run {
                    isSubmitting = false
                    dismiss()
                }
            } catch {
                await MainActor.run {
                    isSubmitting = false
                    alertMessage = "保存失败：\(error.localizedDescription)"
                    showAlert = true
                }
            }
        }
    }
}

#Preview {
    PublishSheetView()
        .modelContainer(for: TrainingRecord.self, inMemory: true)
}
