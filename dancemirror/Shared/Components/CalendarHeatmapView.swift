//
//  CalendarHeatmapView.swift
//  DanceMirror
//
//  日历热力图组件
//

import SwiftUI

struct CalendarHeatmapView: View {
    let records: [TrainingRecord]
    
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
    private let weekDayLabels = ["日", "一", "二", "三", "四", "五", "六"]
    
    private var trainingDates: Set<Date> {
        Set(records.map { Calendar.current.startOfDay(for: $0.createdAt) })
    }
    
    private var last90Days: [Date] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let startDate = calendar.date(byAdding: .day, value: -89, to: today) ?? today
        
        var dates: [Date] = []
        var currentDate = startDate
        
        while currentDate <= today {
            dates.append(currentDate)
            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate) ?? currentDate
        }
        
        return dates
    }
    
    var body: some View {
        VStack(spacing: 8) {
            // 星期标签
            HStack(spacing: 4) {
                ForEach(weekDayLabels, id: \.self) { label in
                    Text(label)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            
            // 热力图网格
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(last90Days, id: \.self) { date in
                    HeatmapCell(
                        date: date,
                        isTrainingDay: trainingDates.contains(date)
                    )
                }
            }
            
            // 图例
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
        .padding(.horizontal, 4)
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

// MARK: - 热力图单元格

private struct HeatmapCell: View {
    let date: Date
    let isTrainingDay: Bool
    
    var body: some View {
        Rectangle()
            .fill(isTrainingDay ? Color.themePrimary.opacity(0.7) : Color(.systemGray6))
            .frame(height: 12)
            .cornerRadius(2)
    }
}

#Preview {
    CalendarHeatmapView(records: [])
        .padding()
}
