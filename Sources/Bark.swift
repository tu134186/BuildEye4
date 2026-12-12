import Foundation
import UserNotifications

/// Bark 推送（免费 App，填自己的地址即可）
enum Bark {
    static var enabled: Bool {
        UserDefaults.standard.object(forKey: "be4_bark") as? Bool ?? false
    }

    static var address: String {
        (UserDefaults.standard.string(forKey: "be4_bark_url") ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func send(title: String, body: String) {
        guard enabled, let url = URL(string: address), !address.isEmpty else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload: [String: Any] = ["title": title, "body": body, "group": "构建眼"]
        request.httpBody = try? JSONSerialization.data(withJSONObject: payload)
        URLSession.shared.dataTask(with: request).resume()
    }

    static func test() async -> String {
        guard let url = URL(string: address), !address.isEmpty else {
            return "先填 Bark 地址，形如 https://api.day.app/你的key"
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: [
            "title": "构建眼 4.0", "body": "推送测试成功", "group": "构建眼"
        ])
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            return (200..<300).contains(code) ? "发送成功（\(code)）" : "Bark 返回 \(code)"
        } catch {
            return "发送失败：\(error.localizedDescription)"
        }
    }
}
