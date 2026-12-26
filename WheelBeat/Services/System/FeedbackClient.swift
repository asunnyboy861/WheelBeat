import Foundation

struct FeedbackRequest: Codable {
    let name: String
    let email: String
    let subject: String
    let message: String
    let app_name: String
}

private struct FeedbackResponse: Codable {
    let success: Bool?
    let id: Int?
    let error: String?
}

enum FeedbackError: LocalizedError {
    case invalidURL
    case server(String)
    case badResponse
    case network

    var errorDescription: String? {
        switch self {
        case .invalidURL: return String(localized: "The feedback service is not configured.")
        case .server(let message): return message
        case .badResponse: return String(localized: "Something went wrong. Please try again.")
        case .network: return String(localized: "No connection. Check your network and try again.")
        }
    }
}

final class FeedbackClient {
    static let shared = FeedbackClient()
    private let baseURL = URL(string: "https://msg.calcs.top")!

    private init() {}

    func send(name: String, email: String, subject: String, message: String, appName: String = "WheelBeat") async throws -> Int? {
        let url = baseURL.appendingPathComponent("api/feedback")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 30
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("WheelBeat/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
        let body = FeedbackRequest(name: name, email: email, subject: subject, message: message, app_name: appName)
        req.httpBody = try JSONEncoder().encode(body)
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: req)
        } catch {
            throw FeedbackError.network
        }
        guard let http = response as? HTTPURLResponse else { throw FeedbackError.badResponse }
        let decoded = try? JSONDecoder().decode(FeedbackResponse.self, from: data)
        if (200..<300).contains(http.statusCode) {
            if decoded?.success == false {
                throw FeedbackError.server(decoded?.error ?? String(localized: "Something went wrong. Please try again."))
            }
            return decoded?.id
        }
        if let message = decoded?.error, !message.isEmpty {
            throw FeedbackError.server(message)
        }
        throw FeedbackError.badResponse
    }
}
