//
//  TimelineListView.swift
//  DanceMirror
//
//  时间线列表视图（记录模式）
//

import SwiftUI
import SwiftData

struct TimelineListView: View {
    @Query(sort: \TrainingRecord.createdAt, order: .reverse) var records: [TrainingRecord]
    
    private var groupedRecords: [(date: Date, records: [TrainingRecord])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: records) { record in
            let components = calendar.dateComponents([.year, .month, .day], from: record.createdAt)
            let date = calendar.date(from: components) ?? record.createdAt
            return date
        }
        return grouped.sorted { $0.key > $1.key }
            .map { (date: $0.key, records: $0.value) }
    }
    
    var body: some View {
        Group {
            if records.isEmpty {
                EmptyTimelineView()
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(groupedRecords, id: \.date) { group in
                            DateSection(date: group.date.formattedString(), records: group.records)
                        }
                    }
                }
            }
        }
        .background(Color.themeGroupedSurface)
    }
}

#Preview {
    TimelineListView()
        .modelContainer(for: TrainingRecord.self, inMemory: true)
}
