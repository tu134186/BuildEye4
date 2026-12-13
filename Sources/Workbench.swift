import SwiftUI

// MARK: - 主题

enum WorkbenchTheme: String, CaseIterable, Identifiable {
    case printer, forge, hamster, gears, reactor

    var id: String { rawValue }

    var title: String {
        switch self {
        case .printer: return "3D 打印机"
        case .forge: return "打铁铺"
        case .hamster: return "仓鼠跑轮"
        case .gears: return "齿轮流水线"
        case .reactor: return "能量核心"
        }
    }

    var subtitle: String {
        switch self {
        case .printer: return "打印头扫动 · 模型逐层生长"
        case .forge: return "机械臂锤击 · 火花四溅"
        case .hamster: return "轮子飞转 · 小家伙拼命跑"
        case .gears: return "齿轮咬合 · 成品送出"
        case .reactor: return "反应堆全功率运转"
        }
    }

    static func from(_ raw: String) -> WorkbenchTheme {
        WorkbenchTheme(rawValue: raw) ?? .printer
    }
}

// MARK: - 通用零件

/// 金属质感：中间亮、两边暗的竖向渐变，用来画立柱 / 横梁
private struct MetalBar: View {
    var width: CGFloat
    var height: CGFloat
    var corner: CGFloat = 4
    var vertical = true

    var body: some View {
        RoundedRectangle(cornerRadius: corner, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [Color(hex: 0x333C48), Color(hex: 0x7E8B9C),
                             Color(hex: 0x5A6675), Color(hex: 0x262D37)],
                    startPoint: vertical ? .leading : .top,
                    endPoint: vertical ? .trailing : .bottom
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(
                        LinearGradient(colors: [.white.opacity(0.28), .clear],
                                       startPoint: .top, endPoint: .center)
                    )
                    .padding(vertical ? 2 : 1.5)
            )
            .frame(width: width, height: height)
    }
}

/// 青绿塑料 / 金属，用于打印头、机械臂
private struct TealSolid: View {
    var width: CGFloat
    var height: CGFloat
    var corner: CGFloat = 5

    var body: some View {
        RoundedRectangle(cornerRadius: corner, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [Color(hex: 0x63EBCE), Color(hex: 0x17B898), Color(hex: 0x08715D)],
                    startPoint: .top, endPoint: .bottom
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(
                        LinearGradient(colors: [.white.opacity(0.45), .clear],
                                       startPoint: .top, endPoint: .center)
                    )
                    .padding(1.5)
            )
            .frame(width: width, height: height)
            .shadow(color: Color(hex: 0x075747).opacity(0.35), radius: 2, x: 0, y: 2)
    }
}

// MARK: - 动画总入口

struct WorkbenchAnimation: View {
    var theme: WorkbenchTheme
    var busy: Bool
    var progress: Double = 0
    var scale: CGFloat = 1

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: !busy)) { context in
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
                case .reactor:
                    ReactorScene(t: t, busy: busy)
                }
            }
            .scaleEffect(scale)
            .opacity(busy ? 1 : 0.55)
            .saturation(busy ? 1 : 0.55)
        }
    }
}

// MARK: - 1. 3D 打印机

private struct PrinterScene: View {
    var t: TimeInterval
    var busy: Bool
    var progress: Double

    private var sweep: CGFloat {
        guard busy else { return 0 }
        return CGFloat(sin(t * 2 * .pi / 1.6)) * 19
    }

    private var layers: Int {
        guard busy else { return 1 }
        return max(2, min(6, Int(ceil(progress * 6))))
    }

    var body: some View {
        ZStack {
            // 地面阴影
            Ellipse()
                .fill(Color.black.opacity(0.10))
                .frame(width: 126, height: 12)
                .blur(radius: 4)
                .offset(y: 40)

            VStack(spacing: 0) {
                // 顶部横梁
                MetalBar(width: 132, height: 13, corner: 4, vertical: false)
                    .offset(y: 1)

                ZStack(alignment: .top) {
                    HStack(alignment: .top, spacing: 0) {
                        MetalBar(width: 11, height: 92, corner: 3.5)
                        Spacer(minLength: 0)
                        MetalBar(width: 11, height: 92, corner: 3.5)
                    }
                }
                .frame(width: 132, height: 92)
            }
            .offset(y: -8)

            // 打印床
            ZStack {
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .fill(
                        LinearGradient(colors: [Color(hex: 0xD9E2EE), Color(hex: 0xAAB6C7)],
                                       startPoint: .top, endPoint: .bottom)
                    )
                    .frame(width: 112, height: 8)
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(Color.white.opacity(0.45))
                    .frame(width: 108, height: 2)
                    .offset(y: -2)
            }
            .offset(y: 34)

            // 打印出来的模型
            VStack(spacing: 2) {
                Spacer(minLength: 0)
                ForEach(0..<layers, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(
                            LinearGradient(colors: [Color(hex: 0x8CF2DC), Color(hex: 0x2CC3A2),
                                                    Color(hex: 0x0F8B73)],
                                           startPoint: .top, endPoint: .bottom)
                        )
                        .frame(width: 44 + CGFloat(index) * 2.2, height: 5)
                }
            }
            .frame(height: 40, alignment: .bottom)
            .offset(y: 37)

            // 打印头
            VStack(spacing: 0) {
                ZStack {
                    RoundedRectangle(cornerRadius: 2.5)
                        .fill(
                            LinearGradient(colors: [Color(hex: 0x5A6675), Color(hex: 0x2C343F)],
                                           startPoint: .top, endPoint: .bottom)
                        )
                        .frame(width: 18, height: 10)
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color.white.opacity(0.20))
                        .frame(width: 15, height: 2)
                        .offset(y: -2.5)
                }
                TealSolid(width: 24, height: 17, corner: 4.5)
                // 喷嘴
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addLine(to: CGPoint(x: 9, y: 0))
                    path.addLine(to: CGPoint(x: 6, y: 9))
                    path.addLine(to: CGPoint(x: 3, y: 9))
                    path.closeSubpath()
                }
                .fill(Color(hex: 0x075747))
                .frame(width: 9, height: 9)
                Circle()
                    .fill(
                        RadialGradient(colors: [Color.white, Color(hex: 0x63EBCE).opacity(0.7),
                                                .clear],
                                       center: .center, startRadius: 0, endRadius: 5)
                    )
                    .frame(width: 10, height: 10)
                    .blur(radius: 1)
            }
            .offset(x: sweep, y: -22)
        }
        .frame(width: 132, height: 96)
    }
}

// MARK: - 2. 打铁铺

private struct ForgeScene: View {
    var t: TimeInterval
    var busy: Bool

    private var cycle: Double {
        guard busy else { return 0 }
        return t.truncatingRemainder(dividingBy: 0.62) / 0.62
    }

    private var angle: Double {
        guard busy else { return 56 }
        let p = cycle
        if p < 0.38 { return 20 - 36 * (p / 0.38) }
        if p < 0.52 { return -16 }
        if p < 0.70 { return -16 + 39 * ((p - 0.52) / 0.18) }
        return 23
    }

    private var sparkProgress: Double {
        busy ? min(1, cycle / 0.45) : 1
    }

    var body: some View {
        ZStack {
            // 地面阴影
            Ellipse()
                .fill(Color.black.opacity(0.11))
                .frame(width: 104, height: 11)
                .blur(radius: 4)
                .offset(y: 40)

            // 木桩
            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                .fill(
                    LinearGradient(colors: [Color(hex: 0xB08A63), Color(hex: 0x7A5638)],
                                   startPoint: .top, endPoint: .bottom)
                )
                .frame(width: 28, height: 17)
                .overlay(
                    Rectangle()
                        .fill(Color(hex: 0xC79E75).opacity(0.8))
                        .frame(height: 3)
                        .offset(y: -7)
                )
                .offset(y: 38)

            // 铁砧
            AnvilShape()
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0xA6B2C4), Color(hex: 0x6C7A8D),
                                 Color(hex: 0x3C4655), Color(hex: 0x232A34)],
                        startPoint: .top, endPoint: .bottom
                    )
                )
                .frame(width: 84, height: 21)
                .overlay(
                    AnvilShape()
                        .fill(
                            LinearGradient(colors: [.white.opacity(0.30), .clear],
                                           startPoint: .top, endPoint: .center)
                        )
                        .padding(.horizontal, 3)
                )
                .offset(y: 22)

            // 机械臂 + 锤子
            ZStack(alignment: .bottom) {
                TealSolid(width: 11, height: 50, corner: 5.5)
                Circle()
                    .fill(
                        RadialGradient(colors: [Color(hex: 0x8AF0DB), Color(hex: 0x17B898),
                                                Color(hex: 0x07584A)],
                                       center: UnitPoint(x: 0.35, y: 0.3),
                                       startRadius: 1, endRadius: 9)
                    )
                    .frame(width: 17, height: 17)
                    .offset(y: -42)
                // 锤头
                ZStack {
                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                        .fill(
                            LinearGradient(colors: [Color(hex: 0x525E6E), Color(hex: 0x2C3541),
                                                    Color(hex: 0x161C24)],
                                           startPoint: .top, endPoint: .bottom)
                        )
                        .frame(width: 31, height: 12)
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color.white.opacity(0.25))
                        .frame(width: 27, height: 2)
                        .offset(y: -3)
                }
                .offset(y: 5)
            }
            .rotationEffect(.degrees(angle), anchor: .top)
            .offset(x: 40, y: -30)

            // 火花
            ForEach(0..<4, id: \.self) { index in
                let dx = [-15.0, 12.0, -6.0, 20.0][index]
                let dy = [-22.0, -26.0, -30.0, -14.0][index]
                Circle()
                    .fill(
                        RadialGradient(colors: [.white, Color(hex: 0xFFE9A8),
                                                Color(hex: 0xFFA928).opacity(0.85),
                                                Color(hex: 0xFF7A00).opacity(0)],
                                       center: .center, startRadius: 0, endRadius: 5)
                    )
                    .frame(width: 11, height: 11)
                    .offset(x: dx * sparkProgress,
                            y: 12 + dy * sparkProgress)
                    .opacity(busy ? (1 - sparkProgress) : 0)
            }
        }
        .frame(width: 132, height: 96)
    }
}

private struct AnvilShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.move(to: CGPoint(x: w * 0.08, y: 0))
        path.addLine(to: CGPoint(x: w * 0.92, y: 0))
        path.addLine(to: CGPoint(x: w * 0.83, y: h * 0.62))
        path.addLine(to: CGPoint(x: w * 0.95, y: h * 0.62))
        path.addLine(to: CGPoint(x: w * 0.95, y: h))
        path.addLine(to: CGPoint(x: w * 0.05, y: h))
        path.addLine(to: CGPoint(x: w * 0.05, y: h * 0.62))
        path.addLine(to: CGPoint(x: w * 0.17, y: h * 0.62))
        path.closeSubpath()
        return path
    }
}

// MARK: - 3. 仓鼠跑轮

private struct HamsterScene: View {
    var t: TimeInterval
    var busy: Bool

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
            Ellipse()
                .fill(Color.black.opacity(0.10))
                .frame(width: 100, height: 11)
                .blur(radius: 4)
                .offset(y: 37)

            // 底座
            RoundedRectangle(cornerRadius: 2.2, style: .continuous)
                .fill(
                    LinearGradient(colors: [Color(hex: 0xDEE7F2), Color(hex: 0xB4C1D2)],
                                   startPoint: .top, endPoint: .bottom)
                )
                .frame(width: 96, height: 5)
                .offset(y: 33)

            // 轮子
            ZStack {
                Circle()
                    .fill(Color(hex: 0xFDFEFF).opacity(busy ? 0.94 : 0.72))
                Circle()
                    .stroke(
                        AngularGradient(
                            colors: [Color(hex: 0xE8EEF7), Color(hex: 0xAEBACB),
                                     Color(hex: 0xDCE5F0), Color(hex: 0x8E9BAE),
                                     Color(hex: 0xE8EEF7)],
                            center: .center
                        ),
                        lineWidth: 7
                    )
                ForEach(0..<4, id: \.self) { index in
                    Rectangle()
                        .fill(Color(hex: 0xD8E1EC))
                        .frame(width: 1.6, height: 62)
                        .rotationEffect(.degrees(Double(index) * 45))
                }
                Circle()
                    .fill(Color(hex: 0xC3CEDA))
                    .frame(width: 8, height: 8)
            }
            .frame(width: 82, height: 82)
            .rotationEffect(.degrees(rotation))
            .shadow(color: Color.black.opacity(0.06), radius: 3, x: 0, y: 2)

            // 仓鼠
            ZStack {
                // 尾巴
                Ellipse()
                    .fill(Color(hex: 0xD19A60))
                    .frame(width: 12, height: 9)
                    .offset(x: 22, y: 4)
                // 身体
                Ellipse()
                    .fill(
                        RadialGradient(colors: [Color(hex: 0xFFE0B8), Color(hex: 0xEFC08A),
                                                Color(hex: 0xC68F52)],
                                       center: UnitPoint(x: 0.32, y: 0.25),
                                       startRadius: 2, endRadius: 26)
                    )
                    .frame(width: 44, height: 28)
                    .offset(x: 2, y: 4)
                    .shadow(color: Color.black.opacity(0.10), radius: 2, x: 0, y: 2)
                // 头
                Circle()
                    .fill(
                        RadialGradient(colors: [Color(hex: 0xFFF0D8), Color(hex: 0xF5CB99),
                                                Color(hex: 0xD3A067)],
                                       center: UnitPoint(x: 0.3, y: 0.22),
                                       startRadius: 1, endRadius: 16)
                    )
                    .frame(width: 26, height: 24)
                    .offset(x: -16, y: -6)
                // 耳朵
                Circle()
                    .fill(Color(hex: 0xD19A60))
                    .frame(width: 10, height: 10)
                    .offset(x: -23, y: -16)
                Circle()
                    .fill(Color(hex: 0xF0BFA0).opacity(0.85))
                    .frame(width: 5, height: 5)
                    .offset(x: -23, y: -16)
                // 眼睛
                Circle()
                    .fill(Color(hex: 0x2A1F13))
                    .frame(width: 4.4, height: 4.4)
                    .offset(x: -19, y: -4)
                Circle()
                    .fill(Color.white)
                    .frame(width: 1.8, height: 1.8)
                    .offset(x: -18, y: -5)
                // 腮红
                Ellipse()
                    .fill(Color(hex: 0xF2A88F).opacity(0.45))
                    .frame(width: 8, height: 6)
                    .offset(x: -26, y: 3)
            }
            .offset(y: 16 + bob)
        }
        .frame(width: 132, height: 96)
    }
}

// MARK: - 4. 齿轮流水线

private struct GearScene: View {
    var t: TimeInterval
    var busy: Bool

    private var beltProgress: CGFloat {
        guard busy else { return 0 }
        return CGFloat(t.truncatingRemainder(dividingBy: 3.2) / 3.2)
    }

    var body: some View {
        ZStack {
            Ellipse()
                .fill(Color.black.opacity(0.10))
                .frame(width: 130, height: 11)
                .blur(radius: 4)
                .offset(y: 40)

            // 大齿轮
            GearView(teeth: 8, innerRatio: 0.34)
                .frame(width: 52, height: 52)
                .rotationEffect(.degrees(busy ? t * 150 : 0))
                .offset(x: -30, y: -22)

            // 中齿轮
            GearView(teeth: 8, innerRatio: 0.32)
                .frame(width: 38, height: 38)
                .rotationEffect(.degrees(busy ? -t * 212 : 0))
                .offset(x: 12, y: 6)

            // 小齿轮
            GearView(teeth: 8, innerRatio: 0.30)
                .frame(width: 30, height: 30)
                .rotationEffect(.degrees(busy ? t * 300 : 0))
                .offset(x: 44, y: -32)

            // 传送带
            ZStack {
                Capsule()
                    .fill(
                        LinearGradient(colors: [Color(hex: 0xDEE7F2), Color(hex: 0xB4C1D2),
                                                Color(hex: 0x8794A6)],
                                       startPoint: .top, endPoint: .bottom)
                    )
                    .frame(width: 124, height: 7)
                Capsule()
                    .fill(Color.white.opacity(0.4))
                    .frame(width: 118, height: 1.8)
                    .offset(y: -2)
                HStack {
                    RollerView()
                    Spacer()
                    RollerView()
                }
                .frame(width: 132)
            }
            .offset(y: 28)

            // 箱子
            if busy {
                ForEach(0..<3, id: \.self) { index in
                    let p = (beltProgress + Double(index) / 3.0).truncatingRemainder(dividingBy: 1)
                    IsoBox()
                        .frame(width: 18, height: 17)
                        .offset(x: -50 + 100 * CGFloat(p), y: 12)
                        .opacity(p < 0.08 ? p / 0.08 : (p > 0.92 ? (1 - p) / 0.08 : 1))
                }
            } else {
                IsoBox()
                    .frame(width: 18, height: 17)
                    .offset(x: -34, y: 12)
            }
        }
        .frame(width: 132, height: 96)
    }
}

private struct RollerView: View {
    var body: some View {
        Circle()
            .fill(
                RadialGradient(colors: [Color(hex: 0xF4F8FD), Color(hex: 0xB9C5D4),
                                        Color(hex: 0x788596)],
                               center: UnitPoint(x: 0.35, y: 0.3),
                               startRadius: 1, endRadius: 8)
            )
            .frame(width: 14, height: 14)
    }
}

/// 立体小箱子：顶面 + 左面 + 右面
private struct IsoBox: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                Path { p in
                    p.move(to: CGPoint(x: w * 0.5, y: 0))
                    p.addLine(to: CGPoint(x: w, y: h * 0.28))
                    p.addLine(to: CGPoint(x: w * 0.5, y: h * 0.56))
                    p.addLine(to: CGPoint(x: 0, y: h * 0.28))
                    p.closeSubpath()
                }
                .fill(Color(hex: 0xF8D09A))
                Path { p in
                    p.move(to: CGPoint(x: 0, y: h * 0.28))
                    p.addLine(to: CGPoint(x: w * 0.5, y: h * 0.56))
                    p.addLine(to: CGPoint(x: w * 0.5, y: h))
                    p.addLine(to: CGPoint(x: 0, y: h * 0.72))
                    p.closeSubpath()
                }
                .fill(Color(hex: 0xD9A25E))
                Path { p in
                    p.move(to: CGPoint(x: w * 0.5, y: h * 0.56))
                    p.addLine(to: CGPoint(x: w, y: h * 0.28))
                    p.addLine(to: CGPoint(x: w, y: h * 0.72))
                    p.addLine(to: CGPoint(x: w * 0.5, y: h))
                    p.closeSubpath()
                }
                .fill(Color(hex: 0xBE8848))
            }
        }
    }
}

/// 带齿的齿轮，用径向渐变做金属质感
private struct GearView: View {
    var teeth: Int
    var innerRatio: CGFloat = 0.32

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let toothLength = side * 0.20
            let toothWidth = side * 0.16

            ZStack {
                ForEach(0..<teeth, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(
                            RadialGradient(colors: [Color(hex: 0x7FF0D6), Color(hex: 0x1FBB9B),
                                                    Color(hex: 0x075E4C)],
                                           center: UnitPoint(x: 0.34, y: 0.28),
                                           startRadius: 1, endRadius: side * 0.85)
                        )
                        .frame(width: toothWidth, height: toothLength)
                        .offset(y: -(side / 2 - toothLength / 2))
                        .rotationEffect(.degrees(Double(index) / Double(teeth) * 360))
                }

                Circle()
                    .fill(
                        RadialGradient(colors: [Color(hex: 0x7FF0D6), Color(hex: 0x1FBB9B),
                                                Color(hex: 0x075E4C)],
                                       center: UnitPoint(x: 0.34, y: 0.28),
                                       startRadius: 2, endRadius: side * 0.62)
                    )
                    .frame(width: side * 0.82, height: side * 0.82)
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(0.22), lineWidth: 1.2)
                            .padding(1)
                    )

                Circle()
                    .fill(Color(hex: 0x05453A))
                    .frame(width: side * innerRatio, height: side * innerRatio)
                    .overlay(
                        Circle().stroke(Color.black.opacity(0.25), lineWidth: 1.8)
                    )

                Circle()
                    .fill(Color.white.opacity(0.18))
                    .frame(width: side * 0.13, height: side * 0.13)
                    .offset(x: -side * 0.16, y: -side * 0.18)
                    .blur(radius: 1.4)
            }
            .frame(width: side, height: side)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
            .shadow(color: Color(hex: 0x075E4C).opacity(0.28), radius: 2, x: 0, y: 2)
        }
    }
}

// MARK: - 工作台卡片

struct WorkbenchCard: View {
    var theme: WorkbenchTheme
    var active: RunItem?
    var progress: RunProgress
    var repoCount: Int
    var successRate: Int
    var lastRun: RunItem?
    var lastRefresh: Date?

    @State private var demo = false

    private var busy: Bool { active != nil || demo }

    var body: some View {
        VStack(spacing: 9) {
            GeometryReader { geo in
                HStack(spacing: 11) {
                    // 动画区 —— 约占 2/3
                    ZStack {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(
                                RadialGradient(
                                    colors: [Color.white, Theme.card2.opacity(0.55)],
                                    center: UnitPoint(x: 0.5, y: 0.32),
                                    startRadius: 6, endRadius: 90
                                )
                            )
                        WorkbenchAnimation(theme: theme,
                                           busy: busy,
                                           progress: demo ? 0.62 : progress.percent,
                                           scale: min(1.05, (geo.size.width * 0.645) / 132))
                    }
                    .frame(width: geo.size.width * 0.645)

                    // 文字区 —— 约占 1/3
                    sideColumn
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(height: 142)

            ProgressBar(percent: barPercent,
                        color: active?.run.isQueued == true ? Theme.orange : Theme.accent)

            bottomStrip
        }
        .card(padding: 12)
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.accent.opacity(busy ? 0.22 : 0), lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            guard !demo else { return }
            demo = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) { demo = false }
        }
    }

    private var barPercent: Double {
        if demo { return 0.62 }
        return active == nil ? 0 : progress.percent
    }

    // MARK: 右侧文字

    private var sideColumn: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let item = active {
                Text(item.repo)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                if let branch = item.run.headBranch, !branch.isEmpty {
                    Text("⑂ \(branch)")
                        .font(.system(size: 9.5))
                        .foregroundColor(Theme.dim)
                        .lineLimit(1)
                        .padding(.top, 1)
                }

                HStack(alignment: .lastTextBaseline, spacing: 1) {
                    Text("\(Int((progress.percent * 100).rounded()))")
                        .font(.system(size: 31, weight: .bold, design: .rounded))
                        .foregroundColor(Theme.text)
                        .monospacedDigit()
                    Text("%")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(Theme.dim)
                }
                .padding(.top, 4)

                Text(stageText)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(item.run.isQueued ? Theme.orange : Theme.accent)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 1)

                Spacer(minLength: 0)

                HStack(spacing: 4) {
                    if progress.stuck == .stuck {
                        TagChip(text: "卡住", color: Theme.red)
                    } else if progress.stuck == .slow {
                        TagChip(text: "偏慢", color: Theme.orange)
                    }
                    if progress.measured {
                        TagChip(text: "精确", color: Theme.green)
                    }
                }
            } else {
                Text("现在没有\n构建在跑")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text("工作台在休息")
                    .font(.system(size: 10.5))
                    .foregroundColor(Theme.dim)
                    .padding(.top, 3)

                Spacer(minLength: 0)

                Text(demo ? "演示中…" : "点一下看它干活 ›")
                    .font(.system(size: 10))
                    .foregroundColor(Theme.accent.opacity(0.9))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(height: 142, alignment: .top)
    }

    // MARK: 底部四格

    private var bottomStrip: some View {
        HStack(spacing: 0) {
            if let item = active {
                stat("步骤", progress.stepTotal > 0 ? "\(max(1, progress.stepIndex))/\(progress.stepTotal)" : "—")
                statDivider
                stat("已用", durationText(progress.elapsed))
                statDivider
                stat("预计还要", progress.eta.map { durationText($0) } ?? "—")
                statDivider
                stat("盯着", "\(repoCount) 个")
            } else {
                stat("仓库", "\(repoCount) 个")
                statDivider
                stat("7 天成功率", "\(successRate)%")
                statDivider
                stat("上次耗时", lastRun.map { durationCN(runDuration($0)) } ?? "—")
                statDivider
                stat("上次检查", agoText(lastRefresh))
            }
        }
        .padding(.top, 8)
        .overlay(
            Rectangle()
                .fill(Theme.stroke)
                .frame(height: 1)
                .padding(.top, -1),
            alignment: .top
        )
    }

    private var statDivider: some View {
        Rectangle()
            .fill(Theme.stroke)
            .frame(width: 1, height: 20)
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(Theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            Text(title)
                .font(.system(size: 8))
                .foregroundColor(Theme.dim)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }

    private var stageText: String {
        guard let item = active else { return "" }
        if item.run.isQueued {
            return "排队中 · 已等 \(durationText(progress.queueSeconds))"
        }
        return progress.stage
    }
}

// MARK: - 5. 能量核心（浅色版，跟卡片白底协调）

private struct ReactorScene: View {
    var t: TimeInterval
    var busy: Bool

    private let glow = Color(hex: 0x0D9C81)
    private let glowLight = Color(hex: 0x63EBCE)

    private var pulse: CGFloat {
        guard busy else { return 0.94 }
        return 1 + CGFloat(sin(t * 2 * .pi / 1.5)) * 0.05
    }

    var body: some View {
        ZStack {
            // 浅色舱体
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    RadialGradient(colors: [Color(hex: 0xFDFEFF), Color(hex: 0xE8F1F6)],
                                   center: .center, startRadius: 6, endRadius: 76)
                )

            // 极淡的科技网格
            GeometryReader { geo in
                Path { path in
                    let w = geo.size.width
                    let h = geo.size.height
                    for i in 1..<4 {
                        let y = h * CGFloat(i) / 4
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: w, y: y))
                    }
                    for i in 1..<5 {
                        let x = w * CGFloat(i) / 5
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x, y: h))
                    }
                }
                .stroke(glow.opacity(0.10), lineWidth: 0.6)
            }

            // 光晕
            Circle()
                .fill(
                    RadialGradient(colors: [glowLight.opacity(0.55), glowLight.opacity(0)],
                                   center: .center, startRadius: 2, endRadius: 52)
                )
                .frame(width: 100, height: 100)
                .scaleEffect(pulse)

            // 三圈旋转环
            Circle()
                .stroke(glow.opacity(0.40),
                        style: StrokeStyle(lineWidth: 1.2, dash: [7, 5]))
                .frame(width: 82, height: 82)
                .rotationEffect(.degrees(busy ? t * 40 : 0))
            Circle()
                .stroke(glow.opacity(0.55),
                        style: StrokeStyle(lineWidth: 1.6, dash: [2, 4]))
                .frame(width: 64, height: 64)
                .rotationEffect(.degrees(busy ? -t * 65 : 0))
            Circle()
                .stroke(glow.opacity(0.28),
                        style: StrokeStyle(lineWidth: 1, dash: [5, 7]))
                .frame(width: 48, height: 48)
                .rotationEffect(.degrees(busy ? t * 95 : 0))

            // 核心
            Circle()
                .fill(
                    RadialGradient(colors: [.white, Color(hex: 0xCFFCF0),
                                            glowLight.opacity(0.9), glow.opacity(0.15)],
                                   center: .center, startRadius: 1, endRadius: 22)
                )
                .frame(width: 44, height: 44)
                .scaleEffect(pulse)
                .shadow(color: glow.opacity(0.35), radius: 6)
            Circle()
                .fill(Color.white)
                .frame(width: 13, height: 13)
                .shadow(color: glowLight.opacity(0.8), radius: 4)

            // 轨道粒子
            OrbitDot(radius: 41, angle: busy ? t * 70 : 0, size: 4, color: glow)
            OrbitDot(radius: 41, angle: busy ? t * 70 + 180 : 180, size: 3, color: glowLight)
            OrbitDot(radius: 33, angle: busy ? -t * 110 : 0, size: 2.6, color: glow.opacity(0.7))

            // 底座
            Ellipse()
                .fill(
                    LinearGradient(colors: [Color(hex: 0xDDE7F2), Color(hex: 0xB9C6D6)],
                                   startPoint: .top, endPoint: .bottom)
                )
                .frame(width: 96, height: 14)
                .offset(y: 40)
            Ellipse()
                .stroke(glow.opacity(0.28), lineWidth: 1)
                .frame(width: 76, height: 10)
                .offset(y: 40)
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .frame(width: 132, height: 96)
    }
}

private struct OrbitDot: View {
    var radius: CGFloat
    var angle: Double
    var size: CGFloat
    var color: Color

    var body: some View {
        let radians = angle * .pi / 180
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .offset(x: CGFloat(cos(radians)) * radius,
                    y: CGFloat(sin(radians)) * radius)
    }
}
