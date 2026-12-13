import SwiftUI

// MARK: - 主题

enum WorkbenchTheme: String, CaseIterable, Identifiable {
    case printer, forge, hamster, gears

    var id: String { rawValue }

    var title: String {
        switch self {
        case .printer: return "3D 打印机"
        case .forge: return "打铁铺"
        case .hamster: return "仓鼠跑轮"
        case .gears: return "齿轮流水线"
        }
    }

    var subtitle: String {
        switch self {
        case .printer: return "打印头左右扫，模型一层层长高"
        case .forge: return "机械臂敲铁砧，火花四溅"
        case .hamster: return "仓鼠在轮子里拼命跑"
        case .gears: return "齿轮咬合转，传送带送出成品"
        }
    }

    static func from(_ raw: String) -> WorkbenchTheme {
        WorkbenchTheme(rawValue: raw) ?? .printer
    }
}

// MARK: - 动画总入口

struct WorkbenchAnimation: View {
    var theme: WorkbenchTheme
    var busy: Bool
    var progress: Double = 0
    var scale: CGFloat = 1

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !busy)) { context in
            let t = busy ? context.date.timeIntervalSinceReferenceDate : 0
            Group {
                switch theme {
                case .printer:
                    PrinterScene(t: t, busy: busy, progress: progress)
                case .forge:
                    ForgeScene(t: t, busy: busy)
                case .hamster:
                    HamsterScene(t: t, busy: busy)
                case .gears:
                    GearScene(t: t, busy: busy)
                }
            }
            .scaleEffect(scale)
        }
    }
}

// MARK: - 1. 3D 打印机

private struct PrinterScene: View {
    var t: TimeInterval
    var busy: Bool
    var progress: Double

    private let frameColor = Color(hex: 0x3B4657)
    private let layerColor = Color(hex: 0x2BC0A0)

    private var sweep: CGFloat {
        guard busy else { return 0 }
        return CGFloat(sin(t * 2 * .pi / 1.6)) * 21
    }

    private var layers: Int {
        if busy { return max(2, min(6, Int(ceil(progress * 6)))) }
        return 2
    }

    var body: some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 3)
                .fill(frameColor)
                .frame(height: 7)

            HStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(frameColor)
                    .frame(width: 7)

                ZStack(alignment: .top) {
                    VStack(spacing: 2) {
                        Spacer(minLength: 0)
                        VStack(spacing: 2) {
                            ForEach(0..<layers, id: \.self) { index in
                                RoundedRectangle(cornerRadius: 1.5)
                                    .fill(layerColor.opacity(busy ? 0.95 : 0.3))
                                    .frame(width: 52, height: 5)
                            }
                        }
                        .padding(.bottom, 9)
                    }

                    RoundedRectangle(cornerRadius: 2)
                        .fill(layerColor)
                        .frame(width: 18, height: 12)
                        .overlay(
                            Rectangle()
                                .fill(layerColor.opacity(0.75))
                                .frame(width: 4, height: 4)
                                .offset(y: 7)
                        )
                        .offset(x: sweep, y: 4)
                        .shadow(color: layerColor.opacity(busy ? 0.35 : 0), radius: 3)
                }

                RoundedRectangle(cornerRadius: 2)
                    .fill(frameColor)
                    .frame(width: 7)
            }
            .frame(height: 79)

            RoundedRectangle(cornerRadius: 3)
                .fill(Color(hex: 0xC3CCDA))
                .frame(width: 112, height: 6)
        }
        .frame(width: 132, height: 92)
    }

    private var stackHeight: CGFloat { CGFloat(layers) * 7 }
}

// MARK: - 2. 打铁铺

private struct ForgeScene: View {
    var t: TimeInterval
    var busy: Bool

    private let armColor = Color(hex: 0x0D9C81)
    private let dark = Color(hex: 0x2A3341)

    private var cycle: Double {
        guard busy else { return 0 }
        return t.truncatingRemainder(dividingBy: 0.62) / 0.62
    }

    private var angle: Double {
        guard busy else { return 58 }
        let p = cycle
        if p < 0.38 { return 22 - 40 * (p / 0.38) }
        if p < 0.52 { return -18 }
        if p < 0.70 { return -18 + 42 * ((p - 0.52) / 0.18) }
        return 24 - 2 * ((p - 0.70) / 0.30)
    }

    private var sparkProgress: Double {
        guard busy else { return 1 }
        return min(1, cycle / 0.45)
    }

    var body: some View {
        ZStack {
            // 底座
            RoundedRectangle(cornerRadius: 2)
                .fill(Color(hex: 0xC3CCDA))
                .frame(width: 28, height: 7)
                .offset(y: 42)

            // 铁砧
            AnvilShape()
                .fill(
                    LinearGradient(colors: [Color(hex: 0x5A6678), Color(hex: 0x3E4857)],
                                   startPoint: .top, endPoint: .bottom)
                )
                .frame(width: 46, height: 17)
                .offset(y: 30)

            // 机械臂
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 5)
                    .fill(LinearGradient(colors: [armColor, Color(hex: 0x0A7C67)],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: 9, height: 46)
                RoundedRectangle(cornerRadius: 3)
                    .fill(dark)
                    .frame(width: 27, height: 11)
                    .offset(y: 4)
            }
            .rotationEffect(.degrees(angle), anchor: .top)
            .offset(x: 40, y: -32)

            // 火花
            ForEach(0..<4, id: \.self) { index in
                let dx = [-16.0, 13.0, -7.0, 21.0][index]
                let dy = [-22.0, -26.0, -30.0, -14.0][index]
                Circle()
                    .fill(Color(hex: 0xFFB020))
                    .frame(width: 3.2, height: 3.2)
                    .offset(x: dx * sparkProgress,
                            y: 18 + dy * sparkProgress)
                    .opacity(busy ? (1 - sparkProgress) : 0)
            }
        }
        .frame(width: 132, height: 92)
    }
}

private struct AnvilShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.move(to: CGPoint(x: w * 0.06, y: 0))
        path.addLine(to: CGPoint(x: w * 0.94, y: 0))
        path.addLine(to: CGPoint(x: w * 0.84, y: h * 0.62))
        path.addLine(to: CGPoint(x: w * 0.96, y: h * 0.62))
        path.addLine(to: CGPoint(x: w * 0.96, y: h))
        path.addLine(to: CGPoint(x: w * 0.04, y: h))
        path.addLine(to: CGPoint(x: w * 0.04, y: h * 0.62))
        path.addLine(to: CGPoint(x: w * 0.16, y: h * 0.62))
        path.closeSubpath()
        return path
    }
}

// MARK: - 3. 仓鼠跑轮

private struct HamsterScene: View {
    var t: TimeInterval
    var busy: Bool

    private let wheelColor = Color(hex: 0xC6D0DD)
    private let fur = Color(hex: 0xE8B77A)
    private let furLight = Color(hex: 0xEFC48F)

    private var rotation: Double {
        guard busy else { return 0 }
        return t.truncatingRemainder(dividingBy: 1.1) / 1.1 * 360
    }

    private var bob: CGFloat {
        guard busy else { return 0 }
        return CGFloat(sin(t * 2 * .pi / 0.42)) * 2
    }

    var body: some View {
        ZStack {
            // 轮子
            ZStack {
                Circle()
                    .stroke(wheelColor, lineWidth: 5)
                ForEach(0..<4, id: \.self) { index in
                    Rectangle()
                        .fill(wheelColor.opacity(0.7))
                        .frame(width: 2, height: 66)
                        .rotationEffect(.degrees(Double(index) * 45))
                }
            }
            .frame(width: 74, height: 74)
            .rotationEffect(.degrees(rotation))

            // 仓鼠
            ZStack {
                Ellipse()
                    .fill(fur)
                    .frame(width: 36, height: 24)
                    .offset(x: 0, y: 4)
                Circle()
                    .fill(furLight)
                    .frame(width: 22, height: 20)
                    .offset(x: -11, y: -6)
                Circle()
                    .fill(Color(hex: 0xD9A16A))
                    .frame(width: 9, height: 9)
                    .offset(x: -14, y: -14)
                Circle()
                    .fill(Color(hex: 0x3A2A18))
                    .frame(width: 3, height: 3)
                    .offset(x: -15, y: -6)
                Ellipse()
                    .fill(Color(hex: 0xD9A16A))
                    .frame(width: 8, height: 6)
                    .offset(x: 17, y: 6)
            }
            .offset(y: 14 + bob)
            .opacity(busy ? 1 : 0.6)

            // 地板
            RoundedRectangle(cornerRadius: 2)
                .fill(Color(hex: 0xDDE4EE))
                .frame(width: 96, height: 4)
                .offset(y: 42)
        }
        .frame(width: 132, height: 92)
    }
}

// MARK: - 4. 齿轮流水线

private struct GearScene: View {
    var t: TimeInterval
    var busy: Bool

    private let dark = Color(hex: 0x0D9C81)
    private let mid = Color(hex: 0x2BC0A0)
    private let light = Color(hex: 0x7FD9C4)

    private var beltPosition: CGFloat {
        guard busy else { return 0 }
        return CGFloat(t.truncatingRemainder(dividingBy: 3.2) / 3.2)
    }

    var body: some View {
        ZStack {
            GearView(teeth: 8, color: dark)
                .frame(width: 44, height: 44)
                .rotationEffect(.degrees(busy ? t * 150 : 0))
                .offset(x: -32, y: -24)

            GearView(teeth: 8, color: mid)
                .frame(width: 32, height: 32)
                .rotationEffect(.degrees(busy ? -t * 212 : 0))
                .offset(x: 4, y: -4)

            GearView(teeth: 8, color: light)
                .frame(width: 26, height: 26)
                .rotationEffect(.degrees(busy ? t * 300 : 0))
                .offset(x: 40, y: -30)

            // 传送带
            Capsule()
                .fill(Color(hex: 0xC6D0DD))
                .frame(width: 112, height: 4)
                .offset(y: 31)
            Circle().stroke(Color(hex: 0xC6D0DD), lineWidth: 2)
                .frame(width: 8, height: 8)
                .background(Circle().fill(Color.white))
                .offset(x: -56, y: 31)
            Circle().stroke(Color(hex: 0xC6D0DD), lineWidth: 2)
                .frame(width: 8, height: 8)
                .background(Circle().fill(Color.white))
                .offset(x: 56, y: 31)

            // 箱子
            if busy {
                ForEach(0..<3, id: \.self) { index in
                    let p = (beltPosition + Double(index) / 3.0).truncatingRemainder(dividingBy: 1)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(furColor)
                        .frame(width: 11, height: 9)
                        .offset(x: -52 + 104 * CGFloat(p), y: 21)
                        .opacity(p < 0.08 ? p / 0.08 : (p > 0.92 ? (1 - p) / 0.08 : 1))
                }
            } else {
                RoundedRectangle(cornerRadius: 2)
                    .fill(furColor)
                    .frame(width: 11, height: 9)
                    .offset(x: -40, y: 21)
                    .opacity(0.35)
            }
        }
        .frame(width: 132, height: 92)
    }

    private var furColor: Color { Color(hex: 0xE8B77A) }
}

private struct GearView: View {
    var teeth: Int
    var color: Color

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let toothLength = side * 0.20
            ZStack {
                ForEach(0..<teeth, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 1.2)
                        .fill(color)
                        .frame(width: side * 0.16, height: toothLength)
                        .offset(y: -(side / 2 - toothLength / 2))
                        .rotationEffect(.degrees(Double(index) / Double(teeth) * 360))
                }
                Circle()
                    .fill(color)
                    .frame(width: side * 0.82, height: side * 0.82)
                Circle()
                    .fill(Color.white.opacity(0.55))
                    .frame(width: side * 0.22, height: side * 0.22)
            }
            .frame(width: side, height: side)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
    }
}

// MARK: - 工作台卡片

struct WorkbenchCard: View {
    var theme: WorkbenchTheme
    var active: RunItem?
    var progress: RunProgress
    var repoCount: Int
    var lastRefresh: Date?

    private var busy: Bool { active != nil }

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            WorkbenchAnimation(theme: theme,
                               busy: busy,
                               progress: progress.percent,
                               scale: 0.92)
                .frame(width: 124, height: 88)

            VStack(alignment: .leading, spacing: 4) {
                if let item = active {
                    Text(item.repo)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Theme.text)
                        .lineLimit(1)

                    Text(stageText)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(item.run.isQueued ? Theme.orange : Theme.accent)
                        .lineLimit(1)

                    HStack(spacing: 5) {
                        Text("\(Int((progress.percent * 100).rounded()))%")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(Theme.text)
                        Text("· 已用 \(durationText(progress.elapsed))")
                            .font(.system(size: 10))
                            .foregroundColor(Theme.dim)
                    }

                    ProgressBar(percent: progress.percent,
                                color: item.run.isQueued ? Theme.orange : Theme.accent)
                        .padding(.top, 1)
                } else {
                    Text("现在没有构建在跑")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Theme.text)

                    Text("工作台在休息")
                        .font(.system(size: 11.5))
                        .foregroundColor(Theme.dim)

                    Text("\(repoCount) 个仓库盯着 · \(agoText(lastRefresh))更新")
                        .font(.system(size: 10))
                        .foregroundColor(Theme.dim)
                        .lineLimit(1)

                    ProgressBar(percent: 0, color: Theme.card2)
                        .padding(.top, 1)
                        .opacity(0)
                }
            }

            Spacer(minLength: 0)
        }
        .card(padding: 12)
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.accent.opacity(busy ? 0.25 : 0), lineWidth: 1)
        )
    }

    private var stageText: String {
        guard let item = active else { return "" }
        if item.run.isQueued {
            return "排队中 · 已等 \(durationText(progress.queueSeconds))"
        }
        return progress.stage
    }
}
