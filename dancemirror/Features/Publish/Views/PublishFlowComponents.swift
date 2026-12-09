//
//  PublishFlowComponents.swift
//  DanceMirror
//
//  Shared visual components for the record-training flow.
//

import SwiftUI

struct PublishStepIndicator: View {
    let currentStep: Int

    private let steps = ["舞种", "练习视频", "老师视频", "复盘"]

    var body: some View {
        ZStack(alignment: .top) {
            PublishStepConnectorLine(currentStep: currentStep, stepCount: steps.count)
                .padding(.horizontal, 22)
                .frame(height: 26)

            HStack(spacing: 0) {
                ForEach(steps.indices, id: \.self) { index in
                    let step = index + 1
                    PublishStepNode(
                        title: steps[index],
                        step: step,
                        isCompleted: step < currentStep,
                        isCurrent: step == currentStep,
                        isActive: step <= currentStep
                    )
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 22)
        }
        .padding(.top, 14)
        .padding(.bottom, 12)
    }
}

private struct PublishStepConnectorLine: View {
    let currentStep: Int
    let stepCount: Int

    var body: some View {
        GeometryReader { proxy in
            let columnWidth = proxy.size.width / CGFloat(stepCount)
            let circleCenterY: CGFloat = 13
            let startX = columnWidth / 2
            let endX = proxy.size.width - columnWidth / 2
            let progressEndX = startX + (endX - startX) * CGFloat(max(currentStep - 1, 0)) / CGFloat(max(stepCount - 1, 1))

            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(Color.themeSubtleBorder)
                    .frame(width: endX - startX, height: 2)

                Rectangle()
                    .fill(Color.themePrimary)
                    .frame(width: max(progressEndX - startX, 0), height: 2)
            }
            .offset(x: startX, y: circleCenterY - 1)
        }
        .allowsHitTesting(false)
    }
}

private struct PublishStepNode: View {
    let title: String
    let step: Int
    let isCompleted: Bool
    let isCurrent: Bool
    let isActive: Bool

    var body: some View {
        VStack(spacing: 7) {
            ZStack {
                Circle()
                    .fill(isActive ? Color.themePrimary : Color.themeMutedSurface)
                    .frame(width: 26, height: 26)

                if isCompleted {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                } else {
                    Text("\(step)")
                        .font(.system(size: 12, weight: isCurrent ? .bold : .semibold))
                        .foregroundColor(isActive ? .white : Color.textSecondary)
                }
            }
            .zIndex(1)

            Text(title)
                .font(.system(size: 11, weight: isCurrent ? .semibold : .regular))
                .foregroundColor(isCurrent ? Color.themePrimary : Color.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
    }
}

struct TrainingDateRow: View {
    @Binding var recordDate: Date

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "calendar")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.themePrimary)

            Text("训练日期")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.textPrimary)

            Spacer()

            DatePicker(
                "",
                selection: $recordDate,
                in: ...Date(),
                displayedComponents: .date
            )
            .labelsHidden()
            .environment(\.locale, Locale(identifier: "zh_CN"))
            .datePickerStyle(.compact)
            .tint(Color.textPrimary)
            .padding(.horizontal, 20)
            .frame(height: 42)
            .background(Color.backgroundPrimary.opacity(0.92))
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(Color.themeSubtleBorder, lineWidth: 1)
            )
            .shadow(color: Color.themePrimary.opacity(0.06), radius: 8, y: 2)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(Color.backgroundPrimary)
    }
}


struct PublishSectionHeader: View {
    let title: String
    let subtitle: String
    let icon: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(Color.themePrimary)
                }

                Text(title)
                    .font(.title3.weight(.bold))
                    .foregroundColor(.textPrimary)
            }

            Text(subtitle)
                .font(.subheadline)
                .foregroundColor(.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct PublishUploadPickerLabel: View {
    let title: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "video.badge.plus")
                .font(.system(size: 21, weight: .semibold))
            Text(title)
                .font(.subheadline.weight(.semibold))
        }
        .foregroundColor(Color.themePrimary)
        .frame(maxWidth: .infinity)
        .frame(height: 82)
        .background(Color.themeSoftSurface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(
                    Color.themeBorder.opacity(0.75),
                    style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])
                )
        )
    }
}

struct PublishLoadingCard: View {
    let title: String

    var body: some View {
        HStack(spacing: 12) {
            ProgressView()
                .tint(.themePrimary)
            Text(title)
                .font(.subheadline)
                .foregroundColor(.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 82)
        .background(Color.themeSoftSurface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct PublishSkipHint: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "arrow.right.circle")
                .font(.system(size: 28, weight: .regular))
                .foregroundColor(Color.textSecondary.opacity(0.75))

            Text("也可以跳过此步骤，稍后在记录详情里补充")
                .font(.caption)
                .foregroundColor(Color.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }
}

struct PublishInfoCard<Content: View>: View {
    let title: String
    let icon: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.themePrimary)

            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.themeSoftSurface.opacity(0.72))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.themeSubtleBorder, lineWidth: 1)
        )
    }
}
