//
//  AdvancedCalendarHeatmapView.swift
//  DanceMirror
//
//  高级日历热力图（当前月 + 分享）
//

import SwiftUI

struct AdvancedCalendarHeatmapView: View {
    let records: [TrainingRecord]

    private var trainingDates: Set<Date> {
        Set(records.map { Calendar.current.startOfDay(for: $0.createdAt) })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // 顶部控制栏
            HStack {
                Text("训练热力图")
                    .font(.headline)

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.secondary)
            }

            // 热力图内容
            CurrentMonthView(records: records, trainingDates: trainingDates)

            // 图例
            HeatmapLegend()
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.05), radius: 4, y: 2)
    }
}

// MARK: - 月视图

private struct CurrentMonthView: View {
    let records: [TrainingRecord]
    let trainingDates: Set<Date>

    private var currentMonth: (year: Int, month: Int) {
        let calendar = Calendar.current
        return (
            year: calendar.component(.year, from: Date()),
            month: calendar.component(.month, from: Date())
        )
    }
    
    var body: some View {
        MonthBlock(
            year: currentMonth.year,
            month: currentMonth.month,
            trainingDates: trainingDates,
            allRecords: records
        )
    }
}

// MARK: - 月份区块

private struct MonthBlock: View {
    let year: Int
    let month: Int
    let trainingDates: Set<Date>
    let allRecords: [TrainingRecord]
    
    private var monthRecords: [TrainingRecord] {
        recordsForMonth(year: year, month: month)
    }
    
    private var totalHours: Int {
        monthRecords.reduce(0) { hours, record in
            let cleaned = record.classDuration.replacingOccurrences(of: "h", with: "")
            return hours + Int(Double(cleaned) ?? 1.0)
        }
    }
    
    private var consecutiveDays: Int {
        // 简化计算：该月有训练的天数
        let calendar = Calendar.current
        let datesInMonth = trainingDates.filter { date in
            calendar.component(.year, from: date) == year &&
            calendar.component(.month, from: date) == month
        }
        return datesInMonth.count
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 月份标题和统计
            HStack {
                Text("\(year)-\(String(format: "%02d", month))")
                    .font(.title3)
                    .fontWeight(.bold)
                
                Spacer()
                
                Text("\(monthRecords.count)次训练 · \(totalHours)h · 坚持\(consecutiveDays)天")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            // 日历网格
            CalendarGrid(year: year, month: month, trainingDates: trainingDates)
        }
        .padding(.horizontal, 8)
    }
    
    private func recordsForMonth(year: Int, month: Int) -> [TrainingRecord] {
        let calendar = Calendar.current
        return allRecords.filter { record in
            calendar.component(.year, from: record.createdAt) == year &&
            calendar.component(.month, from: record.createdAt) == month
        }
    }
}

// MARK: - 日历网格

private struct CalendarGrid: View {
    let year: Int
    let month: Int
    let trainingDates: Set<Date>
    
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
    private let weekDayLabels = ["日", "一", "二", "三", "四", "五", "六"]
    
    private var daysInMonth: [Date?] {
        let calendar = Calendar.current
        guard let firstDayOfMonth = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
              let range = calendar.range(of: .day, in: .month, for: firstDayOfMonth) else {
            return []
        }
        
        let weekdayOfFirstDay = calendar.component(.weekday, from: firstDayOfMonth)
        var days: [Date?] = Array(repeating: nil, count: weekdayOfFirstDay - 1)
        
        for day in range {
            if let date = calendar.date(from: DateComponents(year: year, month: month, day: day)) {
                days.append(date)
            }
        }
        
        return days
    }
    
    var body: some View {
        VStack(spacing: 4) {
            // 星期标签
            HStack(spacing: 4) {
                ForEach(weekDayLabels, id: \.self) { label in
                    Text(label)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            
            // 日期网格
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(daysInMonth.indices, id: \.self) { index in
                    if let date = daysInMonth[index] {
                        HeatmapCell(
                            date: date,
                            isTrainingDay: trainingDates.contains(date)
                        )
                    } else {
                        Color.clear
                            .frame(height: 32)
                    }
                }
            }
        }
    }
}

// MARK: - 年视图

private struct YearView: View {
    let records: [TrainingRecord]
    let trainingDates: Set<Date>
    
    private var yearStats: [(year: Int, count: Int, hours: Int, days: Int)] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: records) { record in
            calendar.component(.year, from: record.createdAt)
        }
        
        return grouped.map { year, yearRecords in
            let totalHours = yearRecords.reduce(0) { hours, record in
                let cleaned = record.classDuration.replacingOccurrences(of: "h", with: "")
                return hours + Int(Double(cleaned) ?? 1.0)
            }
            
            let trainingDays = Set(yearRecords.map { calendar.startOfDay(for: $0.createdAt) }).count
            
            return (year, yearRecords.count, totalHours, trainingDays)
        }.sorted { $0.year > $1.year }
    }
    
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                ForEach(yearStats, id: \.year) { stat in
                    YearBlock(
                        year: stat.year,
                        count: stat.count,
                        hours: stat.hours,
                        days: stat.days,
                        trainingDates: trainingDates
                    )
                }
            }
            .padding(.horizontal, 8)
        }
    }
}

// MARK: - 年份区块

private struct YearBlock: View {
    let year: Int
    let count: Int
    let hours: Int
    let days: Int
    let trainingDates: Set<Date>
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 年份标题和统计
            HStack {
                Text("\(year)年")
                    .font(.title3)
                    .fontWeight(.bold)
                
                Spacer()
                
                Text("\(count)次训练 · \(hours)h · 坚持\(days)天")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            // 月度热力图网格
            MonthlyGrid(year: year, trainingDates: trainingDates)
        }
        .padding(.horizontal, 8)
    }
}

// MARK: - 月度网格（年视图用）

private struct MonthlyGrid: View {
    let year: Int
    let trainingDates: Set<Date>
    
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 12)
    private let monthLabels = ["1月", "2月", "3月", "4月", "5月", "6月", 
                               "7月", "8月", "9月", "10月", "11月", "12月"]
    
    private var monthTrainingDays: [Int] {
        let calendar = Calendar.current
        return (1...12).map { month in
            trainingDates.filter { date in
                calendar.component(.year, from: date) == year &&
                calendar.component(.month, from: date) == month
            }.count
        }
    }
    
    var body: some View {
        VStack(spacing: 4) {
            // 月份标签
            HStack(spacing: 2) {
                ForEach(monthLabels, id: \.self) { label in
                    Text(label.replacingOccurrences(of: "月", with: ""))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            
            // 训练天数网格
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(0..<12) { index in
                    let days = monthTrainingDays[index]
                    MonthlyCell(trainingDays: days)
                }
            }
        }
    }
}

// MARK: - 月度单元格

private struct MonthlyCell: View {
    let trainingDays: Int
    
    var body: some View {
        Rectangle()
            .fill(monthlyCellColor(trainingDays))
            .frame(height: 24)
            .cornerRadius(3)
    }
    
    private func monthlyCellColor(_ days: Int) -> Color {
        switch days {
        case 0: return Color(.systemGray6)
        case 1...3: return Color.themePrimary.opacity(0.3)
        case 4...7: return Color.themePrimary.opacity(0.6)
        default: return Color.themePrimary.opacity(0.9)
        }
    }
}

// MARK: - 热力图单元格

private struct HeatmapCell: View {
    let date: Date
    let isTrainingDay: Bool
    
    var body: some View {
        Rectangle()
            .fill(isTrainingDay ? Color.themePrimary.opacity(0.7) : Color(.systemGray6))
            .frame(height: 32)
            .cornerRadius(3)
    }
}

// MARK: - 图例

private struct HeatmapLegend: View {
    var body: some View {
        HStack(spacing: 4) {
            Text("少")
                .font(.caption2)
                .foregroundColor(.secondary)
            
            ForEach(0..<4) { level in
                Rectangle()
                    .fill(heatmapColor(for: level))
                    .frame(width: 12, height: 12)
                    .cornerRadius(2)
            }
            
            Text("多")
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(.top, 4)
    }
    
    private func heatmapColor(for level: Int) -> Color {
        switch level {
        case 0: return Color(.systemGray5)
        case 1: return Color.themePrimary.opacity(0.3)
        case 2: return Color.themePrimary.opacity(0.6)
        case 3: return Color.themePrimary.opacity(0.9)
        default: return Color(.systemGray5)
        }
    }
}

#Preview {
    AdvancedCalendarHeatmapView(records: [])
}
