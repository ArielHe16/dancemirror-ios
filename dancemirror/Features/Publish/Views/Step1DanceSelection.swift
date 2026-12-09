//
//  Step1DanceSelection.swift
//  DanceMirror
//
//  步骤1：选择舞种和课时
//

import SwiftUI

struct Step1DanceSelection: View {
    @Binding var selectedStyle: String
    @Binding var selectedDuration: String
    
    @AppStorage(AppConstants.lastSelectedDanceStyle) var lastDanceStyle: String = ""
    
    let danceStyles = AppConstants.defaultDanceStyles
    let durations = AppConstants.classDurations
    
    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            // 舞种选择
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(
                    title: "选择舞种",
                    subtitle: "选择你本次练习的舞蹈风格",
                    icon: "music.note.list"
                )
                
                LazyVGrid(columns: [
                    GridItem(.flexible(), spacing: 10),
                    GridItem(.flexible(), spacing: 10),
                    GridItem(.flexible(), spacing: 10)
                ], spacing: 10) {
                    ForEach(danceStyles, id: \.self) { style in
                        DanceStyleButton(
                            style: style,
                            color: colorForStyle(style),
                            isSelected: selectedStyle == style
                        ) {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                selectedStyle = style
                            }
                            lastDanceStyle = style
                        }
                    }
                }
            }
            
            // 课时选择
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(
                    title: "选择课时",
                    subtitle: "记录本次上课的时长",
                    icon: "timer"
                )
                
                HStack(spacing: 10) {
                    ForEach(durations, id: \.self) { duration in
                        DurationButton(
                            duration: duration,
                            isSelected: selectedDuration == duration
                        ) {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                selectedDuration = duration
                            }
                        }
                    }
                }
            }
        }
        .padding()
        .onAppear {
            if !lastDanceStyle.isEmpty && danceStyles.contains(lastDanceStyle) {
                selectedStyle = lastDanceStyle
            }
        }
    }
    
    // MARK: - 舞种颜色映射
    
    private func colorForStyle(_ style: String) -> Color {
        switch style {
        case "Jazz": return .danceStyleJazz
        case "HipHop": return .danceStyleHipHop
        case "Breaking": return .danceStyleBreaking
        case "Urban": return .danceStyleUrban
        case "Heels": return Color("#E8A0BF")
        case "Popping": return Color("#7EC8E3")
        case "Locking": return Color("#FFD93D")
        case "Waacking": return Color("#C147E9")
        case "House": return Color("#98D8AA")
        case "Afro": return Color("#F4A261")
        case "其他": return .gray
        default: return .themePrimary
        }
    }
}

// MARK: - 区块标题组件

private struct SectionHeader: View {
    let title: String
    let subtitle: String
    let icon: String
    
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.themePrimary)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - 舞种按钮

struct DanceStyleButton: View {
    let style: String
    let color: Color
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                DanceStyleIcon(style: style, color: color, isSelected: isSelected)
                    .frame(width: 28, height: 24)
                
                Text(style)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                    .foregroundColor(isSelected ? .white : .primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .padding(.horizontal, 4)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? color : color.opacity(0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.clear : color.opacity(0.2), lineWidth: 1)
            )
            .scaleEffect(isSelected ? 1.0 : 0.97)
            .animation(.easeInOut(duration: 0.15), value: isSelected)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 课时按钮

struct DurationButton: View {
    let duration: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text(duration)
                    .font(.system(size: 16, weight: isSelected ? .bold : .medium))
                
                Text(durationLabel(duration))
                    .font(.system(size: 10))
                    .opacity(0.7)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .foregroundStyle(isSelected ? .white : .primary)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? Color.themePrimary : Color.gray.opacity(0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.clear : Color.gray.opacity(0.15), lineWidth: 1)
            )
            .animation(.easeInOut(duration: 0.15), value: isSelected)
        }
        .buttonStyle(.plain)
    }
    
    private func durationLabel(_ duration: String) -> String {
        switch duration {
        case "1h": return "60分钟"
        case "1.5h": return "90分钟"
        case "2h": return "120分钟"
        case "2.5h": return "150分钟"
        default: return ""
        }
    }
}

#Preview {
    Step1DanceSelection(
        selectedStyle: .constant(""),
        selectedDuration: .constant("1h")
    )
}
