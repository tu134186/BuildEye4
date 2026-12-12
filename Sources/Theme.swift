import SwiftUI
import UIKit

enum Theme {
    private static func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { trait in
            UIColor(rgb: trait.userInterfaceStyle == .dark ? dark : light)
        })
    }

    static let bg = dyn(0xF3F5FA, 0x080C11)
    static let card = dyn(0xFFFFFF, 0x111822)
    static let card2 = dyn(0xEDF1F7, 0x17202C)
    static let stroke = dyn(0xE6EBF3, 0x1E2A38)
    static let text = dyn(0x111823, 0xE9EEF5)
    static let sub = dyn(0x596474, 0x93A0B4)
    static let dim = dyn(0x8A94A4, 0x5A687C)
    static let accent = dyn(0x0D9C81, 0x2BE0B4)
    static let green = dyn(0x1E9654, 0x3DDC84)
    static let orange = dyn(0xC27600, 0xFFB020)
    static let red = dyn(0xD63A4D, 0xFF5C6C)
    static let blue = dyn(0x2E6CD6, 0x4C8DFF)
    static let purple = dyn(0x7C45CF, 0xB36BFF)
    static let onAccent = Color(hex: 0x062019)
    static let logBg = Color(hex: 0x0F1720)
    static let logText = Color(hex: 0xA9B7C6)
    static let logComment = Color(hex: 0x6B7A8D)
    static let logOk = Color(hex: 0x6FD3B6)
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255.0,
                  green: Double((hex >> 8) & 0xFF) / 255.0,
                  blue: Double(hex & 0xFF) / 255.0,
                  opacity: 1.0)
    }
}

extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(red: CGFloat((rgb >> 16) & 0xFF) / 255.0,
                  green: CGFloat((rgb >> 8) & 0xFF) / 255.0,
                  blue: CGFloat(rgb & 0xFF) / 255.0,
                  alpha: 1.0)
    }
}

enum Appearance: String, CaseIterable, Identifiable {
    case light, dark, system
    var id: String { rawValue }
    var title: String {
        switch self {
        case .light: return "浅色"
        case .dark: return "深色"
        case .system: return "跟随系统"
        }
    }
    var scheme: ColorScheme? {
        switch self {
        case .light: return .light
        case .dark: return .dark
        case .system: return nil
        }
    }
}

// MARK: - 卡片

struct CardBackground: ViewModifier {
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Theme.stroke, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.05), radius: 9, x: 0, y: 5)
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View {
        modifier(CardBackground(padding: padding))
    }
}

struct PulseDot: View {
    var color: Color = Theme.accent
    var size: CGFloat = 8
    @State private var dim = false
    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .opacity(dim ? 0.35 : 1)
            .animation(.easeInOut(duration: 0.85).repeatForever(autoreverses: true), value: dim)
            .onAppear { dim = true }
    }
}

// MARK: - 文本工具

func agoText(_ date: Date?) -> String {
    guard let date = date else { return "" }
    let seconds = Date().timeIntervalSince(date)
    if seconds < 60 { return "\(max(1, Int(seconds))) 秒前" }
    if seconds < 3600 { return "\(Int(seconds / 60)) 分钟前" }
    if seconds < 86400 { return "\(Int(seconds / 3600)) 小时前" }
    return "\(Int(seconds / 86400)) 天前"
}

func durationText(_ seconds: Double) -> String {
    if seconds <= 0 { return "0 秒" }
    let total = Int(seconds.rounded())
    let h = total / 3600
    let m = (total % 3600) / 60
    let s = total % 60
    if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
    return String(format: "%d:%02d", m, s)
}

func durationCN(_ seconds: Double) -> String {
    if seconds <= 0 { return "—" }
    let total = Int(seconds.rounded())
    if total < 60 { return "\(total) 秒" }
    let m = total / 60
    let s = total % 60
    if m < 60 { return s == 0 ? "\(m) 分" : "\(m) 分 \(s) 秒" }
    return "\(m / 60) 小时 \(m % 60) 分"
}

func bytesText(_ bytes: Int) -> String {
    if bytes < 1024 { return "\(bytes) B" }
    if bytes < 1024 * 1024 { return String(format: "%.1f KB", Double(bytes) / 1024) }
    if bytes < 1024 * 1024 * 1024 { return String(format: "%.1f MB", Double(bytes) / 1048576) }
    return String(format: "%.2f GB", Double(bytes) / 1073741824)
}

func statusColor(_ status: String?, _ conclusion: String?) -> Color {
    switch conclusion ?? "" {
    case "success": return Theme.green
    case "failure", "timed_out", "startup_failure": return Theme.red
    case "cancelled", "skipped": return Theme.dim
    default: break
    }
    switch status ?? "" {
    case "queued", "requested", "waiting", "pending": return Theme.orange
    case "in_progress": return Theme.accent
    default: return Theme.dim
    }
}

func statusTitle(_ status: String?, _ conclusion: String?) -> String {
    switch conclusion ?? "" {
    case "success": return "成功"
    case "failure": return "失败"
    case "cancelled": return "已取消"
    case "timed_out": return "超时"
    case "action_required": return "需要处理"
    case "skipped": return "跳过"
    default: break
    }
    switch status ?? "" {
    case "queued": return "排队中"
    case "in_progress": return "进行中"
    case "waiting": return "等待中"
    case "requested": return "已请求"
    default: return "空闲"
    }
}
