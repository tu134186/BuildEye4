import SwiftUI

struct OverviewView: View {
    @EnvironmentObject var store: Store
    @AppStorage("be4_workbench") private var workbenchRaw = "printer"
    @State private var selected: RunItem?
    @State private var demoWorkbench = false
    @State private var showRepos = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 10)
                    .background(Theme.bg)
                ScrollView {
                VStack(spacing: 12) {
                    if store.hasToken {
                        workbenchCard
                    }
                    if !store.hasToken {
                        tokenCard
                    }
                    if let error = store.errorText {
                        errorCard(error)
                    }
                    if store.active.isEmpty && store.items.isEmpty {
                        emptyCard
                    } else {
                        activeSection
                        if !queuedItems.isEmpty { queuedSection }
                        recentSection
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
                }
            }
        }
        .fullScreenCover(item: $selected) { item in
            DetailView(item: item).environmentObject(store)
        }
        .sheet(isPresented: $showRepos) {
            RepoListView().environmentObject(store)
        }
        .onAppear {
            if let last = store.lastRefresh, Date().timeIntervalSince(last) < 3 { return }
            store.burstRefresh()
        }
    }

    // MARK: 顶部

    private var header: some View {
        HStack(alignment: .center) {
            Text("构建眼")
                .font(.system(size: 26, weight: .bold))
                .foregroundColor(Theme.text)

            Spacer()

            Button {
                demoWorkbench = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 8) { demoWorkbench = false }
            } label: {
                Image(systemName: demoWorkbench ? "stop.fill" : "play.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.accent)
                    .frame(width: 36, height: 36)
                    .background(Theme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Theme.stroke, lineWidth: 1)
                    )
            }
            .padding(.trailing, 8)

            Button {
                Task { await store.discover(force: true) }
            } label: {
                Group {
                    if store.discovering || store.loading {
                        ProgressView().scaleEffect(0.75)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Theme.sub)
                    }
                }
                .frame(width: 36, height: 36)
                .background(Theme.card)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Theme.stroke, lineWidth: 1)
                )
            }
        }
        .padding(.bottom, 2)
    }

    private var watched: [RepoWatch] {
        store.repos.filter { !$0.hidden && $0.hasWorkflow }
    }

    // MARK: 工作台

    private var workbenchCard: some View {
        WorkbenchCard(theme: WorkbenchTheme.from(workbenchRaw),
                      active: heroItem,
                      progress: heroItem.flatMap { store.progress[$0.id] } ?? RunProgress(),
                      repoCount: watched.count,
                      successRate: weekSuccessRate,
                      lastRun: store.items.first { $0.run.status == "completed" },
                      lastRefresh: store.lastRefresh,
                      demo: demoWorkbench,
                      onTapRepos: { showRepos = true })
    }

    private var heroItem: RunItem? {
        store.active.first
    }

    private var weekSuccessRate: Int {
        let week = store.items.filter {
            $0.run.status == "completed"
                && ($0.run.createdAt ?? .distantPast) > Date().addingTimeInterval(-7 * 86400)
        }
        guard !week.isEmpty else { return 0 }
        let ok = week.filter { $0.run.conclusion == "success" }.count
        return Int(Double(ok) / Double(week.count) * 100)
    }

    // MARK: 提示卡

    private var tokenCard: some View {
        Button {
            store.tab = 2
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "key.fill")
                    .font(.system(size: 16))
                    .foregroundColor(Theme.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("先填一个 GitHub Token")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Theme.text)
                    Text("只读就行，用来同步你的仓库和构建")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.sub)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(Theme.dim)
            }
            .card(padding: 16)
        }
        .buttonStyle(PlainButtonStyle())
    }

    private func errorCard(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 12))
                .foregroundColor(Theme.orange)
            Text(text)
                .font(.system(size: 11))
                .foregroundColor(Theme.sub)
            Spacer(minLength: 0)
        }
        .card(padding: 14)
    }

    private var emptyCard: some View {
        EmptyHint(icon: "hammer",
                  title: store.hasToken ? "还没有发现构建" : "还没连接 GitHub",
                  subtitle: store.hasToken
                    ? "仓库里有 Actions 工作流的话会自动出现在这里，点右上角刷新试试"
                    : "去设置填 Token，之后新建的仓库会自动同步")
    }

    // MARK: 正在跑

    private var runningItems: [RunItem] {
        store.active.filter { !$0.run.isQueued && $0.id != heroItem?.id }
    }

    private var activeSection: some View {
        VStack(spacing: 10) {
            ForEach(runningItems) { item in
                Button {
                    selected = item
                } label: {
                    ActiveCard(item: item,
                               progress: store.progress[item.id] ?? RunProgress())
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
    }

    private var queuedItems: [RunItem] {
        store.active.filter { $0.run.isQueued && $0.id != heroItem?.id }
    }

    private var queuedSection: some View {
        VStack(spacing: 0) {
            SectionHeader(title: "排队中", trailing: "\(queuedItems.count) 个")
            VStack(spacing: 0) {
                ForEach(queuedItems) { item in
                    Button {
                        selected = item
                    } label: {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(Theme.orange)
                                .frame(width: 9, height: 9)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.repo)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundColor(Theme.text)
                                Text("等着分 runner · macOS 容量紧张时会等比较久")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(Theme.dim)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Text(durationText(store.progress[item.id]?.queueSeconds ?? 0))
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundColor(Theme.orange)
                                .monospacedDigit()
                        }
                        .padding(.horizontal, 15)
                        .padding(.vertical, 13)
                    }
                    .buttonStyle(PlainButtonStyle())
                    if item.id != queuedItems.last?.id {
                        Divider().overlay(Theme.stroke).padding(.leading, 15)
                    }
                }
            }
            .card(padding: 0)
        }
    }

    // MARK: 最近

    private var recent: [RunItem] {
        Array(store.items.filter { $0.run.status == "completed" }.prefix(12))
    }

    private var recentSection: some View {
        VStack(spacing: 0) {
            SectionHeader(title: "最近", trailing: weekSummary)
            VStack(spacing: 0) {
                ForEach(recent) { item in
                    Button {
                        selected = item
                    } label: {
                        RecentRow(item: item)
                    }
                    .buttonStyle(PlainButtonStyle())
                    if item.id != recent.last?.id {
                        Divider().overlay(Theme.stroke).padding(.leading, 52)
                    }
                }
            }
            .card(padding: 0)
        }
    }

    private var weekSummary: String {
        let week = store.items.filter {
            $0.run.status == "completed"
                && ($0.run.createdAt ?? .distantPast) > Date().addingTimeInterval(-7 * 86400)
        }
        guard !week.isEmpty else { return "" }
        let ok = week.filter { $0.run.conclusion == "success" }.count
        return "近 7 天成功率 \(Int(Double(ok) / Double(week.count) * 100))%"
    }
}

// MARK: - 正在跑的卡片

struct ActiveCard: View {
    var item: RunItem
    var progress: RunProgress

    private var ringColor: Color {
        switch progress.stuck {
        case .stuck: return Theme.red
        case .slow: return Theme.orange
        default: return Theme.accent
        }
    }

    private var etaText: String {
        if let eta = progress.eta, eta > 0 {
            return "已用 \(durationText(progress.elapsed)) · 预计还要 \(durationText(eta))"
        }
        return "已用 \(durationText(progress.elapsed))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 14) {
                PercentRing(percent: progress.percent, size: 84, lineWidth: 8, color: ringColor)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.repo)
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundColor(Theme.text)
                        .lineLimit(1)
                    if let branch = item.run.headBranch, !branch.isEmpty {
                        BranchChip(branch: branch)
                    }
                    Text(progress.stage)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(ringColor)
                        .lineLimit(1)
                        .padding(.top, 2)
                    Text(etaText)
                        .font(.system(size: 11))
                        .foregroundColor(Theme.dim)
                        .monospacedDigit()
                }
                Spacer(minLength: 0)
            }

            ProgressBar(percent: progress.percent, color: ringColor)
                .padding(.top, 12)

            if !progress.detail.isEmpty && !progress.detail.hasPrefix("这一步已经跑了") {
                LogTail(text: progress.detail)
                    .padding(.top, 10)
            }

            HStack(spacing: 6) {
                if progress.stepTotal > 0 {
                    Text("第 \(max(1, progress.stepIndex)) / \(progress.stepTotal) 步")
                        .font(.system(size: 10))
                        .foregroundColor(Theme.dim)
                }
                if progress.measured {
                    TagChip(text: "精确", color: Theme.green)
                }
                if progress.stuck == .slow {
                    TagChip(text: "比平时慢", color: Theme.orange)
                } else if progress.stuck == .stuck {
                    TagChip(text: "可能卡住", color: Theme.red)
                }
                Spacer()
                Text("查看详情")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(Theme.accent)
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(Theme.accent)
            }
            .padding(.top, 10)
        }
        .card(padding: 16)
    }
}

struct ProgressBar: View {
    var percent: Double
    var color: Color

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.card2)
                Capsule()
                    .fill(color)
                    .frame(width: max(6, geo.size.width * min(1, max(0, percent))))
            }
        }
        .frame(height: 7)
    }
}

struct RecentRow: View {
    var item: RunItem

    private var ok: Bool { item.run.conclusion == "success" }
    private var color: Color { ok ? Theme.green : (item.run.conclusion == "cancelled" ? Theme.dim : Theme.red) }
    private var icon: String { ok ? "checkmark" : (item.run.conclusion == "cancelled" ? "minus" : "xmark") }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(color.opacity(0.12))
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(color)
            }
            .frame(width: 26, height: 26)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.repo)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(Theme.text)
                        .lineLimit(1)
                    Text(item.run.headBranch ?? "")
                        .font(.system(size: 9.5))
                        .foregroundColor(Theme.dim)
                        .lineLimit(1)
                }
                Text(item.title)
                    .font(.system(size: 10.5))
                    .foregroundColor(Theme.sub)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 2) {
                Text(durationCN(runDuration(item)))
                    .font(.system(size: 10.5))
                    .foregroundColor(Theme.dim)
                Text(agoText(item.run.updatedAt))
                    .font(.system(size: 9.5))
                    .foregroundColor(Theme.dim)
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 12)
    }
}

func runDuration(_ item: RunItem) -> Double {
    let start = item.run.runStartedAt ?? item.run.createdAt ?? Date()
    let end = item.run.updatedAt ?? Date()
    return max(0, end.timeIntervalSince(start))
}
