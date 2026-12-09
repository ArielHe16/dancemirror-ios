//
//  TimelineView.swift
//  DanceMirror
//
//  时间线主页（骨架）
//

import SwiftUI
import SwiftData

struct TimelineView: View {
    @Query(sort: \TrainingRecord.createdAt, order: .reverse) var records: [TrainingRecord]
    @Environment(\.modelContext) var modelContext
    @State private var isRefreshing = false
    
    // 按日期分组的记录
    private var groupedRecords: [(date: Date, records: [TrainingRecord])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: records) { record in
            // 按日期分组（年-月-日）
            let components = calendar.dateComponents([.year, .month, .day], from: record.createdAt)
            let date = calendar.date(from: components) ?? record.createdAt
            return date
        }
        
        // 按日期排序
        return grouped.sorted { $0.key > $1.key }
            .map { (date: $0.key, records: $0.value) }
    }
    
    var body: some View {
        NavigationStack {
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
                    .refreshable {
                        await refreshData()
                    }
                }
            }
            .navigationTitle("时间线")
            .navigationBarTitleDisplayMode(.large)
            .background(Color(.systemGroupedBackground))
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    if !records.isEmpty {
                        Button {
                            // TODO: 筛选功能
                        } label: {
                            Image(systemName: "line.3.horizontal.decrease.circle")
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - 刷新
    
    @MainActor
    private func refreshData() async {
        isRefreshing = true
        
        // 模拟网络请求延迟
        try? await Task.sleep(nanoseconds: 500_000_000)
        
        // 在实际应用中，这里可以重新查询数据或同步 iCloud
        
        isRefreshing = false
    }
}

// MARK: - 空状态视图

struct EmptyTimelineView: View {
    var body: some View {
        VStack(spacing: 24) {
            // 装饰性图标区域
            ZStack {
                Circle()
                    .fill(Color.themePrimary.opacity(0.08))
                    .frame(width: 120, height: 120)
                
                Circle()
                    .fill(Color.themePrimary.opacity(0.12))
                    .frame(width: 90, height: 90)
                
                Image(systemName: "music.note.list")
                    .font(.system(size: 42, weight: .light))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color.themePrimary, Color.themePrimary.opacity(0.6)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }
            
            VStack(spacing: 8) {
                Text("还没有训练记录")
                    .font(.title3.weight(.semibold))
                    .foregroundColor(.primary)
                
                Text("点击下方 + 按钮开始记录你的舞蹈练习吧")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 48)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}

#Preview {
    TimelineView()
        .modelContainer(for: TrainingRecord.self, inMemory: true)
}
