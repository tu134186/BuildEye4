import Foundation
import Security

// MARK: - Token 存储（Keychain，失败时退回 UserDefaults）

enum Keychain {
    private static let service = "com.tu.buildeye.v4"
    private static let fallbackKey = "be4_token_fallback"

    static func save(_ value: String, for key: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        let status = SecItemAdd(add as CFDictionary, nil)
        if status != errSecSuccess {
            UserDefaults.standard.set(value, forKey: fallbackKey + key)
        }
    }

    static func read(_ key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        if SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
           let data = result as? Data,
           let value = String(data: data, encoding: .utf8) {
            return value
        }
        return UserDefaults.standard.string(forKey: fallbackKey + key)
    }

    static func delete(_ key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
        UserDefaults.standard.removeObject(forKey: fallbackKey + key)
    }
}

// MARK: - 错误

enum APIError: LocalizedError {
    case noToken
    case http(Int, String)
    case network(String)
    case decoding(String)

    var errorDescription: String? {
        switch self {
        case .noToken:
            return "还没填 GitHub Token（设置 → 账号）"
        case .http(let code, let body):
            switch code {
            case 401: return "Token 无效或过期（401）"
            case 403: return "没有权限或被限流（403）：\(body)"
            case 404: return "找不到（404），检查仓库名或 Token 权限"
            default: return "GitHub 返回 \(code)：\(body)"
            }
        case .network(let message):
            return "网络问题：\(message)"
        case .decoding(let message):
            return "数据解析失败：\(message)"
        }
    }
}

// MARK: - API

final class API {
    static let shared = API()

    private let base = "https://api.github.com"
    private let session = URLSession(configuration: .default)
    private let plainSession = URLSession(configuration: .default)
    private let decoder: JSONDecoder
    private var etagCache: [String: String] = [:]
    private var bodyCache: [String: Data] = [:]
    private let cacheLock = NSLock()

    init() {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        let iso = ISO8601DateFormatter()
        let frac = ISO8601DateFormatter()
        frac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        d.dateDecodingStrategy = .custom { dec in
            let c = try dec.singleValueContainer()
            let s = try c.decode(String.self)
            if let date = iso.date(from: s) ?? frac.date(from: s) { return date }
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "时间格式 \(s)")
        }
        decoder = d
    }

    var token: String? {
        let value = Keychain.read("gh_token") ?? ""
        return value.isEmpty ? nil : value
    }

    func saveToken(_ value: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        Keychain.save(trimmed, for: "gh_token")
    }

    // MARK: 基础请求

    private func makeURL(_ path: String, query: [URLQueryItem] = []) throws -> URL {
        guard var comp = URLComponents(string: base + path) else {
            throw APIError.network("地址拼装失败")
        }
        if !query.isEmpty { comp.queryItems = query }
        guard let url = comp.url else { throw APIError.network("地址拼装失败") }
        return url
    }

    private func perform(_ method: String, _ path: String,
                         query: [URLQueryItem] = [],
                         body: Data? = nil) async throws -> Data {
        guard let token = token, !token.isEmpty else { throw APIError.noToken }
        var req = URLRequest(url: try makeURL(path, query: query))
        req.httpMethod = method
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        req.setValue("BuildEye/4.0", forHTTPHeaderField: "User-Agent")
        if let body = body {
            req.httpBody = body
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        // 条件请求：没变化时 GitHub 返回 304，不占 API 额度，所以可以放心高频轮询
        let cacheKey = path + "?" + query.map { "\($0.name)=\($0.value ?? "")" }.joined(separator: "&")
        let isCacheable = (method == "GET")
        if isCacheable {
            cacheLock.lock()
            let etag = etagCache[cacheKey]
            cacheLock.unlock()
            if let etag = etag {
                req.setValue(etag, forHTTPHeaderField: "If-None-Match")
            }
        }

        do {
            let (data, response) = try await session.data(for: req)
            guard let http = response as? HTTPURLResponse else {
                throw APIError.network("没有收到响应")
            }
            if http.statusCode == 304 {
                cacheLock.lock()
                let cached = bodyCache[cacheKey]
                cacheLock.unlock()
                if let cached = cached { return cached }
            }
            guard (200..<300).contains(http.statusCode) else {
                let text = String(data: data, encoding: .utf8) ?? ""
                throw APIError.http(http.statusCode, String(text.prefix(160)))
            }
            if isCacheable, let etag = http.value(forHTTPHeaderField: "ETag") {
                cacheLock.lock()
                etagCache[cacheKey] = etag
                bodyCache[cacheKey] = data
                cacheLock.unlock()
            }
            return data
        } catch let error as APIError {
            throw error
        } catch {
            throw APIError.network(error.localizedDescription)
        }
    }

    private func get<T: Decodable>(_ path: String, query: [URLQueryItem] = []) async throws -> T {
        let data = try await perform("GET", path, query: query)
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw APIError.decoding(String(String(describing: error).prefix(160)))
        }
    }

    /// 日志 / 产物会 302 跳到 Azure，带 Token 跟过去会 401，必须两步走
    private func download(_ path: String) async throws -> Data {
        guard let token = token, !token.isEmpty else { throw APIError.noToken }
        var req = URLRequest(url: try makeURL(path))
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        req.setValue("BuildEye/4.0", forHTTPHeaderField: "User-Agent")

        let config = URLSessionConfiguration.default
        let noRedirect = URLSession(configuration: config, delegate: NoRedirectKeeper(), delegateQueue: nil)

        let (data, response) = try await noRedirect.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw APIError.network("没有收到响应")
        }
        if (300..<400).contains(http.statusCode),
           let location = http.value(forHTTPHeaderField: "Location"),
           let url = URL(string: location) {
            let (blob, blobResponse) = try await plainSession.data(from: url)
            guard let blobHTTP = blobResponse as? HTTPURLResponse,
                  (200..<300).contains(blobHTTP.statusCode) else {
                throw APIError.http((blobResponse as? HTTPURLResponse)?.statusCode ?? 0, "下载跳转失败")
            }
            return blob
        }
        guard (200..<300).contains(http.statusCode) else {
            throw APIError.http(http.statusCode, String((String(data: data, encoding: .utf8) ?? "").prefix(120)))
        }
        return data
    }

    // MARK: 账号

    func meWithScopes() async throws -> (login: String, scopes: String) {
        guard let token = token, !token.isEmpty else { throw APIError.noToken }
        var req = URLRequest(url: try makeURL("/user"))
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("BuildEye/4.0", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else { throw APIError.network("没有响应") }
        guard (200..<300).contains(http.statusCode) else {
            throw APIError.http(http.statusCode, String((String(data: data, encoding: .utf8) ?? "").prefix(120)))
        }
        let user = try decoder.decode(GHUser.self, from: data)
        return (user.login ?? "", http.value(forHTTPHeaderField: "X-OAuth-Scopes") ?? "")
    }

    func userRepos() async throws -> [GHRepo] {
        try await get("/user/repos", query: [
            URLQueryItem(name: "affiliation", value: "owner,collaborator"),
            URLQueryItem(name: "sort", value: "pushed"),
            URLQueryItem(name: "direction", value: "desc"),
            URLQueryItem(name: "per_page", value: "100")
        ])
    }

    // MARK: 构建

    func workflowCount(repo: String) async throws -> Int {
        let list: GHWorkflowList = try await get("/repos/\(repo)/actions/workflows",
                                                  query: [URLQueryItem(name: "per_page", value: "1")])
        return list.totalCount ?? 0
    }

    func runs(repo: String, perPage: Int = 8) async throws -> [GHRun] {
        let list: GHRunList = try await get("/repos/\(repo)/actions/runs",
                                            query: [URLQueryItem(name: "per_page", value: "\(perPage)")])
        return list.workflowRuns ?? []
    }

    func run(repo: String, id: Int64) async throws -> GHRun {
        try await get("/repos/\(repo)/actions/runs/\(id)")
    }

    func jobs(repo: String, runID: Int64) async throws -> [GHJob] {
        let list: GHJobList = try await get("/repos/\(repo)/actions/runs/\(runID)/jobs",
                                            query: [URLQueryItem(name: "per_page", value: "20")])
        return list.jobs ?? []
    }

    func artifacts(repo: String, runID: Int64) async throws -> [GHArtifact] {
        let list: GHArtifactList = try await get("/repos/\(repo)/actions/runs/\(runID)/artifacts",
                                                 query: [URLQueryItem(name: "per_page", value: "30")])
        return list.artifacts ?? []
    }

    func artifactZip(repo: String, artifactID: Int64) async throws -> Data {
        try await download("/repos/\(repo)/actions/artifacts/\(artifactID)/zip")
    }

    func jobLog(repo: String, jobID: Int64) async throws -> Data {
        try await download("/repos/\(repo)/actions/jobs/\(jobID)/logs")
    }

    /// 查剩余 API 额度（这个接口本身不计入额度）
    func rateLimit() async throws -> (limit: Int, remaining: Int) {
        let result: GHRateLimit = try await get("/rate_limit")
        return (result.resources?.core?.limit ?? 0, result.resources?.core?.remaining ?? 0)
    }

    /// workflow 自己上报的进度（commit status，context = build/progress）
    func selfReported(repo: String, ref: String) async throws -> GHStatus? {
        let combined: GHCombinedStatus = try await get("/repos/\(repo)/commits/\(ref)/status")
        return (combined.statuses ?? []).first { ($0.context ?? "") == "build/progress" }
    }
}

final class NoRedirectKeeper: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession,
                    task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
