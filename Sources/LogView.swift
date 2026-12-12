import SwiftUI

struct LogView: View {
    var repo: String
    var jobID: Int64
    var title: String

    @Environment(\.dismiss) private var dismiss
    @State private var text: String = ""
    @State private var loading = true
    @State private var errorText: String?
    @State private var keyword = ""
    @State private var onlyError = false

    var body: some View {
        NavigationView {
            ZStack {
                Theme.bg.ignoresSafeArea()
                VStack(spacing: 0) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.dim)
                        TextField("搜关键字", text: $keyword)
                            .font(.system(size: 12))
                            .disableAutocorrection(true)
                            .autocapitalization(.none)
                        Toggle("只看错误", isOn: $onlyError)
                            .labelsHidden()
                            .scaleEffect(0.8)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Theme.card)
                    .overlay(Rectangle().fill(Theme.stroke).frame(height: 1), alignment: .bottom)

                    if loading {
                        Spacer()
                        ProgressView()
                        Spacer()
                    } else if let errorText = errorText {
                        Spacer()
                        Text(errorText)
                            .font(.system(size: 12))
                            .foregroundColor(Theme.sub)
                            .multilineTextAlignment(.center)
                            .padding(30)
                        Spacer()
                    } else {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                                    Text(line)
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .foregroundColor(color(for: line))
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .textSelection(.enabled)
                                }
                            }
                            .padding(12)
                        }
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
            .task { await load() }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private var lines: [String] {
        var result = text.components(separatedBy: "\n")
        if !keyword.isEmpty {
            result = result.filter { $0.localizedCaseInsensitiveContains(keyword) }
        }
        if onlyError {
            result = result.filter {
                let lower = $0.lowercased()
                return lower.contains("error") || lower.contains("failed") || lower.contains("fatal")
            }
        }
        if result.count > 3000 {
            result = Array(result.suffix(3000))
        }
        return result
    }

    private func color(for line: String) -> Color {
        let lower = line.lowercased()
        if lower.contains("error") || lower.contains("failed") || lower.contains("fatal") {
            return Theme.red
        }
        if line.hasPrefix("##[group]") || line.hasPrefix("##[section]") {
            return Theme.accent
        }
        return Theme.text.opacity(0.85)
    }

    private func load() async {
        do {
            let data = try await API.shared.jobLog(repo: repo, jobID: jobID)
            text = String(data: data, encoding: .utf8) ?? "（日志不是文本）"
        } catch {
            errorText = APIError.noToken.errorDescription
            if let api = error as? APIError {
                errorText = api.errorDescription
            } else {
                errorText = error.localizedDescription
            }
        }
        loading = false
    }
}
