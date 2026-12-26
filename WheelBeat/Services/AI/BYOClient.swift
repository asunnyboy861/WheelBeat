import Foundation

enum BYOProviderKind: String, Codable, CaseIterable, Identifiable {
    case glm, openAI, anthropic, gemini, deepSeek, custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .glm: return "GLM (Z.ai / BigModel)"
        case .openAI: return "OpenAI"
        case .anthropic: return "Anthropic Claude"
        case .gemini: return "Google Gemini"
        case .deepSeek: return "DeepSeek"
        case .custom: return "Custom (OpenAI compatible)"
        }
    }

    var defaultBaseURL: String {
        switch self {
        case .glm: return "https://api.z.ai/api/paas/v4"
        case .openAI: return "https://api.openai.com/v1"
        case .anthropic: return "https://api.anthropic.com/v1"
        case .gemini: return "https://generativelanguage.googleapis.com/v1beta"
        case .deepSeek: return "https://api.deepseek.com"
        case .custom: return ""
        }
    }

    var defaultModel: String {
        switch self {
        case .glm: return "glm-5.3-flash"
        case .openAI: return "gpt-4o-mini"
        case .anthropic: return "claude-3-5-haiku-latest"
        case .gemini: return "gemini-2.0-flash"
        case .deepSeek: return "deepseek-chat"
        case .custom: return ""
        }
    }

    var suggestedModels: [String] {
        switch self {
        case .glm: return ["glm-5.3-flash", "glm-5.3", "glm-4.6-flash"]
        case .openAI: return ["gpt-4o-mini", "gpt-4o", "gpt-4.1-mini"]
        case .anthropic: return ["claude-3-5-haiku-latest", "claude-3-5-sonnet-latest", "claude-sonnet-4-20250514"]
        case .gemini: return ["gemini-2.0-flash", "gemini-2.5-flash", "gemini-2.5-pro"]
        case .deepSeek: return ["deepseek-chat", "deepseek-reasoner"]
        case .custom: return []
        }
    }
}

struct BYOConfig: Codable, Equatable {
    var provider: BYOProviderKind = .glm
    var baseURL: String = BYOProviderKind.glm.defaultBaseURL
    var model: String = BYOProviderKind.glm.defaultModel
    var supportsJSONMode: Bool = true
    var enabled: Bool = false
}

final class BYOStore {
    static let shared = BYOStore()
    private let configKey = "wb.byoConfig"
    private let keyAccount = "byo_api_key"

    private init() {}

    var config: BYOConfig {
        get {
            guard let data = UserDefaults.standard.data(forKey: configKey),
                  let decoded = try? JSONDecoder().decode(BYOConfig.self, from: data) else {
                return BYOConfig()
            }
            return decoded
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                UserDefaults.standard.set(data, forKey: configKey)
            }
        }
    }

    var apiKey: String? {
        get {
            guard let value = KeychainHelper.readString(account: keyAccount), !value.isEmpty else { return nil }
            return value
        }
        set {
            if let value = newValue?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty {
                KeychainHelper.saveString(value, account: keyAccount)
            } else {
                KeychainHelper.delete(account: keyAccount)
            }
        }
    }

    var isConfigured: Bool {
        let c = config
        return c.enabled && apiKey != nil && !c.baseURL.trimmingCharacters(in: .whitespaces).isEmpty && !c.model.trimmingCharacters(in: .whitespaces).isEmpty
    }

    func clearKey() {
        apiKey = nil
        var c = config
        c.enabled = false
        config = c
    }
}

enum BYOClient {
    static func complete(config: BYOConfig, apiKey: String, system: String, user: String, imageBase64: String?) async throws -> String {
        switch config.provider {
        case .openAI, .deepSeek, .glm, .custom:
            return try await openAICompatible(config: config, apiKey: apiKey, system: system, user: user, imageBase64: imageBase64)
        case .anthropic:
            return try await anthropic(config: config, apiKey: apiKey, system: system, user: user, imageBase64: imageBase64)
        case .gemini:
            return try await gemini(config: config, apiKey: apiKey, system: system, user: user, imageBase64: imageBase64)
        }
    }

    private static func endpoint(base: String, suffix: String) -> URL? {
        let trimmed = base.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        if trimmed.hasSuffix(suffix) { return URL(string: trimmed) }
        return URL(string: trimmed + suffix)
    }

    private static func openAICompatible(config: BYOConfig, apiKey: String, system: String, user: String, imageBase64: String?) async throws -> String {
        guard let url = endpoint(base: config.baseURL, suffix: "/chat/completions") else { throw AIError.byoNotConfigured }
        var messages: [[String: Any]] = [["role": "system", "content": system]]
        if let imageBase64 {
            messages.append(["role": "user", "content": [
                ["type": "text", "text": user],
                ["type": "image_url", "image_url": ["url": "data:image/jpeg;base64,\(imageBase64)"]]
            ]])
        } else {
            messages.append(["role": "user", "content": user])
        }
        var body: [String: Any] = [
            "model": config.model,
            "messages": messages,
            "temperature": 0.2,
            "max_tokens": imageBase64 == nil ? 4096 : 8192
        ]
        if config.supportsJSONMode { body["response_format"] = ["type": "json_object"] }
        if config.provider == .glm { body["thinking"] = ["level": "low"] }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 60
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse else { throw AIError.glmBadResponse }
        guard (200..<300).contains(http.statusCode) else {
            throw AIError.byoHTTPFailure(status: http.statusCode)
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = message["content"] as? String, !content.isEmpty else {
            throw AIError.glmInvalidResponse
        }
        return content
    }

    private static func anthropic(config: BYOConfig, apiKey: String, system: String, user: String, imageBase64: String?) async throws -> String {
        guard let url = endpoint(base: config.baseURL, suffix: "/messages") else { throw AIError.byoNotConfigured }
        var content: [[String: Any]] = [["type": "text", "text": user]]
        if let imageBase64 {
            content.append(["type": "image", "source": ["type": "base64", "media_type": "image/jpeg", "data": imageBase64]])
        }
        let body: [String: Any] = [
            "model": config.model,
            "max_tokens": imageBase64 == nil ? 4096 : 8192,
            "system": system,
            "messages": [["role": "user", "content": content]]
        ]
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 60
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw AIError.byoHTTPFailure(status: (resp as? HTTPURLResponse)?.statusCode ?? 0)
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let blocks = json["content"] as? [[String: Any]],
              let text = blocks.first(where: { $0["type"] as? String == "text" })?["text"] as? String, !text.isEmpty else {
            throw AIError.glmInvalidResponse
        }
        return text
    }

    private static func gemini(config: BYOConfig, apiKey: String, system: String, user: String, imageBase64: String?) async throws -> String {
        let base = config.baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        let model = config.model.trimmingCharacters(in: .whitespaces)
        guard let url = URL(string: "\(base)/models/\(model):generateContent?key=\(apiKey)") else { throw AIError.byoNotConfigured }
        var parts: [[String: Any]] = [["text": user]]
        if let imageBase64 {
            parts.append(["inline_data": ["mime_type": "image/jpeg", "data": imageBase64]])
        }
        var generationConfig: [String: Any] = ["temperature": 0.2, "maxOutputTokens": imageBase64 == nil ? 4096 : 8192]
        if config.supportsJSONMode { generationConfig["responseMimeType"] = "application/json" }
        let body: [String: Any] = [
            "systemInstruction": ["parts": [["text": system]]],
            "contents": [["role": "user", "parts": parts]],
            "generationConfig": generationConfig
        ]
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 60
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw AIError.byoHTTPFailure(status: (resp as? HTTPURLResponse)?.statusCode ?? 0)
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = json["candidates"] as? [[String: Any]],
              let content = candidates.first?["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]],
              let text = parts.first?["text"] as? String, !text.isEmpty else {
            throw AIError.glmInvalidResponse
        }
        return text
    }

    static func testConnection(config: BYOConfig, apiKey: String) async throws -> String {
        let response = try await complete(config: config, apiKey: apiKey, system: "You are a connection tester. Reply with JSON only.", user: "Return exactly {\"ok\":true} and nothing else.", imageBase64: nil)
        let cleaned = response.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty { throw AIError.glmInvalidResponse }
        return cleaned
    }
}
