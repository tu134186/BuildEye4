import Foundation

/// 进度算法：
/// 1) workflow 自报（commit status，context=build/progress）优先，精确到文件
/// 2) 没有自报就用「已完成的步骤实际耗时 + 当前步骤已用时间」÷「历史各步骤平均耗时」
enum ProgressEngine {

    static func compute(item: RunItem,
                        jobs: [GHJob],
                        report: GHStatus?,
                        history: History,
                        now: Date = Date()) -> RunProgress {
        var progress = RunProgress()
        let run = item.run
        let workflow = workflowKey(run)

        // 排队
        if run.isQueued {
            progress.stage = "排队中，等 runner"
            progress.detail = "macOS runner 容量紧张时会等比较久"
            let since = run.createdAt ?? now
            progress.queueSeconds = max(0, now.timeIntervalSince(since))
            progress.elapsed = progress.queueSeconds
            return progress
        }

        // 找正在跑的 job（没有就取第一个）
        let job = jobs.first { $0.status == "in_progress" }
            ?? jobs.first { $0.status == "queued" }
            ?? jobs.first
        let steps = job?.steps ?? []

        // 步骤时间轴
        var infos: [StepInfo] = []
        var total = 0.0
        var done = 0.0
        var currentElapsed = 0.0
        var currentIndex = 0

        for (index, step) in steps.enumerated() {
            let name = step.name ?? "步骤 \(index + 1)"
            let typical = history.typical(repo: item.repo, workflow: workflow, step: name)
            let fallback = typical ?? defaultDuration(for: name)
            var duration = 0.0
            var status = step.status ?? "queued"

            if let start = step.startedAt {
                let end = step.completedAt ?? now
                duration = max(0, end.timeIntervalSince(start))
            }
            if status == "in_progress" {
                currentElapsed = duration
                currentIndex = index
            }
            if status == "completed" { done += duration }

            total += (status == "completed" ? max(duration, 0.5) : fallback)
            infos.append(StepInfo(index: index, name: name, status: status,
                                  duration: duration, typical: typical))
        }

        progress.steps = infos
        progress.stepIndex = infos.isEmpty ? 0 : min(currentIndex + 1, infos.count)
        progress.stepTotal = infos.count
        progress.elapsed = job?.startedAt.map { max(0, now.timeIntervalSince($0)) } ?? 0

        // 自报优先
        if let report = report, let desc = report.description, !desc.isEmpty,
           let parsed = parse(desc), parsed.percent >= 0 {
            progress.percent = min(0.999, max(0, parsed.percent / 100.0))
            progress.stage = parsed.stage.isEmpty ? currentStage(infos, index: currentIndex) : parsed.stage
            progress.detail = parsed.detail
            progress.measured = true
            progress.stuck = stuckLevel(elapsed: currentElapsed,
                                        typical: infos.isEmpty ? nil : infos[currentIndex].typical)
            progress.eta = progress.percent > 0.02
                ? progress.elapsed * (1 - progress.percent) / progress.percent
                : nil
            return progress
        }

        // 估算
        let safeTotal = max(total, 1)
        let raw = (done + min(currentElapsed, safeTotal)) / safeTotal
        progress.percent = steps.isEmpty ? 0 : min(0.99, max(0, raw))
        progress.stage = currentStage(infos, index: currentIndex)
        if let running = infos.first(where: { $0.isCurrent }) {
            progress.detail = "这一步已经跑了 \(durationCN(running.duration))"
        } else if job?.status == "queued" {
            progress.detail = "job 还没分配到 runner"
        }
        progress.stuck = stuckLevel(elapsed: currentElapsed,
                                    typical: infos.isEmpty ? nil : infos[currentIndex].typical)
        let remaining = safeTotal - done - currentElapsed
        progress.eta = steps.isEmpty ? nil : max(0, remaining)
        return progress
    }

    static func workflowKey(_ run: GHRun) -> String {
        if let path = run.path, !path.isEmpty { return path }
        return run.name ?? "workflow"
    }

    /// 完成的构建写进历史
    static func recordHistory(item: RunItem, jobs: [GHJob]) {
        guard item.run.status == "completed" else { return }
        let workflow = workflowKey(item.run)
        var steps: [(name: String, seconds: Double)] = []
        for job in jobs {
            for step in job.steps ?? [] {
                guard let name = step.name, let start = step.startedAt else { continue }
                let end = step.completedAt ?? start
                steps.append((name, end.timeIntervalSince(start)))
            }
        }
        History.shared.record(repo: item.repo, workflow: workflow, steps: steps)
    }

    // MARK: 辅助

    private static func currentStage(_ steps: [StepInfo], index: Int) -> String {
        if steps.isEmpty { return "等待 job 启动" }
        guard steps.indices.contains(index) else { return "进行中" }
        let step = steps[index]
        if step.isDone {
            return steps.last(where: { $0.isDone })?.name ?? "进行中"
        }
        return step.name
    }

    private static func defaultDuration(for step: String) -> Double {
        let lower = step.lowercased()
        if lower.contains("checkout") { return 8 }
        if lower.contains("set up job") { return 6 }
        if lower.contains("install") { return 90 }
        if lower.contains("compile") || lower.contains("build") { return 120 }
        if lower.contains("package") || lower.contains("deb") { return 100 }
        if lower.contains("upload") { return 25 }
        return 30
    }

    private static func stuckLevel(elapsed: Double, typical: Double?) -> StuckLevel {
        guard let typical = typical, typical > 15, elapsed > typical else { return .none }
        if elapsed > typical * 3 && elapsed - typical > 180 { return .stuck }
        if elapsed > typical * 1.8 { return .slow }
        return .none
    }

    /// 自报格式："62|打包 DEB|最后一行日志"
    private static func parse(_ text: String) -> (percent: Double, stage: String, detail: String)? {
        let parts = text.components(separatedBy: "|")
        guard parts.count >= 2, let percent = Double(parts[0].trimmingCharacters(in: .whitespaces)) else {
            return nil
        }
        let stage = parts[1].trimmingCharacters(in: .whitespaces)
        let detail = parts.count > 2 ? parts[2] : ""
        return (percent, stage, detail)
    }
}
