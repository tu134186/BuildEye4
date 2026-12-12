import Foundation

/// 记住每一步平时要花多久，用来算「现在跑到几成」和「是不是卡住了」
final class History {
    static let shared = History()

    private var data: [String: [String: [Double]]] = [:]
    private let fileURL: URL

    init() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        fileURL = dir.appendingPathComponent("step-history.json")
        load()
    }

    private func key(repo: String, workflow: String) -> String {
        "\(repo)|\(workflow)"
    }

    func record(repo: String, workflow: String, steps: [(name: String, seconds: Double)]) {
        guard !steps.isEmpty else { return }
        var bucket = data[key(repo: repo, workflow: workflow)] ?? [:]
        for step in steps {
            guard step.seconds > 1, step.seconds < 3600 else { continue }
            var list = bucket[step.name] ?? []
            list.append(step.seconds)
            if list.count > 12 { list.removeFirst(list.count - 12) }
            bucket[step.name] = list
        }
        data[key(repo: repo, workflow: workflow)] = bucket
        save()
    }

    func typical(repo: String, workflow: String, step: String) -> Double? {
        guard let bucket = data[key(repo: repo, workflow: workflow)],
              let list = bucket[step], !list.isEmpty else { return nil }
        let sorted = list.sorted()
        return sorted[sorted.count / 2]
    }

    private func load() {
        guard let raw = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([String: [String: [Double]]].self, from: raw) else { return }
        data = decoded
    }

    private func save() {
        guard let raw = try? JSONEncoder().encode(data) else { return }
        try? raw.write(to: fileURL)
    }
}
