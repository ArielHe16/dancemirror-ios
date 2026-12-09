//
//  DanceStyleIcon.swift
//  DanceMirror
//
//  Semantic glyphs for dance styles — each icon uses a characteristic
//  visual vocabulary: object, silhouette, or symbol as fits the style.
//

import SwiftUI

struct DanceStyleIcon: View {
    let style: String
    let color: Color
    let isSelected: Bool

    private var iconColor: Color {
        isSelected ? .white : color
    }

    var body: some View {
        Group {
            switch style {
            case "Jazz":    JazzGlyph(color: iconColor)
            case "Heels":   HeelsGlyph(color: iconColor)
            case "HipHop":  HipHopGlyph(color: iconColor)
            case "Urban":   UrbanGlyph(color: iconColor)
            case "Breaking": BreakingGlyph(color: iconColor)
            case "Popping": PoppingGlyph(color: iconColor)
            case "Locking": LockingGlyph(color: iconColor)
            case "Waacking": WaackingGlyph(color: iconColor)
            case "House":   HouseGlyph(color: iconColor)
            case "Afro":    AfroGlyph(color: iconColor)
            default:        OtherGlyph(color: iconColor)
            }
        }
    }
}

// MARK: - Jazz
// 剧场感扇形高踢腿 + 双臂展开（jazz hands 剪影）
private struct JazzGlyph: View {
    let color: Color
    var body: some View {
        ZStack {
            Circle()
                .fill(color)
                .frame(width: 4.5, height: 4.5)
                .offset(x: 1, y: -8)

            Path { path in
                // 身体（微微倾斜）
                path.move(to: CGPoint(x: 15, y: 8))
                path.addLine(to: CGPoint(x: 14, y: 15))
                // 双臂大幅展开向上
                path.move(to: CGPoint(x: 15, y: 10))
                path.addLine(to: CGPoint(x: 5, y: 7))
                path.move(to: CGPoint(x: 15, y: 10))
                path.addLine(to: CGPoint(x: 24, y: 7))
                // 支撑腿
                path.move(to: CGPoint(x: 14, y: 15))
                path.addLine(to: CGPoint(x: 10, y: 22))
                // 高踢腿（fan kick）
                path.move(to: CGPoint(x: 14, y: 15))
                path.addLine(to: CGPoint(x: 25, y: 11))
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
        }
    }
}

// MARK: - Heels
// 恨天高侧面剪影：尖头、细高跟、镂空弓形
private struct HeelsGlyph: View {
    let color: Color
    var body: some View {
        ZStack {
            // 鞋身填充（轻透明）
            Path { path in
                path.move(to: CGPoint(x: 3, y: 16))
                path.addCurve(to: CGPoint(x: 8, y: 11),
                             control1: CGPoint(x: 1, y: 14),
                             control2: CGPoint(x: 4, y: 10))
                path.addCurve(to: CGPoint(x: 19, y: 12),
                             control1: CGPoint(x: 11, y: 11),
                             control2: CGPoint(x: 15, y: 12))
                path.addCurve(to: CGPoint(x: 22, y: 9),
                             control1: CGPoint(x: 21, y: 12),
                             control2: CGPoint(x: 22, y: 11))
                path.addLine(to: CGPoint(x: 22, y: 13))
                // 弓形底（镂空感）
                path.addCurve(to: CGPoint(x: 9, y: 16),
                             control1: CGPoint(x: 21, y: 17),
                             control2: CGPoint(x: 15, y: 17))
                path.addLine(to: CGPoint(x: 3, y: 16))
                path.closeSubpath()
            }
            .fill(color.opacity(0.25))

            // 鞋面轮廓
            Path { path in
                path.move(to: CGPoint(x: 3, y: 16))
                path.addCurve(to: CGPoint(x: 8, y: 11),
                             control1: CGPoint(x: 1, y: 14),
                             control2: CGPoint(x: 4, y: 10))
                path.addCurve(to: CGPoint(x: 19, y: 12),
                             control1: CGPoint(x: 11, y: 11),
                             control2: CGPoint(x: 15, y: 12))
                path.addCurve(to: CGPoint(x: 22, y: 9),
                             control1: CGPoint(x: 21, y: 12),
                             control2: CGPoint(x: 22, y: 11))
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))

            // 细高跟（从鞋领口直线落地，最醒目的特征）
            Path { path in
                path.move(to: CGPoint(x: 22, y: 9))
                path.addLine(to: CGPoint(x: 22, y: 21))
                // 跟底横线
                path.move(to: CGPoint(x: 20, y: 21))
                path.addLine(to: CGPoint(x: 25, y: 21))
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))

            // 前掌底（短）
            Path { path in
                path.move(to: CGPoint(x: 3, y: 16))
                path.addLine(to: CGPoint(x: 3, y: 17))
                path.addLine(to: CGPoint(x: 9, y: 17))
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
        }
    }
}

// MARK: - HipHop
// 侧面棒球帽：帽檐向左延伸、帽冠圆顶在右，避免正面视角像餐盘
private struct HipHopGlyph: View {
    let color: Color
    var body: some View {
        ZStack {
            // 帽顶纽扣
            Circle()
                .fill(color)
                .frame(width: 3, height: 3)
                .offset(x: 5, y: -5)

            Path { path in
                // 帽檐（向左突出，侧面最具辨识度的特征）
                path.move(to: CGPoint(x: 3, y: 16))
                path.addLine(to: CGPoint(x: 3, y: 19))
                path.addLine(to: CGPoint(x: 13, y: 19))

                // 帽冠圆顶（从左边框到右边框）
                path.move(to: CGPoint(x: 8, y: 19))
                path.addLine(to: CGPoint(x: 8, y: 16))
                path.addCurve(to: CGPoint(x: 26, y: 16),
                             control1: CGPoint(x: 8, y: 4),
                             control2: CGPoint(x: 26, y: 4))
                path.addLine(to: CGPoint(x: 26, y: 19))
                path.addLine(to: CGPoint(x: 8, y: 19))

                // 帽檐接缝线（帽檐与帽冠的分界）
                path.move(to: CGPoint(x: 3, y: 16))
                path.addLine(to: CGPoint(x: 13, y: 16))

                // 汗带（帽冠内侧水平线）
                path.move(to: CGPoint(x: 8, y: 14))
                path.addLine(to: CGPoint(x: 26, y: 14))
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
    }
}

// MARK: - Urban
// 街舞 groove 律动：S型重心转移身体 + 顶髋 pose
private struct UrbanGlyph: View {
    let color: Color
    var body: some View {
        ZStack {
            Circle()
                .fill(color)
                .frame(width: 4.5, height: 4.5)
                .offset(x: 2, y: -8)

            Path { path in
                // S型身体（顶髋律动特征）
                path.move(to: CGPoint(x: 16, y: 7))
                path.addCurve(to: CGPoint(x: 18, y: 14),
                             control1: CGPoint(x: 20, y: 9),
                             control2: CGPoint(x: 21, y: 12))  // 右顶髋
                path.addCurve(to: CGPoint(x: 13, y: 18),
                             control1: CGPoint(x: 15, y: 16),
                             control2: CGPoint(x: 12, y: 17))

                // 左臂放松下垂
                path.move(to: CGPoint(x: 17, y: 11))
                path.addLine(to: CGPoint(x: 8, y: 15))

                // 右臂侧举（attitude）
                path.move(to: CGPoint(x: 17, y: 11))
                path.addLine(to: CGPoint(x: 23, y: 8))

                // 双腿
                path.move(to: CGPoint(x: 13, y: 18))
                path.addLine(to: CGPoint(x: 9, y: 23))
                path.move(to: CGPoint(x: 13, y: 18))
                path.addLine(to: CGPoint(x: 17, y: 23))
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
        }
    }
}

// MARK: - Breaking
// 倒立定格（B-boy headstand freeze）：头在下，双腿在空中张开
private struct BreakingGlyph: View {
    let color: Color
    var body: some View {
        ZStack {
            // 头在底部
            Circle()
                .fill(color)
                .frame(width: 5, height: 5)
                .offset(y: 8.5)

            Path { path in
                // 双臂撑地
                path.move(to: CGPoint(x: 4, y: 19))
                path.addLine(to: CGPoint(x: 12, y: 17))
                path.move(to: CGPoint(x: 16, y: 17))
                path.addLine(to: CGPoint(x: 24, y: 19))

                // 身体向上
                path.move(to: CGPoint(x: 14, y: 17))
                path.addLine(to: CGPoint(x: 13, y: 9))

                // 双腿在空中大开（freeze 定格）
                path.move(to: CGPoint(x: 13, y: 9))
                path.addLine(to: CGPoint(x: 4, y: 4))
                path.move(to: CGPoint(x: 13, y: 9))
                path.addLine(to: CGPoint(x: 23, y: 4))
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
        }
    }
}

// MARK: - Popping
// 闪电（机械电流 pop 感），填充实心，视觉冲击强
private struct PoppingGlyph: View {
    let color: Color
    var body: some View {
        Path { path in
            path.move(to: CGPoint(x: 19, y: 3))
            path.addLine(to: CGPoint(x: 11, y: 13))
            path.addLine(to: CGPoint(x: 16, y: 13))
            path.addLine(to: CGPoint(x: 9, y: 23))
            path.addLine(to: CGPoint(x: 18, y: 11))
            path.addLine(to: CGPoint(x: 13, y: 11))
            path.closeSubpath()
        }
        .fill(color)
    }
}

// MARK: - Locking
// 挂锁（lock 直译，辨识度极高）
private struct LockingGlyph: View {
    let color: Color
    var body: some View {
        ZStack {
            // 锁体
            Path { path in
                path.addRoundedRect(
                    in: CGRect(x: 7, y: 13, width: 14, height: 10),
                    cornerSize: CGSize(width: 2.5, height: 2.5)
                )
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))

            // 锁梁（U形弧）
            Path { path in
                path.move(to: CGPoint(x: 10, y: 13))
                path.addLine(to: CGPoint(x: 10, y: 9))
                path.addCurve(to: CGPoint(x: 18, y: 9),
                             control1: CGPoint(x: 10, y: 5),
                             control2: CGPoint(x: 18, y: 5))
                path.addLine(to: CGPoint(x: 18, y: 13))
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))

            // 锁孔
            Circle()
                .fill(color)
                .frame(width: 3.5, height: 3.5)
                .offset(y: 3)
        }
    }
}

// MARK: - Waacking
// 手臂大弧扫顶（waack 鞭打弧线是该舞种最显著特征）
private struct WaackingGlyph: View {
    let color: Color
    var body: some View {
        ZStack {
            Circle()
                .fill(color)
                .frame(width: 4.5, height: 4.5)
                .offset(x: -3, y: -7.5)

            Path { path in
                // 身体
                path.move(to: CGPoint(x: 11, y: 8))
                path.addLine(to: CGPoint(x: 12, y: 17))

                // Waacking 手臂：大弧线从体侧甩过头顶（最核心特征）
                path.move(to: CGPoint(x: 12, y: 12))
                path.addCurve(to: CGPoint(x: 25, y: 9),
                             control1: CGPoint(x: 17, y: 10),
                             control2: CGPoint(x: 23, y: 7))
                path.addCurve(to: CGPoint(x: 21, y: 3),
                             control1: CGPoint(x: 27, y: 7),
                             control2: CGPoint(x: 26, y: 2))
                path.addCurve(to: CGPoint(x: 11, y: 5),
                             control1: CGPoint(x: 16, y: 3),
                             control2: CGPoint(x: 13, y: 4))

                // 另一臂侧平
                path.move(to: CGPoint(x: 12, y: 12))
                path.addLine(to: CGPoint(x: 5, y: 14))

                // 双腿
                path.move(to: CGPoint(x: 12, y: 17))
                path.addLine(to: CGPoint(x: 8, y: 23))
                path.move(to: CGPoint(x: 12, y: 17))
                path.addLine(to: CGPoint(x: 16, y: 23))
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
        }
    }
}

// MARK: - House
// 三个错落脚印（house dance 以步伐为核心）
private struct HouseGlyph: View {
    let color: Color
    var body: some View {
        ZStack {
            // 左脚（后）
            Ellipse()
                .fill(color)
                .frame(width: 10, height: 6)
                .rotationEffect(.degrees(-30))
                .offset(x: -6, y: 5)

            // 右脚（中）
            Ellipse()
                .fill(color)
                .frame(width: 10, height: 6)
                .rotationEffect(.degrees(30))
                .offset(x: 1, y: 0)

            // 左脚（前）
            Ellipse()
                .fill(color)
                .frame(width: 10, height: 6)
                .rotationEffect(.degrees(-30))
                .offset(x: 6, y: -5)
        }
    }
}

// MARK: - Afro
// 大爆炸头剪影：上方大圆（afro）+ 下方脸部小圆（面部）
private struct AfroGlyph: View {
    let color: Color
    var body: some View {
        ZStack {
            // 脸（在下，会被爆炸头部分遮住）
            Ellipse()
                .fill(color.opacity(0.4))
                .frame(width: 9, height: 10)
                .offset(y: 5)

            // 爆炸头（大，覆盖脸部上半）
            Circle()
                .fill(color)
                .frame(width: 18, height: 18)
                .offset(y: -2)
        }
    }
}

// MARK: - Other
private struct OtherGlyph: View {
    let color: Color
    var body: some View {
        HStack(spacing: 3) {
            Circle().fill(color).frame(width: 4, height: 4)
            Circle().fill(color).frame(width: 4, height: 4)
            Circle().fill(color).frame(width: 4, height: 4)
        }
    }
}
