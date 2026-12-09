//
//  SidebarView.swift
//  DanceMirror
//
//  侧边栏导航
//

import SwiftUI
import SwiftData

struct SidebarView: View {
    let onDismiss: () -> Void
    let onOpenComputerSync: () -> Void
    @Query var records: [TrainingRecord]
    
    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // 用户信息
                    UserInfoSection()
                    
                    Divider()
                    
                    // 统计概览
                    StatisticsOverviewSection(records: records)
                    
                    Divider()
                    
                    // 日历热力图
                    CalendarHeatmapSection(records: records)
                    
                    Divider()
                    
                    // 设置菜单
                    SettingsMenuSection(
                        onDismiss: onDismiss,
                        onOpenComputerSync: onOpenComputerSync
                    )
                    
                    Spacer(minLength: 40)
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
            }
        }
        .frame(width: 300)
        .background(Color(.systemBackground))
    }
}

// MARK: - 用户信息

private struct UserInfoSection: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "person.circle.fill")
                    .font(.system(size: 50))
                    .foregroundColor(.themePrimary)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("舞者")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text("记录每一次进步")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(.vertical, 10)
    }
}

// MARK: - 统计概览

private struct StatisticsOverviewSection: View {
    let records: [TrainingRecord]
    
    private var totalRecords: Int {
        records.count
    }
    
    private var totalDuration: Int {
        records.reduce(0) { duration, record in
            let cleaned = record.classDuration.replacingOccurrences(of: "h", with: "")
            let hours = Int(Double(cleaned) ?? 1.0)
            return duration + hours
        }
    }
    
    private var consecutiveDays: Int {
        guard !records.isEmpty else { return 0 }
        
        let sortedDates = records.map { $0.createdAt }.sorted(by: >)
        var days = 1
        var currentDate = sortedDates[0]
        
        for i in 1..<sortedDates.count {
            let nextDate = sortedDates[i]
            let daysBetween = currentDate.daysBetween(to: nextDate)
            
            if daysBetween == -1 {
                days += 1
                currentDate = nextDate
            } else if daysBetween == 0 {
                continue
            } else {
                break
            }
        }
        
        return days
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("训练概览")
                .font(.headline)
            
            HStack(spacing: 20) {
                StatItem(
                    value: "\(totalRecords)",
                    label: "总次数"
                )
                
                StatItem(
                    value: "\(totalDuration)h",
                    label: "总时长"
                )
                
                StatItem(
                    value: "\(consecutiveDays)",
                    label: "连续天"
                )
            }
        }
    }
}

private struct StatItem: View {
    let value: String
    let label: String
    
    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(.themePrimary)
            
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 日历热力图

private struct CalendarHeatmapSection: View {
    let records: [TrainingRecord]
    @State private var showingShareStats = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            AdvancedCalendarHeatmapView(records: records)
        }
        .contentShape(Rectangle())
        .onTapGesture { showingShareStats = true }
        .sheet(isPresented: $showingShareStats) {
            NavigationStack {
                TrainingShareStatsView(records: records)
            }
        }
    }
}

// MARK: - 设置菜单

private struct SettingsMenuSection: View {
    let onDismiss: () -> Void
    let onOpenComputerSync: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("设置")
                .font(.headline)
            
            VStack(spacing: 0) {
                SidebarMenuItem(
                    icon: "icloud.fill",
                    title: "数据同步"
                ) {
                    onOpenComputerSync()
                }
                
                Divider()
                
                SidebarMenuItem(
                    icon: "bubble.left.and.bubble.right.fill",
                    title: "反馈建议"
                ) {
                    openURL(AppConstants.feedbackSurveyURL)
                    onDismiss()
                }
            }
            .background(Color(.systemGray6))
            .cornerRadius(12)
        }
    }
}

private struct SidebarMenuItem: View {
    let icon: String
    let title: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack {
                Image(systemName: icon)
                    .frame(width: 24)
                    .foregroundColor(.themePrimary)
                
                Text(title)
                    .foregroundColor(.primary)
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    SidebarView(onDismiss: {}, onOpenComputerSync: {})
        .modelContainer(for: TrainingRecord.self, inMemory: true)
}
