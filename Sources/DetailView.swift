import SwiftUI
import UIKit

struct DetailView: View {
    var item: RunItem
    @EnvironmentObject var store: Store

    @State private var jobs: [GHJob] = []
    @State private var artifacts: [GHArtifact] = []
    @State private var loading = true
    @State private var showLog = false
    @State private var downloading: Int64?
    @State private var shareURL: URL?
    @State private var errorText: String?
    @Environment(\.dismiss) private var dismiss

    private var live: RunItem {
        store.items.first { $0.id == item.id } ?? item
    }

    private var progress: RunProgress {
        store.progress[item.id] ?? RunProgress()
    }

    private var isActive: Bool { live.run.isActive }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                ScrollView {
                    VStack(spacing: 12) {
                        topCard
                        if progress.stuck != .none && isActive { stuckCard }
                        stepsCard
                        logCard
                        artifactsCard
                        linkCard
                        if let errorText = errorText { errorCard(errorText) }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 40)
                }
            }
        }
        .task { await load() }
        .sheet(isPresented: $showLog) {
            if let job = primaryJob {
                LogView(repo: live.repo, jobID: job.id, title: job.name ?? "日志")
            }
        }
        .sheet(item: Binding(get: { shareURL.map { ShareFile(url: $0) } },
                             set: { if $0 == nil { shareURL = nil } })) { file in
            ActivityView(url: file.url)
        }
    }

    // MARK: 顶部

    private var topBar: some View {
        HStack(spacing: 12) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Theme.sub)
                    .frame(width: 34, height: 34)
                    .background(Theme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Theme.stroke, lineWidth: 1)
                    )
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(live.repo.components(separatedBy: "/").last ?? live.repo)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Theme.text)
                    .lineLimit(1)
                Text(live.repo)
                    .font(.system(size: 9.5))
                    .foregroundColor(Theme.dim)
                    .lineLimit(1)
            }
            Spacer()
            TagChip(text: isActive ? "进行中" : statusTitle(live.run.status, live.run.conclusion),
                    color: statusColor(live.run.status, live.run.conclusion))
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    private var topCard: some View {
        VStack(spacing: 12) {
            HStack(spacing: 14) {
                if isActive {
                    PercentRing(percent: progress.percent, size: 96, lineWidth: 9,
                                color: isActive && progress.stuck == .stuck ? Theme.red : Theme.accent,
                                caption: progress.measured ? "精确进度" : "估算")
                } else {
                    ZStack {
                        Circle()
                            .fill(statusColor(live.run.status, live.run.conclusion).opacity(0.12))
                        Image(systemName: live.run.conclusion == "success" ? "checkmark" : "xmark")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundColor(statusColor(live.run.status, live.run.conclusion))
                    }
                    .frame(width: 96, height: 96)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(live.repo)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(Theme.text)
                        .lineLimit(1)
                    if let branch = live.run.headBranch, !branch.isEmpty {
                        BranchChip(branch: branch)
                    }
                    Text(isActive ? progress.stage : statusTitle(live.run.status, live.run.conclusion))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(statusColor(live.run.status, live.run.conclusion))
                    Text(isActive
                         ? "已用 \(durationText(progress.elapsed))" + (progress.eta.map { " · 预计还要 \(durationText($0))" } ?? "")
                         : "用时 \(durationCN(runDuration(live)))")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.dim)
                    if progress.stepTotal > 0 {
                        Text("第 \(max(1, progress.stepIndex)) / \(progress.stepTotal) 步")
                            .font(.system(size: 10.5))
                            .foregroundColor(Theme.dim)
                    }
                }
                Spacer(minLength: 0)
            }

            if isActive {
                ProgressBar(percent: progress.percent,
                            color: progress.stuck == .stuck ? Theme.red : Theme.accent)
            }

            if !progress.detail.isEmpty && !progress.detail.hasPrefix("这一步已经跑了") && !progress.detail.hasPrefix("job 还没") {
                LogTail(text: progress.detail, lines: 2)
            }

            HStack(spacing: 8) {
                Text(live.title)
                    .font(.system(size: 10.5))
                    .foregroundColor(Theme.sub)
                    .lineLimit(1)
                Spacer()
                Text(agoText(live.run.updatedAt))
                    .font(.system(size: 10))
                    .foregroundColor(Theme.dim)
            }
        }
        .card(padding: 16)
    }

    private var stuckCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 14))
                .foregroundColor(Theme.red)
            VStack(alignment: .leading, spacing: 3) {
                Text(progress.stuck == .stuck ? "这一步可能卡住了" : "这一步比平时慢")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(Theme.red)
                Text("\(progress.stage) 已经跑了 \(durationCN(progress.elapsed))。"
                     + " 有些步骤（比如等 runner、打包）确实会慢，超过平时 3 倍会再推一次 Bark。")
                    .font(.system(size: 10.5))
                    .foregroundColor(Theme.sub)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(13)
        .background(Theme.red.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Theme.red.opacity(0.22), lineWidth: 1)
        )
    }

    // MARK: 步骤

    private var primaryJob: GHJob? {
        jobs.first { $0.status == "in_progress" } ?? jobs.first
    }

    private var steps: [StepInfo] {
        guard let job = primaryJob, let list = job.steps, !list.isEmpty else { return [] }
        let now = Date()
        let workflow = ProgressEngine.workflowKey(live.run)
        return list.enumerated().map { index, step in
            let name = step.name ?? "步骤 \(index + 1)"
            var duration = 0.0
            if let start = step.startedAt {
                duration = (step.completedAt ?? now).timeIntervalSince(start)
            }
            let typical = History.shared.typical(repo: live.repo, workflow: workflow, step: name)
            return StepInfo(index: index, name: name, status: step.status ?? "queued",
                            duration: duration, typical: typical)
        }
    }

    private var stepsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("步骤")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Theme.sub)
                Spacer()
                if loading { ProgressView().scaleEffect(0.7) }
            }
            .padding(.bottom, 8)

            if steps.isEmpty {
                Text(isActive ? "job 还没启动，看不到步骤" : "没有步骤信息")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.dim)
                    .padding(.vertical, 8)
            } else {
                ForEach(steps) { step in
                    StepRow(step: step, isLast: step.index == steps.count - 1)
                }
            }
        }
        .card(padding: 16)
    }

    // MARK: 日志

    private var logCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("日志")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Theme.sub)
                Spacer()
                if primaryJob != nil {
                    Button {
                        showLog = true
                    } label: {
                        Text(isActive ? "看已产出的日志" : "看完整日志")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(Theme.accent)
                    }
                }
            }
            if isActive && !progress.measured {
                Text("GitHub 不提供运行中的实时日志。想看到「正在编译哪个文件」，需要仓库的 workflow 带上进度上报（新仓库会自动带）。")
                    .font(.system(size: 10.5))
                    .foregroundColor(Theme.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !progress.detail.isEmpty {
                LogTail(text: progress.detail, lines: 3)
            } else if !isActive {
                Text("点上面「看完整日志」")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.dim)
            }
        }
        .card(padding: 16)
    }

    // MARK: 产物

    private var artifactsCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("产物")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Theme.sub)
                Spacer()
                Text("\(artifacts.count) 个")
                    .font(.system(size: 10.5))
                    .foregroundColor(Theme.dim)
            }
            if artifacts.isEmpty {
                Text(isActive ? "构建结束后才有产物" : "这次构建没有产物")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.dim)
            } else {
                ForEach(artifacts) { artifact in
                    HStack(spacing: 10) {
                        Image(systemName: "shippingbox.fill")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.purple)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(artifact.name)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(Theme.text)
                                .lineLimit(1)
                            Text(bytesText(artifact.sizeInBytes))
                                .font(.system(size: 10))
                                .foregroundColor(Theme.dim)
                        }
                        Spacer()
                        if downloading == artifact.id {
                            ProgressView().scaleEffect(0.7)
                        } else {
                            Button {
                                Task { await download(artifact) }
                            } label: {
                                Text("下载")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(Theme.accent)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .card(padding: 16)
    }

    private var linkCard: some View {
        VStack(spacing: 0) {
            if let url = URL(string: live.run.htmlUrl ?? "") {
                Link(destination: url) {
                    HStack {
                        Image(systemName: "safari.fill")
                            .foregroundColor(Theme.blue)
                        Text("在 GitHub 打开")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(Theme.text)
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(Theme.dim)
                    }
                    .padding(.horizontal, 15)
                    .padding(.vertical, 13)
                }
            }
        }
        .card(padding: 0)
    }

    private func errorCard(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundColor(Theme.red)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(padding: 13)
    }

    // MARK: 动作

    private func load() async {
        jobs = await store.loadJobs(for: item)
        loading = false
        if !live.run.isActive {
            artifacts = (try? await API.shared.artifacts(repo: live.repo, runID: live.run.id)) ?? []
        }
    }

    private func download(_ artifact: GHArtifact) async {
        downloading = artifact.id
        defer { downloading = nil }
        do {
            let data = try await API.shared.artifactZip(repo: live.repo, artifactID: artifact.id)
            let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let name = artifact.name.replacingOccurrences(of: "/", with: "-") + ".zip"
            let url = dir.appendingPathComponent(name)
            try data.write(to: url)
            shareURL = url
        } catch {
            errorText = store.message(of: error)
        }
    }
}

struct ShareFile: Identifiable {
    var url: URL
    var id: String { url.absoluteString }
}

struct StepRow: View {
    var step: StepInfo
    var isLast: Bool

    private var dotColor: Color {
        if step.isDone { return Theme.green }
        if step.isCurrent { return Theme.accent }
        return Theme.card2
    }

    private var textColor: Color {
        step.isDone || step.isCurrent ? Theme.text : Theme.dim
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                ZStack {
                    Circle()
                        .fill(step.isCurrent ? Theme.accent : dotColor)
                    if step.isDone {
                        Image(systemName: "checkmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(.white)
                    } else if step.isCurrent {
                        Circle().fill(Color.white).frame(width: 5, height: 5)
                    } else {
                        Text("\(step.index + 1)")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(Theme.dim)
                    }
                }
                .frame(width: 20, height: 20)
                if !isLast {
                    Rectangle()
                        .fill(Theme.stroke)
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(step.name)
                    .font(.system(size: 12.5, weight: step.isCurrent ? .semibold : .regular))
                    .foregroundColor(textColor)
                if step.isDone || step.isCurrent {
                    HStack(spacing: 4) {
                        Text(step.isCurrent ? "进行中 \(durationCN(step.duration))" : durationCN(step.duration))
                            .font(.system(size: 10))
                            .foregroundColor(step.isCurrent ? Theme.accent : Theme.dim)
                        if let typical = step.typical, typical > 5 {
                            Text("· 平时 \(durationCN(typical))")
                                .font(.system(size: 10))
                                .foregroundColor(
                                    step.isCurrent && step.duration > typical * 1.8 ? Theme.red : Theme.dim
                                )
                        }
                    }
                } else {
                    Text("等前面完成")
                        .font(.system(size: 10))
                        .foregroundColor(Theme.dim)
                }
            }
            .padding(.bottom, isLast ? 2 : 12)
            Spacer(minLength: 0)
        }
    }
}

struct ActivityView: UIViewControllerRepresentable {
    var url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
