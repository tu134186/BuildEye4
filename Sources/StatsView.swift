import SwiftUI

struct StatsView: View {
    @EnvironmentObject var store: Store

    private var weekItems: [RunItem] {
        store.items.filter {
            $0.run.status == "completed"
                && ($0.run.createdAt ?? .distantPast) > Date().addingTimeInterval(-7 * 86400)
        }
    }

    private var successRate: Int {
        guard !weekItems.isEmpty else { return 0 }
        let ok = weekItems.filter { $0.run.conclusion == "success" }.count
        return Int(Double(ok) / Double(weekItems.count) * 100)
    }

    private var averageDuration: Double {
        let list = weekItems.map { runDuration($0) }.filter { $0 > 0 }
        guard !list.isEmpty else { return 0 }
        return list.reduce(0, +) / Double(list.count)
    }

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
                        summary
                        chartCard
                        repoTable
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 96)
                }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text("统计")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(Theme.text)
                Text("最近 7 天的构建表现")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.dim)
            }
            Spacer()
        }
        .padding(.bottom, 2)
    }

    private var summary: some View {
        HStack(spacing: 10) {
            statCard(value: "\(weekItems.count)", title: "近 7 天构建", color: Theme.blue)
            statCard(value: "\(successRate)%", title: "成功率", color: successRate >= 80 ? Theme.green : Theme.orange)
            statCard(value: durationCN(averageDuration), title: "平均耗时", color: Theme.purple)
        }
    }

    private func statCard(value: String, title: String, color: Color) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(title)
                .font(.system(size: 9.5))
                .foregroundColor(Theme.dim)
        }
        .frame(maxWidth: .infinity)
        .card(padding: 12)
    }

    private var chartItems: [RunItem] {
        Array(weekItems.prefix(12).reversed())
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("最近 12 次耗时")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(Theme.sub)
            if chartItems.isEmpty {
                Text("还没有完成的构建")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.dim)
            } else {
                let maxValue = max(chartItems.map { runDuration($0) }.max() ?? 1, 1)
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(chartItems) { item in
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(item.run.conclusion == "success" ? Theme.green : Theme.red)
                                .frame(height: max(4, 90 * runDuration(item) / maxValue))
                            Text(item.repo.components(separatedBy: "/").last ?? "")
                                .font(.system(size: 7))
                                .foregroundColor(Theme.dim)
                                .lineLimit(1)
                                .rotationEffect(.degrees(-40))
                                .frame(width: 26)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 6)
            }
        }
        .card(padding: 16)
    }

    private var repoStats: [(String, Int, Int)] {
        var map: [String: (Int, Int)] = [:]
        for item in weekItems {
            var value = map[item.repo] ?? (0, 0)
            value.0 += 1
            if item.run.conclusion == "success" { value.1 += 1 }
            map[item.repo] = value
        }
        return map.map { ($0.key, $0.value.0, $0.value.1) }
            .sorted { $0.1 > $1.1 }
    }

    private var repoTable: some View {
        VStack(spacing: 0) {
            SectionHeader(title: "按仓库")
            VStack(spacing: 0) {
                if repoStats.isEmpty {
                    Text("还没有数据")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.dim)
                        .padding(.vertical, 16)
                }
                ForEach(Array(repoStats.enumerated()), id: \.offset) { index, row in
                    HStack(spacing: 10) {
                        Text(row.0.components(separatedBy: "/").last ?? row.0)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(Theme.text)
                            .lineLimit(1)
                        Spacer()
                        Text("\(row.1) 次")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.dim)
                        Text("\(row.1 == 0 ? 0 : row.2 * 100 / row.1)%")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(row.2 == row.1 ? Theme.green : Theme.orange)
                            .frame(width: 40, alignment: .trailing)
                    }
                    .padding(.horizontal, 15)
                    .padding(.vertical, 12)
                    if index != repoStats.count - 1 {
                        Divider().overlay(Theme.stroke).padding(.leading, 15)
                    }
                }
            }
            .card(padding: 0)
        }
    }
}
