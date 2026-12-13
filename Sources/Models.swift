import Foundation

// MARK: - GitHub 模型

struct GHUser: Codable {
    var login: String?
    var name: String?
}

struct GHRepo: Codable, Identifiable {
    var id: Int64
    var fullName: String
    var name: String
    var isPrivate: Bool?
    var archived: Bool?
    var pushedAt: Date?
    var updatedAt: Date?
    var defaultBranch: String?
}

struct GHRun: Codable, Identifiable {
    var id: Int64
    var name: String?
    var displayTitle: String?
    var headBranch: String?
    var headSha: String?
    var status: String?
    var conclusion: String?
    var createdAt: Date?
    var updatedAt: Date?
    var runStartedAt: Date?
    var htmlUrl: String?
    var path: String?
    var event: String?
    var workflowId: Int64?

    var isActive: Bool {
        status == "queued" || status == "in_progress" || status == "waiting" || status == "requested" || status == "pending"
    }
    var isQueued: Bool {
        status == "queued" || status == "waiting" || status == "requested" || status == "pending"
    }
}

struct GHWorkflowList: Codable {
    var totalCount: Int?
}

struct GHRunList: Codable {
    var workflowRuns: [GHRun]?
}

struct GHStep: Codable {
    var name: String?
    var status: String?
    var conclusion: String?
    var number: Int?
    var startedAt: Date?
    var completedAt: Date?
}

struct GHJob: Codable, Identifiable {
    var id: Int64
    var name: String?
    var status: String?
    var conclusion: String?
    var startedAt: Date?
    var completedAt: Date?
    var steps: [GHStep]?
    var htmlUrl: String?
}

struct GHJobList: Codable {
    var jobs: [GHJob]?
}

struct GHArtifact: Codable, Identifiable {
    var id: Int64
    var name: String
    var sizeInBytes: Int
    var expired: Bool?
    var createdAt: Date?
}

struct GHArtifactList: Codable {
    var artifacts: [GHArtifact]?
}

struct GHStatus: Codable {
    var context: String?
    var state: String?
    var description: String?
    var createdAt: Date?
}

struct GHCombinedStatus: Codable {
    var state: String?
    var statuses: [GHStatus]?
}

// MARK: - App 内模型

struct RunItem: Identifiable, Equatable, Codable {
    var repo: String
    var run: GHRun

    var id: String { "\(repo)#\(run.id)" }
    var title: String {
        let display = run.displayTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !display.isEmpty { return display }
        let name = run.name ?? ""
        return name.isEmpty ? "构建 #\(run.id)" : name
    }

    static func == (lhs: RunItem, rhs: RunItem) -> Bool {
        lhs.id == rhs.id && lhs.run.updatedAt == rhs.run.updatedAt
    }
}

enum StuckLevel: Int {
    case none = 0
    case slow = 1
    case stuck = 2
}

struct RunProgress {
    var percent: Double = 0          // 0...1
    var stage: String = "准备中"
    var detail: String = ""          // 最后一行日志 / 说明
    var stepIndex: Int = 0           // 第几步（1 起）
    var stepTotal: Int = 0
    var eta: Double?                 // 预计剩余秒
    var elapsed: Double = 0
    var stuck: StuckLevel = .none
    var measured: Bool = false       // 是否来自 workflow 自报
    var queueSeconds: Double = 0
    var steps: [StepInfo] = []
}

struct StepInfo: Identifiable {
    var id: Int { index }
    var index: Int                   // 0 起
    var name: String
    var status: String               // completed / in_progress / queued
    var duration: Double             // 实际或已用
    var typical: Double?             // 历史平均
    var isCurrent: Bool { status == "in_progress" }
    var isDone: Bool { status == "completed" }
}


// MARK: - API 额度

struct GHRateLimit: Codable {
    var resources: Resources?

    struct Resources: Codable {
        var core: Info?
    }

    struct Info: Codable {
        var limit: Int?
        var remaining: Int?
    }
}
