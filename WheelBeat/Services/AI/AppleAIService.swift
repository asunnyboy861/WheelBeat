import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

enum AIError: LocalizedError {
    case appleUnavailable
    case appleQuotaReached
    case glmNotEntitled(detail: String?)
    case glmRateLimited(retryAfter: TimeInterval?)
    case glmInvalidResponse
    case glmBadResponse
    case glmBadRequest
    case byoNotConfigured
    case byoHTTPFailure(status: Int)
    case network
    case validationFailed(String)

    var errorDescription: String? {
        switch self {
        case .appleUnavailable:
            return String(localized: "On-device AI isn't available on this device. Add your own key in Settings or use Pro cloud AI.")
        case .appleQuotaReached:
            return String(localized: "Today's on-device AI quota is used up. Your music keeps playing.")
        case .glmNotEntitled(let detail):
            if detail == "no_credential" {
                return String(localized: "Cloud AI needs WheelBeat Pro or your own API key.")
            }
            return String(localized: "We couldn't verify your Pro subscription. Try Restore Purchases or contact support.")
        case .glmRateLimited:
            return String(localized: "AI is cooling down for a minute. Your music keeps playing.")
        case .glmInvalidResponse:
            return String(localized: "The AI service returned an unexpected answer. Nothing was changed.")
        case .glmBadResponse:
            return String(localized: "The AI service is unavailable right now. Try again in a moment.")
        case .glmBadRequest:
            return String(localized: "The AI request couldn't be processed. Nothing was changed.")
        case .byoNotConfigured:
            return String(localized: "Add your API key in Settings → AI Engine to use your own model.")
        case .byoHTTPFailure(let status):
            if status == 401 || status == 403 {
                return String(localized: "Your API key was rejected. Check the key in Settings.")
            }
            if status == 429 {
                return String(localized: "Your AI provider is rate limiting requests. Try again shortly.")
            }
            return String(localized: "Your AI provider returned an error (HTTP \(status)). Check the model name and key.")
        case .network:
            return String(localized: "No connection. On-device fixes still work.")
        case .validationFailed(let reason):
            return String(localized: "AI response was rejected by safety checks: \(reason)")
        }
    }
}

@MainActor
final class AppleAIService {
    static let shared = AppleAIService()

    private init() {}

    var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            if case .available = SystemLanguageModel.default.availability { return true }
        }
        #endif
        return false
    }

    var availabilityDescription: String {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available: return String(localized: "Ready on this iPhone")
            case .unavailable(.deviceNotEligible): return String(localized: "This device doesn't support Apple Intelligence")
            case .unavailable(.appleIntelligenceNotEnabled): return String(localized: "Turn on Apple Intelligence in Settings")
            case .unavailable(.modelNotReady): return String(localized: "Apple Intelligence model is still preparing")
            case .unavailable: return String(localized: "Apple Intelligence is unavailable")
            }
        }
        #endif
        return String(localized: "Requires iOS 26+ and Apple Intelligence")
    }

    func respond(system: String, user: String) async throws -> String {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            guard case .available = SystemLanguageModel.default.availability else { throw AIError.appleUnavailable }
            let session = LanguageModelSession(instructions: system)
            let response = try await session.respond(to: user)
            return response.content
        }
        #endif
        throw AIError.appleUnavailable
    }
}
