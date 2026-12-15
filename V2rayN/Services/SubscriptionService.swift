import Foundation

enum SubscriptionServiceError: LocalizedError {
    case invalidResponse(statusCode: Int)
    case emptyBody

    var errorDescription: String? {
        switch self {
        case .invalidResponse(let statusCode):
            return "订阅请求失败，HTTP \(statusCode)"
        case .emptyBody:
            return "订阅内容为空"
        }
    }
}

/// Fetches and refreshes subscriptions.
enum SubscriptionService {

    static func fetchNodes(from url: URL) async throws -> [ProxyNode] {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue("V2rayN-iOS/1.0", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)

        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw SubscriptionServiceError.invalidResponse(statusCode: http.statusCode)
        }

        let body = String(data: data, encoding: .utf8)
            ?? String(decoding: data, as: UTF8.self)

        guard !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw SubscriptionServiceError.emptyBody
        }

        return SubscriptionParser.parse(body)
    }
}
