import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var showRepos = false

    @State private var tokenText = ""
    @State private var message: String?
    @State private var busy = false
    @State private var notifyOn = UserDefaults.standard.object(forKey: "be4_notify") as? Bool ?? true
    @State private var liveOn = UserDefaults.standard.object(forKey: "be4_live") as? Bool ?? true
    @State private var barkOn = UserDefaults.standard.object(forKey: "be4_bark") as? Bool ?? false
    @State private var barkURL = UserDefaults.standard.string(forKey: "be4_bark_url") ?? ""
    @State private var threshold = UserDefaults.standard.object(forKey: "be4_threshold") as? Double ?? 1.8
    @AppStorage("be4_appearance") private var appearance = "light"
    @AppStorage("be4_workbench") private var workbench = "printer"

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
                        workbenchCard
                        accountCard
                        syncCard
                        alertCard
                        barkCard
                        appearanceCard
                        aboutCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 20)
                }
            }
        }
        .sheet(isPresented: $showRepos) {
            RepoListView().environmentObject(store)
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text("设置")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(Theme.text)
                Text("所有数据只在这台手机上")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.dim)
            }
            Spacer()
        }
        .padding(.bottom, 2)
    }

    // MARK: 工作台主题

    private var workbenchCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("工作台主题")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(Theme.sub)

            Text("总览页最上面那个小动画，选一个你喜欢的")
                .font(.system(size: 10))
                .foregroundColor(Theme.dim)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(WorkbenchTheme.allCases) { theme in
                        Button {
                            workbench = theme.rawValue
                        } label: {
                            VStack(spacing: 5) {
                                WorkbenchAnimation(theme: theme, busy: true, progress: 0.62, scale: 0.52)
                                    .frame(width: 86, height: 62)
                                    .background(Theme.card2)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                Text(theme.title)
                                    .font(.system(size: 10, weight: workbench == theme.rawValue ? .bold : .regular))
                                    .foregroundColor(workbench == theme.rawValue ? Theme.accent : Theme.sub)
                            }
                            .padding(5)
                            .background(Theme.card2.opacity(workbench == theme.rawValue ? 0.6 : 0))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(workbench == theme.rawValue ? Theme.accent : Color.clear, lineWidth: 1.5)
                            )
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .card(padding: 16)
    }

    // MARK: 账号

    private var accountCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("GitHub 账号")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(Theme.sub)

            if store.hasToken {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundColor(Theme.green)
                    Text(store.login.isEmpty ? "已保存 Token" : "@\(store.login)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.text)
                    Spacer()
                    Button("更换") {
                        tokenText = ""
                    }
                    .font(.system(size: 11))
                    .foregroundColor(Theme.accent)
                }
                if !store.scopes.isEmpty {
                    Text("权限：\(store.scopes)")
                        .font(.system(size: 9.5))
                        .foregroundColor(Theme.dim)
                        .lineLimit(2)
                }
            }

            SecureField("粘贴 GitHub Token（ghp_…）", text: $tokenText)
                .font(.system(size: 12))
                .textFieldStyle(PlainTextFieldStyle())
                .padding(10)
                .background(Theme.card2)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            HStack(spacing: 8) {
                Button {
                    Task { await save() }
                } label: {
                    HStack(spacing: 5) {
                        if busy { ProgressView().scaleEffect(0.6) }
                        Text(busy ? "验证中" : "保存并验证")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(Theme.onAccent)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Theme.accent)
                    .clipShape(Capsule())
                }
                Button("从剪贴板粘贴") {
                    tokenText = UIPasteboard.general.string ?? ""
                }
                .font(.system(size: 11.5))
                .foregroundColor(Theme.sub)
                Spacer()
            }

            if let message = message {
                Text(message)
                    .font(.system(size: 10.5))
                    .foregroundColor(message.hasPrefix("✅") ? Theme.green : Theme.red)
            }

            Text("只需要 repo + workflow 权限（经典 Token）。Token 只存在这台手机的钥匙串里。")
                .font(.system(size: 9.5))
                .foregroundColor(Theme.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card(padding: 16)
    }

    // MARK: 同步

    private var syncCard: some View {
        VStack(spacing: 0) {
            Button {
                showRepos = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "square.stack.3d.up.fill")
                        .font(.system(size: 13))
                        .foregroundColor(Theme.blue)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("同步的仓库")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(Theme.text)
                        Text("\(store.repos.filter { $0.hasWorkflow }.count) 个有工作流 · 新仓库自动出现")
                            .font(.system(size: 10))
                            .foregroundColor(Theme.dim)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(Theme.dim)
                }
                .padding(.horizontal, 15)
                .padding(.vertical, 13)
            }
            .buttonStyle(PlainButtonStyle())
        }
        .card(padding: 0)
    }

    // MARK: 提醒

    private var alertCard: some View {
        VStack(spacing: 0) {
            ToggleRow(icon: "bell.fill", color: Theme.orange, title: "完成提醒",
                      subtitle: "构建成功 / 失败时通知", isOn: $notifyOn) { value in
                UserDefaults.standard.set(value, forKey: "be4_notify")
            }
            Divider().overlay(Theme.stroke).padding(.leading, 48)
            ToggleRow(icon: "bolt.fill", color: Theme.green, title: "灵动岛进度",
                      subtitle: "锁屏和灵动岛显示第几步、几成", isOn: $liveOn) { value in
                UserDefaults.standard.set(value, forKey: "be4_live")
            }
            Divider().overlay(Theme.stroke).padding(.leading, 48)
            HStack(spacing: 12) {
                Image(systemName: "timer")
                    .font(.system(size: 13))
                    .foregroundColor(Theme.red)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text("卡住判定")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Theme.text)
                    Text("一步超过平时的 \(String(format: "%.1f", threshold)) 倍算慢")
                        .font(.system(size: 10))
                        .foregroundColor(Theme.dim)
                }
                Spacer()
                Picker("", selection: $threshold) {
                    Text("1.5×").tag(1.5)
                    Text("1.8×").tag(1.8)
                    Text("2.5×").tag(2.5)
                }
                .pickerStyle(MenuPickerStyle())
                .onChange(of: threshold) { value in
                    UserDefaults.standard.set(value, forKey: "be4_threshold")
                }
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 12)
        }
        .card(padding: 0)
    }

    // MARK: Bark

    private var barkCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: $barkOn) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Bark 推送")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Theme.text)
                    Text("App 没开也能收到构建结果")
                        .font(.system(size: 10))
                        .foregroundColor(Theme.dim)
                }
            }
            .onChange(of: barkOn) { value in
                UserDefaults.standard.set(value, forKey: "be4_bark")
            }

            TextField("https://api.day.app/你的key", text: $barkURL)
                .font(.system(size: 11.5))
                .textFieldStyle(PlainTextFieldStyle())
                .disableAutocorrection(true)
                .autocapitalization(.none)
                .padding(10)
                .background(Theme.card2)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .onChange(of: barkURL) { value in
                    UserDefaults.standard.set(value, forKey: "be4_bark_url")
                }

            Button {
                Task {
                    message = await Bark.test()
                }
            } label: {
                Text("发送测试推送")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(Theme.accent)
            }
        }
        .card(padding: 16)
    }

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("外观")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(Theme.sub)
            Picker("", selection: $appearance) {
                ForEach(Appearance.allCases) { item in
                    Text(item.title).tag(item.rawValue)
                }
            }
            .pickerStyle(SegmentedPickerStyle())
        }
        .card(padding: 16)
    }

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("构建眼")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Theme.text)
                Text("4.1.1")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.dim)
                Spacer()
            }
            Text("只做一件事：让你知道构建卡在哪。数据全部来自 GitHub Actions，没有任何服务器。")
                .font(.system(size: 10))
                .foregroundColor(Theme.dim)
                .fixedSize(horizontal: false, vertical: true)
            Divider().overlay(Theme.stroke).padding(.vertical, 4)
            HStack {
                Text("GitHub API 额度")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.sub)
                Spacer()
                Text(store.apiRemaining < 0
                     ? "查询中…"
                     : "\(store.apiRemaining) / \(store.apiLimit)（每小时重置）")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(store.apiRemaining >= 0 && store.apiRemaining < 500 ? Theme.red : Theme.green)
            }
        }
        .card(padding: 16)
    }

    private func save() async {
        let value = tokenText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else {
            message = "Token 不能为空"
            return
        }
        busy = true
        await store.saveToken(value)
        busy = false
        if store.login.isEmpty {
            message = "❌ 验证失败，检查 Token 或网络"
        } else {
            message = "✅ 已连接 @\(store.login)"
            tokenText = ""
        }
    }
}

struct ToggleRow: View {
    var icon: String
    var color: Color
    var title: String
    var subtitle: String
    @Binding var isOn: Bool
    var onChange: (Bool) -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 13))
                .foregroundColor(color)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Theme.text)
                Text(subtitle)
                    .font(.system(size: 10))
                    .foregroundColor(Theme.dim)
            }
            Spacer()
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .onChange(of: isOn) { value in onChange(value) }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 11)
    }
}

struct RepoListView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 0) {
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
                        Text("同步的仓库")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Theme.text)
                        Text("\(store.repos.filter { $0.hasWorkflow }.count) 个有 Actions 工作流")
                            .font(.system(size: 9.5))
                            .foregroundColor(Theme.dim)
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 6)

                ScrollView {
                VStack(spacing: 0) {
                    ForEach(store.repos.filter { $0.hasWorkflow }) { repo in
                        HStack(spacing: 12) {
                            Image(systemName: "folder.fill")
                                .font(.system(size: 12))
                                .foregroundColor(Theme.accent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(repo.fullName)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundColor(Theme.text)
                                    .lineLimit(1)
                                if let date = repo.lastActivity {
                                    Text("最近活动 \(agoText(date))")
                                        .font(.system(size: 9.5))
                                        .foregroundColor(Theme.dim)
                                }
                            }
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { !repo.hidden },
                                set: { value in store.setHidden(repo, hidden: !value) }
                            ))
                            .labelsHidden()
                        }
                        .padding(.horizontal, 15)
                        .padding(.vertical, 12)
                        Divider().overlay(Theme.stroke).padding(.leading, 44)
                    }
                }
                .card(padding: 0)
                .padding(16)

                Text("新创建的、有 Actions 工作流的仓库会自动出现在这里。关掉的不会再去请求。")
                    .font(.system(size: 10))
                    .foregroundColor(Theme.dim)
                    .padding(.horizontal, 28)
                    .padding(.bottom, 30)
            }
            }
        }
    }
}
