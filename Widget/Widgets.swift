import WidgetKit
import SwiftUI
import ActivityKit

@main
struct BuildEyeWidgets: WidgetBundle {
    var body: some Widget {
        BuildLiveActivity()
    }
}

@available(iOS 16.1, *)
struct BuildLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: BuildActivityAttributes.self) { context in
            HStack(spacing: 12) {
                PercentRing(percent: context.state.percent, size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.state.repo)
                        .font(.system(size: 13, weight: .bold))
                    Text(context.state.stage)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Text("\(Int(context.state.percent * 100))%")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }
            .padding(12)
            .activityBackgroundTint(Color.black.opacity(0.55))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    PercentRing(percent: context.state.percent, size: 34)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(context.state.repo)
                            .font(.system(size: 12, weight: .bold))
                            .lineLimit(1)
                        Text(context.state.stage)
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("\(Int(context.state.percent * 100))%")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 4) {
                        ProgressView(value: context.state.percent)
                            .tint(Color(hex: 0x2BE0B4))
                        HStack {
                            Text("第 \(max(1, context.state.stepIndex)) / \(max(1, context.state.stepTotal)) 步")
                            Spacer()
                            Text(timerText(context.state.startedAt))
                        }
                        .font(.system(size: 9))
                        .foregroundColor(.secondary)
                    }
                }
            } compactLeading: {
                Image(systemName: "hammer.fill")
                    .foregroundColor(Color(hex: 0x2BE0B4))
            } compactTrailing: {
                Text("\(Int(context.state.percent * 100))%")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            } minimal: {
                Text("\(Int(context.state.percent * 100))")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
            }
            .keylineTint(Color(hex: 0x2BE0B4))
        }
    }

    private func timerText(_ start: Date) -> String {
        let seconds = Int(Date().timeIntervalSince(start))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

struct PercentRing: View {
    var percent: Double
    var size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.14), lineWidth: 4)
            Circle()
                .trim(from: 0, to: max(0.02, min(1, percent)))
                .stroke(Color(hex: 0x2BE0B4), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(Int(percent * 100))")
                .font(.system(size: size * 0.28, weight: .bold, design: .rounded))
                .monospacedDigit()
        }
        .frame(width: size, height: size)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255.0,
                  green: Double((hex >> 8) & 0xFF) / 255.0,
                  blue: Double(hex & 0xFF) / 255.0,
                  opacity: 1)
    }
}
