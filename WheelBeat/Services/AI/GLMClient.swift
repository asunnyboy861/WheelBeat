import Foundation

final class GLMClient {
    static let shared = GLMClient()

    private let proxyURL = URL(string: "https://cramjam-api.calcs.top")!
    private let proxyFallbackURL = URL(string: "https://cramjam-proxy.iocompile67692.workers.dev")!
    private let model = "glm-5.3-flash"
    private let appId = "wheelbeat"

    private var proxyDevKey: String? {
        guard let url = Bundle.main.url(forResource: "GLMProxySecret", withExtension: "txt"),
              let raw = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    var hasDevKey: Bool { proxyDevKey != nil }

    private var userId: String {
        if let id = KeychainHelper.readString(account: "proxy_user_id") { return id }
        let id = UUID().uuidString
        KeychainHelper.saveString(id, account: "proxy_user_id")
        return id
    }

    private var session: URLSession {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 90
        cfg.timeoutIntervalForResource = 120
        cfg.waitsForConnectivity = false
        return URLSession(configuration: cfg)
    }

    func chat(messages: [[String: Any]], maxTokens: Int = 8192, thinkingLevel: String = "low", jsonMode: Bool = true, appTransaction: String?) async throws -> String {
        var payload: [String: Any] = [
            "model": model,
            "messages": messages,
            "thinking": ["level": thinkingLevel],
            "max_tokens": maxTokens,
            "temperature": 0.2
        ]
        if jsonMode {
            payload["response_format"] = ["type": "json_object"]
        }
        var body: [String: Any] = [
            "appId": appId,
            "userId": userId,
            "payload": payload
        ]
        if let appTransaction, !appTransaction.isEmpty {
            body["appTransaction"] = appTransaction
        } else if let devKey = proxyDevKey {
            body["devKey"] = devKey
        } else {
            throw AIError.glmNotEntitled(detail: "no_credential")
        }
        return try await sendWithFallback(payload: body)
    }

    func chatWithImage(base64JPEG: String, systemPrompt: String, userText: String, maxTokens: Int = 8192, appTransaction: String?) async throws -> String {
        let content: [[String: Any]] = [
            ["type": "text", "text": systemPrompt + (userText.isEmpty ? "" : "\n\(userText)")],
            ["type": "image_url", "image_url": ["url": "data:image/jpeg;base64,\(base64JPEG)"]]
        ]
        return try await chat(messages: [["role": "user", "content": content]], maxTokens: maxTokens, thinkingLevel: "low", jsonMode: true, appTransaction: appTransaction)
    }

    private func sendWithFallback(payload: [String: Any]) async throws -> String {
        do {
            return try await send(url: proxyURL, payload: payload)
        } catch let error as AIError {
            switch error {
            case .glmBadResponse, .glmInvalidResponse, .network:
                return try await send(url: proxyFallbackURL, payload: payload)
            default:
                throw error
            }
        } catch {
            return try await send(url: proxyFallbackURL, payload: payload)
        }
    }

    private func send(url: URL, payload: [String: Any]) async throws -> String {
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 90
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("WheelBeat/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: req)
        } catch {
            throw AIError.network
        }
        guard let http = response as? HTTPURLResponse else { throw AIError.glmBadResponse }
        switch http.statusCode {
        case 200:
            guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let choices = json["choices"] as? [[String: Any]],
                  let message = choices.first?["message"] as? [String: Any],
                  let content = message["content"] as? String, !content.isEmpty else {
                throw AIError.glmInvalidResponse
            }
            if let finish = choices.first?["finish_reason"] as? String, finish == "length" {
                throw AIError.validationFailed("truncated")
            }
            return content
        case 401:
            var detail: String?
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                detail = json["detail"] as? String
            }
            throw AIError.glmNotEntitled(detail: detail)
        case 429:
            let retry = http.value(forHTTPHeaderField: "Retry-After").flatMap { TimeInterval($0) }
            throw AIError.glmRateLimited(retryAfter: retry)
        case 400:
            throw AIError.glmBadRequest
        default:
            throw AIError.glmBadResponse
        }
    }
}
