import Foundation
import ActivityKit

@available(iOS 16.1, *)
public struct BuildActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var repo: String
        public var stage: String
        public var percent: Double
        public var stepIndex: Int
        public var stepTotal: Int
        public var startedAt: Date

        public init(repo: String, stage: String, percent: Double,
                    stepIndex: Int, stepTotal: Int, startedAt: Date) {
            self.repo = repo
            self.stage = stage
            self.percent = percent
            self.stepIndex = stepIndex
            self.stepTotal = stepTotal
            self.startedAt = startedAt
        }
    }

    public var title: String

    public init(title: String) {
        self.title = title
    }
}
