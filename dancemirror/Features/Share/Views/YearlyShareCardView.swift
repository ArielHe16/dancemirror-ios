//
//  YearlyShareCardView.swift
//  DanceMirror
//
//  年度训练分享卡片 ── "舞动年度"沉浸式深色设计
//
//  视觉设计语言：
//  ┌─ 珊瑚→暖橙渐变顶部条（4px）─────────────────────┐
//  │  DanceMirror                         2025 年度报告 │
//  │                                                   │
//  │  你在 2025 年                   ← 引导句          │
//  │  48  次                        ← 超大主数字        │
//  │  起舞                                             │
//  │                                                   │
//  │  [🔥 32天] [⏱ 4h30m] [⚡ 12天]  ← 三枚状态徽章   │
//  │  ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─  ← 渐变分隔线     │
//  │  月度训练热度                    ← 竖条柱状图      │
//  │  ╷╷╷▆╷▇▄╷╷▅╷╷                                   │
//  │  1 2 3 4 …                    12                  │
//  │                                                   │
//  │  年度最爱舞种                    ← 舞种排行榜      │
//  │  🥇 Hiphop ████████ 22        ← 渐变条            │
//  │  🥈 Jazz   █████    15                            │
//  │  🥉 …                                            │
//  │                                   DanceMirror ·  │
//  └──────────────────────────────────────────────────┘
//
//  背景：深邃蓝紫渐变 + 光晕装饰圆 + 幽灵年份水印字
//

import SwiftUI

// MARK: - 年度分享卡片

struct YearlyShareCardView: View {
    let records: [TrainingRecord]
    let year:    Int

    static let cardWidth:  CGFloat = 390
    static let cardHeight: CGFloat = 780

    private var stats: YearlyStats { calculateStats() }

    // ── 调色板 ──────────────────────────────────────────
    private let bg1  = Color(red: 0.05, green: 0.05, blue: 0.13)   // 深海蓝
    private let bg2  = Color(red: 0.09, green: 0.06, blue: 0.21)   // 深紫
    private let accA = Color(red: 1.00, green: 0.42, blue: 0.42)   // 珊瑚（themePrimary）
    private let accB = Color(red: 1.00, green: 0.56, blue: 0.22)   // 暖橙

    // MARK: - Body

    var body: some View {
        ZStack(alignment: .top) {

            // ── 背景渐变 ─────────────────────────────────
            LinearGradient(colors: [bg1, bg2],
                           startPoint: .topLeading,
                           endPoint:   .bottomTrailing)

            // ── 装饰层（光晕 + 幽灵年份水印）────────────
            GeometryReader { geo in
                // 右上光晕
                Circle()
                    .fill(accA.opacity(0.14))
                    .frame(width: 240, height: 240)
                    .blur(radius: 55)
                    .position(x: geo.size.width * 0.88, y: geo.size.height * 0.13)

                // 左下光晕
                Circle()
                    .fill(accB.opacity(0.09))
                    .frame(width: 200, height: 200)
                    .blur(radius: 55)
                    .position(x: geo.size.width * 0.14, y: geo.size.height * 0.83)

                // 幽灵水印：取年份后两位，如"25"
                Text(String(year % 100))
                    .font(.system(size: 215, weight: .black, design: .rounded))
                    .foregroundColor(Color.white.opacity(0.032))
                    .position(x: geo.size.width * 0.62, y: geo.size.height * 0.27)
            }

            // ── 内容层 ───────────────────────────────────
            VStack(spacing: 0) {

                // 渐变顶部条
                LinearGradient(colors: [accA, accB],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(height: 4)

                VStack(alignment: .leading, spacing: 0) {

                    headerRow
                        .padding(.top, 20)
                        .padding(.horizontal, 28)

                    heroSection
                        .padding(.top, 24)
                        .padding(.horizontal, 28)

                    statBadgeRow
                        .padding(.top, 22)
                        .padding(.horizontal, 28)

                    // 渐变分隔线
                    LinearGradient(
                        colors: [.clear, Color.white.opacity(0.13), .clear],
                        startPoint: .leading, endPoint: .trailing
                    )
                    .frame(height: 1)
                    .padding(.top, 24)
                    .padding(.horizontal, 20)

                    monthBarSection
                        .padding(.top, 20)
                        .padding(.horizontal, 28)

                    if !stats.styleStats.isEmpty {
                        styleRankSection
                            .padding(.top, 22)
                            .padding(.horizontal, 28)
                    }

                    Spacer(minLength: 16)

                    footerBranding
                        .padding(.horizontal, 28)
                        .padding(.bottom, 20)
                }
            }
        }
        .frame(width: Self.cardWidth, height: Self.cardHeight)
        .clipped()
    }

    // MARK: - Header ─────────────────────────────────────

    private var headerRow: some View {
        HStack {
            HStack(spacing: 6) {
                Image(systemName: "figure.dance")
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(accA)
                Text("DanceMirror")
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(.white)
            }
            Spacer()
            Text("\(year) 年度报告")
                .font(.caption2)
                .foregroundColor(.white.opacity(0.38))
        }
    }

    // MARK: - Hero ────────────────────────────────────────

    private var heroSection: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("你在 \(year) 年")
                .font(.title3.weight(.medium))
                .foregroundColor(.white.opacity(0.62))

            HStack(alignment: .lastTextBaseline, spacing: 8) {
                Text("\(stats.trainingCount)")
                    .font(.system(size: 86, weight: .black))
                    .foregroundColor(.white)
                    .monospacedDigit()
                    .shadow(color: accA.opacity(0.40), radius: 20, y: 4)

                VStack(alignment: .leading, spacing: 1) {
                    Text("次")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.white.opacity(0.70))
                    Text("起舞")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.35))
                }
                .offset(y: -6)
            }
        }
    }

    // MARK: - Stat badges ─────────────────────────────────

    private var statBadgeRow: some View {
        HStack(spacing: 8) {
            YearBadge(value: "\(stats.trainingDays)天",
                      label: "有训练",
                      icon:  "flame.fill",
                      color: accA)
            YearBadge(value: formatDuration(stats.totalDuration),
                      label: "累计时长",
                      icon:  "clock.fill",
                      color: Color(red: 0.40, green: 0.78, blue: 0.96))
            YearBadge(value: "\(stats.longestStreak)天",
                      label: "最长连续",
                      icon:  "bolt.fill",
                      color: accB)
        }
    }

    // MARK: - Month bar chart ─────────────────────────────

    private var monthBarSection: some View {
        VStack(alignment: .leading, spacing: 10) {

            HStack {
                Text("月度训练热度")
                    .font(.caption.weight(.medium))
                    .foregroundColor(.white.opacity(0.50))
                Spacer()
                Text("\(stats.trainingDays) 天")
                    .font(.caption2)
                    .foregroundColor(accA)
            }

            let monthlyCount = stats.monthlyCount
            let maxCount     = max(1, monthlyCount.values.max() ?? 1)
            let barMaxH: CGFloat = 62

            HStack(alignment: .bottom, spacing: 0) {
                ForEach(1...12, id: \.self) { month in
                    let count  = monthlyCount[month] ?? 0
                    let ratio  = CGFloat(count) / CGFloat(maxCount)
                    let filled = count > 0

                    VStack(spacing: 3) {
                        // 训练量标注
                        if filled {
                            Text("\(count)")
                                .font(.system(size: 7, weight: .semibold))
                                .foregroundColor(.white.opacity(0.55))
                        } else {
                            Color.clear
                        }
                        // 竖条
                        RoundedRectangle(cornerRadius: 3)
                            .fill(
                                LinearGradient(
                                    colors: filled ? [accA, accB] : [Color.white.opacity(0.08), Color.white.opacity(0.06)],
                                    startPoint: .top, endPoint: .bottom
                                )
                            )
                            .frame(height: filled ? max(6, barMaxH * ratio) : 6)
                        // 月份号
                        Text("\(month)")
                            .font(.system(size: 8))
                            .foregroundColor(.white.opacity(filled ? 0.50 : 0.22))
                    }
                    .frame(height: 10 + barMaxH + 14)   // count + bar + label
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    // MARK: - Style ranking ───────────────────────────────

    private var styleRankSection: some View {
        let top      = Array(stats.styleStats.prefix(3))
        let maxCount = max(1, top.first?.count ?? 1)

        return VStack(alignment: .leading, spacing: 10) {
            Text("年度最爱舞种")
                .font(.caption.weight(.medium))
                .foregroundColor(.white.opacity(0.50))

            VStack(spacing: 10) {
                ForEach(Array(top.enumerated()), id: \.offset) { idx, stat in
                    HStack(spacing: 10) {
                        // 奖牌
                        Text(rankEmoji(idx))
                            .font(.system(size: 16))
                            .frame(width: 24)

                        // 舞种名
                        Text(stat.style)
                            .font(.caption.weight(.medium))
                            .foregroundColor(.white.opacity(0.90))
                            .frame(width: 56, alignment: .leading)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)

                        // 渐变进度条
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.white.opacity(0.08))
                                    .frame(height: 7)
                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: [accA, accB.opacity(0.75)],
                                            startPoint: .leading, endPoint: .trailing
                                        )
                                    )
                                    .frame(
                                        width: max(7, geo.size.width
                                                   * CGFloat(stat.count) / CGFloat(maxCount)),
                                        height: 7
                                    )
                            }
                        }
                        .frame(height: 7)

                        // 次数
                        Text("\(stat.count)")
                            .font(.system(size: 10).monospacedDigit())
                            .foregroundColor(.white.opacity(0.42))
                            .frame(width: 24, alignment: .trailing)
                    }
                }
            }
        }
    }

    // MARK: - Footer ──────────────────────────────────────

    private var footerBranding: some View {
        HStack {
            Spacer()
            HStack(spacing: 4) {
                Image(systemName: "figure.dance")
                    .font(.system(size: 9))
                Text("DanceMirror · 记录每一次成长")
                    .font(.system(size: 9))
            }
            .foregroundColor(.white.opacity(0.17))
        }
    }

    // MARK: - Helpers ─────────────────────────────────────

    private func rankEmoji(_ idx: Int) -> String {
        switch idx {
        case 0: return "🥇"
        case 1: return "🥈"
        default: return "🥉"
        }
    }

    private func formatDuration(_ minutes: Int) -> String {
        let h = minutes / 60
        let m = minutes % 60
        if h > 0 && m > 0 { return "\(h)h\(m)m" }
        if h > 0           { return "\(h)h" }
        return "\(m)min"
    }

    // MARK: - Stats calculation ───────────────────────────

    private func calculateStats() -> YearlyStats {
        let cal         = Calendar.current
        let yearRecords = records.filter {
            cal.component(.year, from: $0.createdAt) == year
        }

        let trainingCount = yearRecords.count
        let uniqueDays    = Set(yearRecords.map { cal.startOfDay(for: $0.createdAt) })
        let trainingDays  = uniqueDays.count
        let totalDuration = yearRecords.reduce(0) { $0 + ($1.classDurationMinutes ?? 60) }

        // 最长连续天数
        let sortedDays = uniqueDays.sorted()
        var longest = sortedDays.isEmpty ? 0 : 1
        var current = longest
        var prev: Date?
        for day in sortedDays {
            if let p = prev,
               cal.dateComponents([.day], from: p, to: day).day == 1 {
                current += 1
            } else if prev != nil {
                current = 1
            }
            longest = max(longest, current)
            prev    = day
        }

        // 按月统计
        var monthly: [Int: Int] = [:]
        for r in yearRecords {
            monthly[cal.component(.month, from: r.createdAt), default: 0] += 1
        }

        // 舞种排行
        var styleDict: [String: Int] = [:]
        for r in yearRecords { styleDict[r.danceStyle, default: 0] += 1 }
        let styleStats = styleDict
            .map { TrainingStyleStat(style: $0.key, count: $0.value, total: trainingCount) }
            .sorted { $0.count > $1.count }

        return YearlyStats(
            trainingCount: trainingCount,
            trainingDays:  trainingDays,
            totalDuration: totalDuration,
            longestStreak: longest,
            monthlyCount:  monthly,
            styleStats:    styleStats
        )
    }
}

// MARK: - 状态徽章

private struct YearBadge: View {
    let value: String
    let label: String
    let icon:  String
    let color: Color

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption2.weight(.semibold))
                .foregroundColor(color)
            Text(value)
                .font(.subheadline.weight(.bold))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            Text(label)
                .font(.system(size: 9))
                .foregroundColor(.white.opacity(0.42))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 13)
        .background(Color.white.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(color.opacity(0.28), lineWidth: 1)
        )
    }
}

// MARK: - 数据模型

private struct YearlyStats {
    let trainingCount: Int
    let trainingDays:  Int
    let totalDuration: Int
    let longestStreak: Int
    let monthlyCount:  [Int: Int]
    let styleStats:    [TrainingStyleStat]
}

// MARK: - 预览

#Preview {
    ScrollView {
        // Mock 数据：模拟有实际记录的状态
        YearlyShareCardView(records: [], year: 2025)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .shadow(color: .black.opacity(0.45), radius: 24, y: 10)
            .padding()
    }
    .background(Color(.systemGroupedBackground))
}
