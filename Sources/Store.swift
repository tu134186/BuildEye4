import Foundation
import Combine
import UserNotifications
import WidgetKit

struct RepoWatch: Codable, Identifiable, Equatable {
    var fullName: String
    var hasWorkflow: Bool
    var hidden: Bool = false
    var lastActivity: Date?

    var id: String { fullName }
    var short: String { fullName.components(separatedBy: "/").last ?? fullName }
}

final class Store: ObservableObject {
    @Published var items: [RunItem] = []
    @Published var active: [RunItem] = []
    @Published var progress: [String: RunProgress] = [:]
    @Published var repos: [RepoWatch] = []
    @Published var login: String = ""
    @Published var scopes: String = ""
    @Published var errorText: String?
    @Published var lastRefresh: Date?
    @Published var discovering = false
    @Published var loading = false
    @Published var isForeground = true
    @Published var apiLimit = 0
    @Published var apiRemaining = -1
    @Published var hasToken = false
    @Published var tab = 0

    private var timer: Timer?
    private var nextPoll: [String: Date] = [:]
    private var jobCache: [String: [GHJob]] = [:]
    private var reportCache: [String: GHStatus] = [:]
    private var reportFetchedAt: [String: Date] = [:]
    private var seen: [String: String] = [:]
    private var alertedStuck: Set<String> = []
    private var alertedQueue: Set<String> = []
    private var polling = false
    private var recordedRuns: Set<String> = []
    private var lastDiscover = Date.distantPast
    private var lastRateCheck = Date.distantPast
    private let kRepos = "be4_repos"
    private let kItems = "be4_last_items"

    init() {
        if let list = UserDefaults.standard.stringArray(forKey: "be4_recorded") {
            recordedRuns = Set(list)
        }
        hasToken = API.shared.token != nil
        loadRepos()
        loadItems()
        refreshTokenState()
    }

    // MARK: - 启动

    func bootstrap() {
        hasToken = API.shared.token != nil
        restartTimer()
        if hasToken {
            Task {
                await validateToken(silent: true)
                await discover(force: true)
            }
        }
    }

    /// 打开 App / 切回总览时立刻把所有仓库查一遍，不用等下一个周期
    func burstRefresh() {
        guard hasToken else { return }
        nextPoll.removeAll()
        tick()
    }

    func restartTimer() {
        timer?.invalidate()
        let t = Timer(timeInterval: 5, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func tick() {
        guard hasToken, !polling else { return }
        let now = Date()
        let due = repos.filter { !$0.hidden && (nextPoll[$0.fullName] ?? .distantPast) <= now }
        if due.isEmpty { return }
        polling = true
        Task {
            await poll(repos: due)
            await MainActor.run { self.polling = false }
        }
    }

    // MARK: - Token

    func refreshTokenState() {
        hasToken = API.shared.token != nil
    }

    func validateToken(silent: Bool = false) async {
        guard API.shared.token != nil else { return }
        do {
            let result = try await API.shared.meWithScopes()
            await MainActor.run {
                self.login = result.login
                self.scopes = result.scopes
                self.hasToken = true
            }
        } catch {
            if !silent {
                await MainActor.run { self.errorText = self.message(of: error) }
            }
        }
    }

    func saveToken(_ token: String) async {
        API.shared.saveToken(token)
        await MainActor.run {
            self.hasToken = API.shared.token != nil
            self.errorText = nil
        }
        await validateToken()
        await discover(force: true)
        await poll(repos: repos.filter { !$0.hidden })
    }

    // MARK: - 发现仓库

    func discover(force: Bool = false) async {
        guard API.shared.token != nil else { return }
        if !force && Date().timeIntervalSince(lastDiscover) < 300 { return }
        lastDiscover = Date()
        await MainActor.run { self.discovering = true }

        do {
            let list = try await API.shared.userRepos()
            let cutoff = Date().addingTimeInterval(-120 * 86400)
            let recent = list
                .filter { ($0.pushedAt ?? $0.updatedAt ?? .distantPast) > cutoff }
                .prefix(40)

            let known = await MainActor.run { Dictionary(uniqueKeysWithValues: self.repos.map { ($0.fullName, $0) }) }
            var result: [RepoWatch] = []

            try await withThrowingTaskGroup(of: RepoWatch.self) { group in
                var index = 0
                for repo in recent {
                    if let existing = known[repo.fullName] {
                        result.append(existing)
                        continue
                    }
                    group.addTask {
                        let count = (try? await API.shared.workflowCount(repo: repo.fullName)) ?? 0
                        let hasWorkflow = count > 0
                        return RepoWatch(fullName: repo.fullName, hasWorkflow: hasWorkflow)
                    }
                    index += 1
                    if index % 6 == 0 {
                        if let done = try await group.next() { result.append(done) }
                    }
                }
                for try await done in group { result.append(done) }
            }

            // 被隐藏的保留，但不再出现在新列表里的旧仓库要留着
            for old in await MainActor.run(body: { self.repos }) where !result.contains(where: { $0.fullName == old.fullName }) {
                result.append(old)
            }
            result.sort { ($0.lastActivity ?? .distantPast) > ($1.lastActivity ?? .distantPast) }

            await MainActor.run {
                self.repos = result.filter { repo in
                    repo.hasWorkflow || self.items.contains(where: { $0.repo == repo.fullName })
                }
                self.saveRepos()
                self.discovering = false
            }
            await poll(repos: repos.filter { !$0.hidden && $0.hasWorkflow })
        } catch {
            await MainActor.run {
                self.discovering = false
                self.errorText = self.message(of: error)
            }
        }
    }

    // MARK: - 轮询

    private func poll(repos targets: [RepoWatch]) async {
        guard !targets.isEmpty else { return }
        await MainActor.run { self.loading = true }
        var fetched: [(String, [GHRun])] = []

        await withTaskGroup(of: (String, [GHRun]?).self) { group in
            for repo in targets {
                group.addTask {
                    let runs = try? await API.shared.runs(repo: repo.fullName, perPage: 6)
                    return (repo.fullName, runs)
                }
            }
            for await (name, runs) in group {
                if let runs = runs { fetched.append((name, runs)) }
            }
        }

        // 合并
        var merged = await MainActor.run { self.items }
        var activity: [String: Date] = [:]
        for (repo, runs) in fetched {
            merged.removeAll { $0.repo == repo }
            merged.append(contentsOf: runs.map { RunItem(repo: repo, run: $0) })
            if let newest = runs.first?.updatedAt { activity[repo] = newest }
        }
        // 按 id 去重（防止同一构建在不同轮询里被加两次）
        var seenIDs = Set<String>()
        merged = merged.filter { seenIDs.insert($0.id).inserted }
        merged.sort { ($0.run.createdAt ?? .distantPast) > ($1.run.createdAt ?? .distantPast) }
        if merged.count > 120 { merged = Array(merged.prefix(120)) }

        var activeSeen = Set<String>()
        let activeItems = merged.filter { $0.run.isActive && activeSeen.insert($0.id).inserted }
        let now = Date()

        // 拉 jobs + 自报进度
        var jobsByRun: [String: [GHJob]] = [:]
        var reports: [String: GHStatus] = [:]
        await withTaskGroup(of: (String, [GHJob]?, GHStatus?).self) { group in
            for item in activeItems {
                group.addTask {
                    async let jobsTask = try? API.shared.jobs(repo: item.repo, runID: item.run.id)
                    var report: GHStatus?
                    if let sha = item.run.headSha, !sha.isEmpty {
                        report = try? await API.shared.selfReported(repo: item.repo, ref: sha)
                    }
                    return (item.id, await jobsTask, report)
                }
            }
            for await (id, jobs, report) in group {
                if let jobs = jobs { jobsByRun[id] = jobs }
                if let report = report { reports[id] = report }
            }
        }

        // 计算进度
        var newProgress: [String: RunProgress] = [:]
        for item in activeItems {
            let jobs = jobsByRun[item.id] ?? []
            let report = reports[item.id]
            newProgress[item.id] = ProgressEngine.compute(item: item, jobs: jobs,
                                                          report: report, history: History.shared,
                                                          now: now)
            // 完成的构建顺手记历史
            if item.run.status == "completed" {
                ProgressEngine.recordHistory(item: item, jobs: jobs)
            }
        }
        jobCache = jobsByRun
        reportCache = reports

        // 完成的构建：补一次 jobs，把每步耗时写进历史（每个 run 只记一次）
        let pending = merged.filter {
            $0.run.status == "completed"
                && !recordedRuns.contains($0.id)
                && now.timeIntervalSince($0.run.updatedAt ?? .distantPast) < 1800
        }.prefix(2)
        for item in pending {
            if let jobs = try? await API.shared.jobs(repo: item.repo, runID: item.run.id) {
                ProgressEngine.recordHistory(item: item, jobs: jobs)
                recordedRuns.insert(item.id)
            }
        }
        if recordedRuns.count > 300 {
            recordedRuns = Set(recordedRuns.suffix(200))
        }
        UserDefaults.standard.set(Array(recordedRuns), forKey: "be4_recorded")

        // 轮询节奏（ETag 304 不耗额度，但省电）：
        // 有构建在跑 6 秒；用户正看着总览时，7 天内活跃的仓库 20 秒；其余 60 秒
        let watching = await MainActor.run { self.isForeground && self.tab == 0 }
        var next = await MainActor.run { self.nextPoll }
        for repo in targets {
            let isBusy = activeItems.contains { $0.repo == repo.fullName }
            let last = activity[repo.fullName] ?? repo.lastActivity ?? .distantPast
            let isRecent = now.timeIntervalSince(last) < 7 * 86400
            let idleInterval: TimeInterval = (watching && isRecent) ? 20 : 60
            next[repo.fullName] = now.addingTimeInterval(isBusy ? 6 : idleInterval)
        }

        await MainActor.run {
            self.items = merged
            self.active = activeItems
            self.progress = newProgress
            self.nextPoll = next
            self.lastRefresh = now
            self.loading = false
            self.errorText = nil
            self.updateRepoActivity(activity)
            self.persistItems()
            self.handleTransitions(merged)
            self.checkStuck(newProgress)
            self.updateLiveActivity(activeItems, progress: newProgress)
        }

        if Date().timeIntervalSince(lastRateCheck) > 120 {
            lastRateCheck = Date()
            if let rate = try? await API.shared.rateLimit() {
                await MainActor.run {
                    self.apiLimit = rate.limit
                    self.apiRemaining = rate.remaining
                }
            }
        }
    }

    // MARK: - 状态变化提醒

    private func handleTransitions(_ list: [RunItem]) {
        for item in list {
            let value = "\(item.run.status ?? "")|\(item.run.conclusion ?? "")"
            guard let old = seen[item.id] else {
                seen[item.id] = value
                continue
            }
            if old != value, item.run.status == "completed" {
                let ok = item.run.conclusion == "success"
                let start = item.run.runStartedAt ?? item.run.createdAt ?? Date()
                let used = (item.run.updatedAt ?? Date()).timeIntervalSince(start)
                notify(title: "\(item.repo) \(ok ? "构建成功" : "构建失败")",
                       body: "\(item.title) · \(durationCN(used))")
                if ok == false {
                    Bark.send(title: "❌ \(item.repo) 构建失败", body: item.title)
                } else {
                    Bark.send(title: "✅ \(item.repo) 构建成功", body: item.title)
                }
            }
            seen[item.id] = value
        }
    }

    private func checkStuck(_ progress: [String: RunProgress]) {
        for item in active {
            guard let p = progress[item.id] else { continue }
            let key = "\(item.id)#\(p.stepIndex)"
            if p.stuck == .stuck, !alertedStuck.contains(key) {
                alertedStuck.insert(key)
                notify(title: "⚠️ \(item.repo) 可能卡住了",
                       body: "\(p.stage) 已经跑了 \(durationCN(p.elapsed))")
                Bark.send(title: "⚠️ \(item.repo) 可能卡住", body: "\(p.stage) · \(durationCN(p.elapsed))")
            }
            if p.queueSeconds > 600, !alertedQueue.contains(item.id) {
                alertedQueue.insert(item.id)
                notify(title: "\(item.repo) 还在排队",
                       body: "已经等了 \(durationCN(p.queueSeconds))，runner 容量紧张")
            }
        }
    }

    private func notify(title: String, body: String) {
        guard UserDefaults.standard.object(forKey: "be4_notify") as? Bool ?? true else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString,
                                            content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }

    // MARK: - 灵动岛

    private func updateLiveActivity(_ active: [RunItem], progress: [String: RunProgress]) {
        guard #available(iOS 16.1, *) else { return }
        guard UserDefaults.standard.object(forKey: "be4_live") as? Bool ?? true else {
            LiveActivityManager.shared.end()
            return
        }
        guard let first = active.first, let p = progress[first.id] else {
            LiveActivityManager.shared.end()
            return
        }
        LiveActivityManager.shared.update(repo: first.repo,
                                          stage: p.stage,
                                          percent: p.percent,
                                          stepIndex: p.stepIndex,
                                          stepTotal: p.stepTotal,
                                          startedAt: first.run.runStartedAt ?? Date())
    }

    // MARK: - 详情数据

    func jobs(for item: RunItem) -> [GHJob] {
        jobCache[item.id] ?? []
    }

    func loadJobs(for item: RunItem) async -> [GHJob] {
        do {
            let jobs = try await API.shared.jobs(repo: item.repo, runID: item.run.id)
            await MainActor.run { self.jobCache[item.id] = jobs }
            if item.run.status == "completed" {
                ProgressEngine.recordHistory(item: item, jobs: jobs)
            }
            return jobs
        } catch {
            return jobCache[item.id] ?? []
        }
    }

    // MARK: - 持久化

    private func updateRepoActivity(_ activity: [String: Date]) {
        for index in repos.indices {
            if let date = activity[repos[index].fullName] {
                repos[index].lastActivity = date
            }
        }
        saveRepos()
    }

    private func saveRepos() {
        if let data = try? JSONEncoder().encode(repos) {
            UserDefaults.standard.set(data, forKey: kRepos)
        }
    }

    private func loadRepos() {
        guard let data = UserDefaults.standard.data(forKey: kRepos),
              let list = try? JSONDecoder().decode([RepoWatch].self, from: data) else { return }
        repos = list
    }

    private func persistItems() {
        let recent = Array(items.prefix(30))
        if let data = try? JSONEncoder().encode(recent) {
            UserDefaults.standard.set(data, forKey: kItems)
        }
    }

    private func loadItems() {
        guard let data = UserDefaults.standard.data(forKey: kItems),
              let list = try? JSONDecoder().decode([RunItem].self, from: data) else { return }
        items = list
        active = list.filter { $0.run.isActive }
    }

    func setHidden(_ repo: RepoWatch, hidden: Bool) {
        guard let index = repos.firstIndex(where: { $0.fullName == repo.fullName }) else { return }
        repos[index].hidden = hidden
        saveRepos()
        if !hidden {
            nextPoll[repo.fullName] = .distantPast
            tick()
        }
    }

    func message(of error: Error) -> String {
        if let api = error as? APIError { return api.errorDescription ?? "未知错误" }
        return error.localizedDescription
    }
}
