import Foundation

#if canImport(ActivityKit)
import ActivityKit

@available(iOS 16.1, *)
final class LiveActivityManager {
    static let shared = LiveActivityManager()

    private var activity: Activity<BuildActivityAttributes>?
    private var lastPercent = -1.0

    func update(repo: String, stage: String, percent: Double,
                stepIndex: Int, stepTotal: Int, startedAt: Date) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        let state = BuildActivityAttributes.ContentState(
            repo: repo,
            stage: stage,
            percent: percent,
            stepIndex: stepIndex,
            stepTotal: stepTotal,
            startedAt: startedAt
        )

        if let current = activity {
            // 百分比变化 2% 以上才刷，省电
            guard abs(percent - lastPercent) > 0.02 else { return }
            lastPercent = percent
            Task { await current.update(using: state) }
        } else {
            lastPercent = percent
            activity = try? Activity.request(
                attributes: BuildActivityAttributes(title: "构建眼"),
                contentState: state,
                pushType: nil
            )
        }
    }

    func end() {
        guard let current = activity else { return }
        Task { await current.end(dismissalPolicy: .immediate) }
        activity = nil
        lastPercent = -1
    }
}
#endif
