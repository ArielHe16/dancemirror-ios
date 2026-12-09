//
//  TrainingShareStatsView.swift
//  DanceMirror
//
//  分享前的训练统计筛选页
//

import SwiftUI

enum TrainingShareRangeMode: String, CaseIterable {
    case monthly = "月"
    case yearly = "年"
}

struct TrainingShareStatsView: View {
    let records: [TrainingRecord]

    @Environment(\.dismiss) private var dismiss
    @State private var rangeMode: TrainingShareRangeMode = .monthly
    @State private var selectedMonthStart: Date
    @State private var selectedYear: Int
    @State private var showingSharePreview = false

    init(records: [TrainingRecord]) {
        self.records = records
        let calendar = Calendar.current
        let now = Date()
        let monthStart = calendar.dateInterval(of: .month, for: now)?.start ?? now
        _selectedMonthStart = State(initialValue: monthStart)
        _selectedYear = State(initialValue: calendar.component(.year, from: now))
    }

    private var selectedRange: (start: Date, end: Date) {
        let calendar = Calendar.current
        switch rangeMode {
        case .monthly:
            let interval = calendar.dateInterval(of: .month, for: selectedMonthStart)
            return (
                start: interval?.start ?? selectedMonthStart,
                end: min(interval?.end.addingTimeInterval(-1) ?? Date(), Date())
            )
        case .yearly:
            let start = calendar.date(from: DateComponents(year: selectedYear, month: 1, day: 1)) ?? Date()
            let end = calendar.date(from: DateComponents(year: selectedYear, month: 12, day: 31, hour: 23, minute: 59, second: 59)) ?? Date()
            return (start: start, end: min(end, Date()))
        }
    }

    private var filteredRecords: [TrainingRecord] {
        records.filter { $0.createdAt >= selectedRange.start && $0.createdAt <= selectedRange.end }
    }

    private var stats: TrainingShareStats {
        TrainingShareStats(records: filteredRecords)
    }

    private var periodTitle: String {
        switch rangeMode {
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
        switch rangeMode {
        case .monthly:
            let currentMonth = calendar.dateInterval(of: .month, for: Date())?.start ?? Date()
            return selectedMonthStart < currentMonth
        case .yearly:
            return selectedYear < calendar.component(.year, from: Date())
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Picker("统计范围", selection: $rangeMode) {
                    ForEach(TrainingShareRangeMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                selectedPeriodHeader
                heroStats
                summaryGrid
                distributionCard
                shareCTA
            }
            .padding(20)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("训练统计")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                ModalDismissButton { dismiss() }
            }
        }
        .sheet(isPresented: $showingSharePreview) {
            SharePreviewSheet(
                records: records,
                monthStart: selectedRange.start,
                monthEnd: selectedRange.end,
                initialMode: rangeMode == .monthly ? .monthly : .yearly
            )
        }
    }

    private var selectedPeriodHeader: some View {
        HStack(spacing: 14) {
            Text(periodTitle)
                .font(.title2.weight(.semibold))
                .foregroundColor(.primary)

            Button {
                stepSelectedRange(by: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .frame(width: 34, height: 34)
                    .background(Color(.systemBackground), in: Circle())
            }
            .buttonStyle(.plain)

            Button {
                stepSelectedRange(by: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .frame(width: 34, height: 34)
                    .background(Color(.systemBackground), in: Circle())
                    .opacity(canStepForward ? 1 : 0.35)
            }
            .buttonStyle(.plain)
            .disabled(!canStepForward)
        }
    }

    private var heroStats: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .lastTextBaseline, spacing: 6) {
                Text("\(stats.trainingCount)")
                    .font(.system(size: 58, weight: .heavy))
                    .monospacedDigit()
                Text("次训练")
                    .font(.title3.weight(.semibold))
            }

            Text("累计 \(stats.durationText) · \(stats.trainingDays) 天有训练")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
    }

    private var summaryGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
            ShareStatTile(title: "累计时长", value: stats.durationText, icon: "clock.fill")
            ShareStatTile(title: "训练天数", value: "\(stats.trainingDays) 天", icon: "flame.fill")
            ShareStatTile(title: "最长连续", value: "\(stats.longestStreak) 天", icon: "bolt.fill")
            ShareStatTile(title: "最常练", value: stats.topStyle ?? "暂无", icon: "star.fill")
        }
    }

    private var distributionCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(rangeMode == .monthly ? "本月训练分布" : "年度训练分布")
                    .font(.headline)
                Spacer()
                Image(systemName: "calendar")
                    .foregroundColor(.secondary)
            }

            TrainingDistributionBars(
                rangeMode: rangeMode,
                records: filteredRecords,
                selectedMonthStart: selectedMonthStart,
                selectedYear: selectedYear
            )

            if let busiest = stats.busiestDayText {
                Text(busiest)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.themePrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Color.themePrimary.opacity(0.10), in: Capsule())
            }
        }
        .padding(18)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var shareCTA: some View {
        Button {
            showingSharePreview = true
        } label: {
            Label("生成分享图", systemImage: "square.and.arrow.up")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(Color.themePrimary, in: Capsule())
                .foregroundColor(.white)
        }
        .buttonStyle(.plain)
    }

    private func stepSelectedRange(by delta: Int) {
        let calendar = Calendar.current
        switch rangeMode {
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
}

private struct TrainingShareStats {
    let records: [TrainingRecord]

    var trainingCount: Int { records.count }

    var trainingDays: Int {
        Set(records.map { Calendar.current.startOfDay(for: $0.createdAt) }).count
    }

    var totalMinutes: Int {
        records.reduce(0) { $0 + ($1.classDurationMinutes ?? 60) }
    }

    var durationText: String {
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours > 0 && minutes > 0 { return "\(hours)小时\(minutes)分钟" }
        if hours > 0 { return "\(hours)小时" }
        return "\(minutes)分钟"
    }

    var longestStreak: Int {
        let days = Set(records.map { Calendar.current.startOfDay(for: $0.createdAt) }).sorted()
        guard !days.isEmpty else { return 0 }
        var longest = 1
        var current = 1
        for index in 1..<days.count {
            let diff = Calendar.current.dateComponents([.day], from: days[index - 1], to: days[index]).day ?? 0
            current = diff == 1 ? current + 1 : 1
            longest = max(longest, current)
        }
        return longest
    }

    var topStyle: String? {
        Dictionary(grouping: records, by: { $0.danceStyle })
            .mapValues(\.count)
            .max { $0.value < $1.value }?
            .key
    }

    var busiestDayText: String? {
        let grouped = Dictionary(grouping: records) { Calendar.current.startOfDay(for: $0.createdAt) }
        guard let busiest = grouped.max(by: { $0.value.count < $1.value.count }) else { return nil }
        let day = Calendar.current.component(.day, from: busiest.key)
        let minutes = busiest.value.reduce(0) { $0 + ($1.classDurationMinutes ?? 60) }
        let hours = minutes / 60
        let remain = minutes % 60
        let duration = hours > 0 ? "\(hours)小时\(remain)分钟" : "\(remain)分钟"
        return "\(day) 日训练最多 · \(duration)"
    }
}

private struct ShareStatTile: View {
    let title: String
    let value: String
    let icon: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .foregroundColor(.themePrimary)
            Text(value)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

private struct TrainingDistributionBars: View {
    let rangeMode: TrainingShareRangeMode
    let records: [TrainingRecord]
    let selectedMonthStart: Date
    let selectedYear: Int

    private var buckets: [(label: String, value: Int)] {
        let calendar = Calendar.current
        switch rangeMode {
        case .monthly:
            let days = calendar.range(of: .day, in: .month, for: selectedMonthStart) ?? 1..<31
            let counts = Dictionary(grouping: records) { calendar.component(.day, from: $0.createdAt) }
                .mapValues { $0.reduce(0) { $0 + ($1.classDurationMinutes ?? 60) } }
            return days.map { day in (label: "\(day)", value: counts[day] ?? 0) }
        case .yearly:
            let counts = Dictionary(grouping: records) { calendar.component(.month, from: $0.createdAt) }
                .mapValues { $0.count }
            return (1...12).map { month in (label: "\(month)", value: counts[month] ?? 0) }
        }
    }

    var body: some View {
        let maxValue = max(1, buckets.map(\.value).max() ?? 1)

        HStack(alignment: .bottom, spacing: 4) {
            ForEach(Array(buckets.enumerated()), id: \.offset) { _, bucket in
                VStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(bucket.value > 0 ? Color.themePrimary : Color(.systemGray5))
                        .frame(height: bucket.value > 0 ? max(8, CGFloat(bucket.value) / CGFloat(maxValue) * 140) : 6)

                    if shouldShowLabel(bucket.label) {
                        Text(bucket.label)
                            .font(.system(size: 9))
                            .foregroundColor(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .bottom)
            }
        }
        .frame(height: 170)
    }

    private func shouldShowLabel(_ label: String) -> Bool {
        guard let value = Int(label) else { return false }
        switch rangeMode {
        case .monthly:
            return value == 1 || value % 5 == 0
        case .yearly:
            return true
        }
    }
}

#Preview {
    NavigationStack {
        TrainingShareStatsView(records: [])
    }
}
