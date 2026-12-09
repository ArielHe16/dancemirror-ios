//
//  TrainingShareCardView.swift
//  DanceMirror
//
//  训练统计分享卡片（精心设计，仿微信读书月报风格）
//

import SwiftUI

// MARK: - 分享卡片主视图

struct TrainingShareCardView: View {
    let records: [TrainingRecord]
    let startDate: Date
    let endDate: Date

    static let cardWidth:  CGFloat = 390
    static let cardHeight: CGFloat = 693

    private var stats: TrainingStats { calculateStats() }

    var body: some View {
        ZStack(alignment: .top) {
            // 温暖米白渐变背景
            LinearGradient(
                colors: [
                    Color(red: 1.00, green: 0.975, blue: 0.968),
                    Color(red: 1.00, green: 0.952, blue: 0.940)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(spacing: 0) {
                // 顶部装饰条
                Color.themePrimary.frame(height: 4)

                VStack(alignment: .leading, spacing: 0) {

                    // ── Logo + 月份 ──────────────────────
                    headerRow
                        .padding(.top, 22)
                        .padding(.horizontal, 28)

                    // ── 问候语 ────────────────────────────
                    greetingSection
                        .padding(.top, 18)
                        .padding(.horizontal, 28)

                    // ── 核心数字：训练次数 ─────────────────
                    heroStatSection
                        .padding(.top, 18)
                        .padding(.horizontal, 28)

                    // ── 分隔线 ────────────────────────────
                    Rectangle()
                        .fill(Color.black.opacity(0.07))
                        .frame(height: 1)
                        .padding(.top, 18)
                        .padding(.horizontal, 28)

                    // ── 三项次要指标 ───────────────────────
                    secondaryStatsRow
                        .padding(.top, 18)
                        .padding(.horizontal, 28)

                    // ── 本月日历热力图 ─────────────────────
                    calendarSection
                        .padding(.top, 18)
                        .padding(.horizontal, 28)

                    Spacer()

                    // ── 底部水印 ──────────────────────────
                    footerBranding
                        .padding(.horizontal, 28)
                        .padding(.bottom, 20)
                }
            }
        }
        .frame(width: Self.cardWidth, height: Self.cardHeight)
    }

    // MARK: - 子视图

    private var headerRow: some View {
        HStack(alignment: .center) {
            HStack(spacing: 6) {
                Image(systemName: "figure.dance")
                    .font(.subheadline)
                    .foregroundColor(.themePrimary)
                Text("DanceMirror")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(Color(.label))
            }
            Spacer()
            Text(monthYearText)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }

    private var greetingSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("你好，舞者！")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(.themePrimary)
            Text("坚持就是最美的姿态")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }

    private var heroStatSection: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .lastTextBaseline, spacing: 6) {
                Text("\(stats.trainingCount)")
                    .font(.system(size: 72, weight: .heavy))
                    .foregroundColor(Color(.label))
                    .monospacedDigit()
                VStack(alignment: .leading, spacing: 0) {
                    Text("次")
                        .font(.title2)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    Text("训练")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                }
                .offset(y: -4)
            }
            Text(periodSubtitle)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }

    private var secondaryStatsRow: some View {
        HStack(spacing: 10) {
            ShareMiniBox(
                value: formatDuration(stats.totalDuration),
                label: "累计时长",
                color: .themePrimary
            )
            ShareMiniBox(
                value: "\(stats.longestStreak)天",
                label: "最长连续",
                color: .orange
            )
            ShareMiniBox(
                value: stats.styleStats.first?.style ?? "—",
                label: "最爱舞种",
                color: Color(red: 0.27, green: 0.67, blue: 0.89)
            )
        }
    }

    private var calendarSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("本月训练记录")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
                Spacer()
                Text("\(stats.trainingDays) 天有训练")
                    .font(.caption)
                    .foregroundColor(.themePrimary)
            }

            ShareMiniCalendar(
                year:  Calendar.current.component(.year,  from: startDate),
                month: Calendar.current.component(.month, from: startDate),
                trainingDays: trainingDaysSet
            )
        }
    }

    private var footerBranding: some View {
        HStack {
            Spacer()
            HStack(spacing: 4) {
                Image(systemName: "figure.dance")
                    .font(.caption2)
                Text("DanceMirror · 记录每一次进步")
                    .font(.caption2)
            }
            .foregroundColor(Color.secondary.opacity(0.5))
        }
    }

    // MARK: - 辅助

    private var monthYearText: String {
        let f = DateFormatter()
        f.dateFormat = "yyyy年M月"
        return f.string(from: startDate)
    }

    private var periodSubtitle: String {
        let f = DateFormatter()
        f.dateFormat = "yyyy年M月"
        return "\(f.string(from: startDate)) 累计上课次数"
    }

    private var trainingDaysSet: Set<Int> {
        let cal  = Calendar.current
        let year  = cal.component(.year,  from: startDate)
        let month = cal.component(.month, from: startDate)
        return Set(records
            .filter {
                let c = cal.dateComponents([.year, .month], from: $0.createdAt)
                return c.year == year && c.month == month
            }
            .map { cal.component(.day, from: $0.createdAt) }
        )
    }

    private func calculateStats() -> TrainingStats {
        let filtered = records.filter {
            $0.createdAt >= startDate && $0.createdAt <= endDate
        }

        let trainingCount = filtered.count
        let trainingDays  = Set(filtered.map {
            Calendar.current.startOfDay(for: $0.createdAt)
        }).count

        let totalDuration = filtered.reduce(0) {
            $0 + ($1.classDurationMinutes ?? 60)
        }

        // 最长连续天数
        let sortedDates = Set(filtered.map {
            Calendar.current.startOfDay(for: $0.createdAt)
        }).sorted()
        var longestStreak  = sortedDates.isEmpty ? 0 : 1
        var currentStreak  = longestStreak
        var previousDate: Date?
        for date in sortedDates {
            if let prev = previousDate,
               Calendar.current.dateComponents([.day], from: prev, to: date).day == 1 {
                currentStreak += 1
            } else if previousDate != nil {
                currentStreak = 1
            }
            longestStreak = max(longestStreak, currentStreak)
            previousDate  = date
        }

        // 舞种统计
        var styleDict: [String: Int] = [:]
        for r in filtered { styleDict[r.danceStyle, default: 0] += 1 }
        let styleStats = styleDict
            .map { TrainingStyleStat(style: $0.key, count: $0.value, total: filtered.count) }
            .sorted { $0.count > $1.count }

        return TrainingStats(
            trainingCount: trainingCount,
            trainingDays:  trainingDays,
            totalDuration: totalDuration,
            longestStreak: longestStreak,
            styleStats:    styleStats
        )
    }

    private func formatDuration(_ minutes: Int) -> String {
        let h = minutes / 60
        let m = minutes % 60
        if h > 0 && m > 0 { return "\(h)h\(m)m" }
        if h > 0            { return "\(h)h" }
        return "\(m)min"
    }
}

// MARK: - 次要指标卡片

private struct ShareMiniBox: View {
    let value: String
    let label: String
    let color: Color

    var body: some View {
        VStack(spacing: 5) {
            Text(value)
                .font(.headline)
                .fontWeight(.bold)
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color.white.opacity(0.80))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(color.opacity(0.15), lineWidth: 1)
        )
    }
}

// MARK: - 小型日历

private struct ShareMiniCalendar: View {
    let year:  Int
    let month: Int
    let trainingDays: Set<Int>

    private let columns     = Array(repeating: GridItem(.flexible(), spacing: 3), count: 7)
    private let weekLabels  = ["日", "一", "二", "三", "四", "五", "六"]

    private var days: [Int?] {
        guard
            let firstDay = Calendar.current.date(
                from: DateComponents(year: year, month: month, day: 1)
            ),
            let range = Calendar.current.range(of: .day, in: .month, for: firstDay)
        else { return [] }

        let lead = Calendar.current.component(.weekday, from: firstDay) - 1
        return Array(repeating: nil, count: lead) + range.map { Optional($0) }
    }

    var body: some View {
        VStack(spacing: 3) {
            // 星期标签
            HStack(spacing: 3) {
                ForEach(weekLabels, id: \.self) { label in
                    Text(label)
                        .font(.system(size: 9))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            // 日期格子
            LazyVGrid(columns: columns, spacing: 3) {
                ForEach(days.indices, id: \.self) { i in
                    if let day = days[i] {
                        let isTraining = trainingDays.contains(day)
                        ZStack {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(isTraining
                                      ? Color.themePrimary
                                      : Color.black.opacity(0.05))
                                .frame(height: 26)
                            Text("\(day)")
                                .font(.system(size: 9,
                                              weight: isTraining ? .bold : .regular))
                                .foregroundColor(isTraining
                                                 ? .white
                                                 : Color.secondary.opacity(0.6))
                        }
                    } else {
                        Color.clear.frame(height: 26)
                    }
                }
            }
        }
    }
}

// MARK: - 数据模型

struct TrainingStats {
    let trainingCount: Int
    let trainingDays:  Int
    let totalDuration: Int   // 分钟
    let longestStreak: Int
    let styleStats:    [TrainingStyleStat]
}

struct TrainingStyleStat {
    let style: String
    let count: Int
    let total: Int
    var percentage: Double {
        total > 0 ? Double(count) / Double(total) : 0
    }
}

// MARK: - 预览

#Preview {
    ScrollView {
        TrainingShareCardView(
            records: [],
            startDate: Calendar.current.date(
                from: Calendar.current.dateComponents([.year, .month], from: Date())
            )!,
            endDate: Date()
        )
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .shadow(color: .black.opacity(0.12), radius: 16, y: 6)
        .padding()
    }
    .background(Color(.systemGroupedBackground))
}
