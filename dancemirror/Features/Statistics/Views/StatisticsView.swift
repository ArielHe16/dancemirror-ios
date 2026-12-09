//
//  StatisticsView.swift
//  DanceMirror
//
//  统计页面（骨架）
//

import SwiftUI
import SwiftData

enum TimePeriod: String, CaseIterable {
    case week = "本周"
    case month = "本月"
    case all = "全部"
}

struct StatisticsView: View {
    @Query var records: [TrainingRecord]
    @Environment(\.modelContext) var modelContext
    @State private var selectedPeriod: TimePeriod = .week
    @State private var statistics: [String: Any] = [:]
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // 时间维度切换
                    TimePeriodSelector(selectedPeriod: $selectedPeriod)
                    
                    // 核心指标卡片
                    if !records.isEmpty {
                        StatisticsCards(records: filteredRecords)
                        
                        // 舞种分布
                        DanceStyleDistribution(records: filteredRecords)
                        
                        // 连续打卡
                        ConsecutiveDaysCard(records: records)
                    } else {
                        EmptyStatisticsView()
                    }
                }
                .padding()
            }
            .navigationTitle("统计")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    ShareButton(
                        records: records,
                        startDate: startDateForPeriod(),
                        endDate: Date()
                    )
                }
            }
            .background(Color(.systemGroupedBackground))
            .onChange(of: selectedPeriod) { _, _ in
                updateStatistics()
            }
            .onAppear {
                updateStatistics()
            }
        }
    }
    
    // MARK: - 计算属性
    
    private var filteredRecords: [TrainingRecord] {
        let calendar = Calendar.current
        let now = Date()
        
        switch selectedPeriod {
        case .week:
            guard let weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start else {
                return records
            }
            return records.filter { $0.createdAt >= weekStart }
            
        case .month:
            guard let monthStart = calendar.dateInterval(of: .month, for: now)?.start else {
                return records
            }
            return records.filter { $0.createdAt >= monthStart }
            
        case .all:
            return records
        }
    }
    
    // MARK: - 更新统计
    
    private func updateStatistics() {
        statistics = RecordService.shared.getStatistics(
            context: modelContext,
            startDate: startDateForPeriod(),
            endDate: Date()
        )
    }
    
    private func startDateForPeriod() -> Date {
        let calendar = Calendar.current
        let now = Date()
        
        switch selectedPeriod {
        case .week:
            return calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        case .month:
            return calendar.dateInterval(of: .month, for: now)?.start ?? now
        case .all:
            return Date.distantPast
        }
    }
}

// MARK: - 时间维度选择器

struct TimePeriodSelector: View {
    @Binding var selectedPeriod: TimePeriod
    
    var body: some View {
        Picker("时间范围", selection: $selectedPeriod) {
            ForEach(TimePeriod.allCases, id: \.self) { period in
                Text(period.rawValue).tag(period)
            }
        }
        .pickerStyle(.segmented)
    }
}

// MARK: - 统计卡片

struct StatisticsCards: View {
    let records: [TrainingRecord]
    
    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
            StatCard(
                title: "上课次数",
                value: "\(records.count)",
                icon: "calendar",
                color: .themePrimary
            )
            
            StatCard(
                title: "总练习时长",
                value: "\(totalHours)h",
                icon: "timer",
                color: .green
            )
            
            StatCard(
                title: "视频数量",
                value: "\(totalVideos)",
                icon: "video",
                color: .purple
            )
            
            StatCard(
                title: "AI 对比",
                value: "\(aiAnalysisCount)",
                icon: "sparkles",
                color: .orange
            )
        }
        
        // 最常练的舞种
        if let mostPopularStyle = mostPopularStyle {
            HStack {
                Image(systemName: "star.fill")
                    .foregroundColor(.yellow)
                Text("最常练: \(mostPopularStyle)")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color(.systemBackground))
            .cornerRadius(12)
        }
    }
    
    private var totalHours: Int {
        records.reduce(0) { hours, record in
            let cleaned = record.classDuration.replacingOccurrences(of: "h", with: "")
            let hoursValue = Int(Double(cleaned) ?? 1.0)
            return hours + hoursValue
        }
    }
    
    private var totalVideos: Int {
        records.reduce(0) { $0 + $1.videos.count }
    }
    
    private var aiAnalysisCount: Int {
        records.filter { $0.hasAIAnalysis }.count
    }
    
    private var mostPopularStyle: String? {
        guard !records.isEmpty else { return nil }
        
        let styleCounts = Dictionary(grouping: records, by: { $0.danceStyle })
            .mapValues { $0.count }
        
        return styleCounts.max { $0.value < $1.value }?.key
    }
}

// MARK: - 单个统计卡片

struct StatCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 24))
                .foregroundColor(color)
            
            Text(value)
                .font(.title2)
                .fontWeight(.bold)
            
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
    }
}

// MARK: - 舞种分布

struct DanceStyleDistribution: View {
    let records: [TrainingRecord]
    
    private var distribution: [String: Int] {
        Dictionary(grouping: records, by: { $0.danceStyle })
            .mapValues { $0.count }
            .sorted { $0.value > $1.value }
            .reduce(into: [:]) { $0[$1.key] = $1.value }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("舞种分布")
                .font(.headline)
            
            if distribution.isEmpty {
                Text("暂无数据")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding()
            } else {
                ForEach(Array(distribution.prefix(5)), id: \.key) { style, count in
                    DanceStyleRow(style: style, count: count, total: records.count)
                }
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
    }
}

// MARK: - 舞种行

struct DanceStyleRow: View {
    let style: String
    let count: Int
    let total: Int
    
    var percentage: Double {
        total > 0 ? Double(count) / Double(total) * 100 : 0
    }
    
    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text(style)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Spacer()
                
                Text("\(count) 次")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                Text(String(format: "%.0f%%", percentage))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .frame(width: 40, alignment: .trailing)
            }
            
            // 进度条
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(Color.gray.opacity(0.2))
                        .frame(height: 6)
                        .cornerRadius(3)
                    
                    Rectangle()
                        .fill(danceStyleColor(for: style))
                        .frame(width: geometry.size.width * CGFloat(percentage / 100), height: 6)
                        .cornerRadius(3)
                }
            }
            .frame(height: 6)
        }
    }
    
    private func danceStyleColor(for style: String) -> Color {
        switch style {
        case "Jazz": return .danceStyleJazz
        case "HipHop": return .danceStyleHipHop
        case "Breaking": return .danceStyleBreaking
        case "Urban": return .danceStyleUrban
        default: return .gray
        }
    }
}

// MARK: - 连续打卡卡片

struct ConsecutiveDaysCard: View {
    let records: [TrainingRecord]
    
    private var consecutiveDays: Int {
        guard !records.isEmpty else { return 0 }
        
        let sortedDates = records.map { $0.createdAt }.sorted(by: >)
        
        var consecutiveDays = 1
        var currentDate = sortedDates[0]
        
        for i in 1..<sortedDates.count {
            let nextDate = sortedDates[i]
            
            let daysBetween = currentDate.daysBetween(to: nextDate)
            if daysBetween == -1 {
                consecutiveDays += 1
                currentDate = nextDate
            } else if daysBetween == 0 {
                continue
            } else {
                break
            }
        }
        
        return consecutiveDays
    }
    
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: "flame.fill")
                .font(.system(size: 30))
                .foregroundColor(.orange)
            
            VStack(alignment: .leading, spacing: 4) {
                Text("连续打卡")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                Text("\(consecutiveDays) 天")
                    .font(.title2)
                    .fontWeight(.bold)
            }
            
            Spacer()
        }
        .padding()
        .background(
            LinearGradient(
                gradient: Gradient(colors: [Color.orange.opacity(0.2), Color.red.opacity(0.2)]),
                startPoint: .leading,
                endPoint: .trailing
            )
        )
        .cornerRadius(12)
    }
}

// MARK: - 空状态

struct EmptyStatisticsView: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "chart.bar.fill")
                .font(.system(size: 60))
                .foregroundColor(.secondary)
            
            Text("暂无统计数据")
                .font(.title2)
                .foregroundColor(.primary)
            
            Text("开始记录你的训练，统计数据将会在这里显示")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .padding()
    }
}

#Preview {
    StatisticsView()
        .modelContainer(for: TrainingRecord.self, inMemory: true)
}
