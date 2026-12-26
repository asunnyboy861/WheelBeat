import Foundation

struct AIRouterInputs: Sendable {
    var isPro: Bool
    var byoEnabled: Bool
    var appleOnDeviceAvailable: Bool
    var pccAvailable: Bool
    var pccLimitReached: Bool
    var freeQuickRemaining: Int
    var freePlaylistRemaining: Int
}

struct AIRouter: Sendable {
    func backend(for task: AITask, _ x: AIRouterInputs) -> AIBackend? {
        if x.byoEnabled { return .byo }
        switch task {
        case .quickFix:
            if x.appleOnDeviceAvailable, x.isPro || x.freeQuickRemaining > 0 { return .appleOnDevice }
            if x.isPro { return .glmHosted }
            return nil
        case .batchLibrary:
            return x.isPro ? .glmHosted : nil
        case .smartPlaylist:
            if x.appleOnDeviceAvailable, x.isPro || x.freePlaylistRemaining > 0 { return .appleOnDevice }
            if x.isPro { return .glmHosted }
            return nil
        case .coverOCR:
            if x.isPro { return .glmHosted }
            return x.appleOnDeviceAvailable ? .appleOnDevice : nil
        case .duplicateReview:
            guard x.isPro else { return nil }
            return .glmHosted
        }
    }
}

struct AIFixResult: Identifiable, Equatable {
    let id: String
    var title: String?
    var artist: String?
    var album: String?
    var trackNo: Int?
    var genre: String?
    var year: Int?
    var confidence: Double
    var needsReview: Bool
    var reason: String
}

enum ResponseValidator {
    private struct RawFix: Decodable {
        let id: String
        let title: String?
        let artist: String?
        let album: String?
        let trackNo: Int?
        let genre: String?
        let year: Int?
        let confidence: Double?
        let needsReview: Bool?
        let reason: String?
    }

    private struct RawWrapper: Decodable {
        let fixes: [RawFix]?
    }

    static func stripCodeFences(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("```") {
            if let firstNewline = text.firstIndex(of: "\n") {
                text = String(text[text.index(after: firstNewline)...])
            }
            if let range = text.range(of: "```", options: .backwards) {
                text = String(text[..<range.lowerBound])
            }
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func clampString(_ value: String?, maxLength: Int) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        return String(trimmed.prefix(maxLength))
    }

    static func validateFixes(rawJSON: String, allowedIDs: Set<String>) -> [AIFixResult] {
        let cleaned = stripCodeFences(rawJSON)
        guard let data = cleaned.data(using: .utf8) else { return [] }
        guard let wrapper = try? JSONDecoder().decode(RawWrapper.self, from: data) else { return [] }
        let fixes = wrapper.fixes ?? []
        var seen = Set<String>()
        var results: [AIFixResult] = []
        let maxYear = Calendar.current.component(.year, from: Date()) + 1
        for fix in fixes {
            guard allowedIDs.contains(fix.id), !seen.contains(fix.id) else { continue }
            seen.insert(fix.id)
            var trackNo: Int?
            if let raw = fix.trackNo, raw >= 1, raw <= 999 { trackNo = raw }
            var year: Int?
            if let raw = fix.year, raw >= 1800, raw <= maxYear { year = raw }
            var confidence = fix.confidence ?? 0
            confidence = min(max(confidence, 0), 1)
            let needsReview = fix.needsReview ?? (confidence < 0.9)
            results.append(AIFixResult(
                id: fix.id,
                title: clampString(fix.title, maxLength: 200),
                artist: clampString(fix.artist, maxLength: 200),
                album: clampString(fix.album, maxLength: 200),
                trackNo: trackNo,
                genre: clampString(fix.genre, maxLength: 60),
                year: year,
                confidence: confidence,
                needsReview: needsReview,
                reason: clampString(fix.reason, maxLength: 240) ?? ""
            ))
        }
        return results
    }

    static func validatePlan(rawJSON: String, allowedIDs: Set<String>) -> SmartPlaylistPlan? {
        let cleaned = stripCodeFences(rawJSON)
        guard let data = cleaned.data(using: .utf8), let plan = try? JSONDecoder().decode(SmartPlaylistPlan.self, from: data) else { return nil }
        let ids = plan.trackIds.filter { allowedIDs.contains($0) }
        let name = plan.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let safeName = name.isEmpty ? "Smart Playlist" : String(name.prefix(60))
        let safeReason = String(plan.reason.prefix(240))
        return SmartPlaylistPlan(name: safeName, trackIds: ids, reason: safeReason)
    }
}

final class FreeQuotaStore {
    static let shared = FreeQuotaStore()
    private let defaults = UserDefaults.standard

    private var todayKey: String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }

    private func resetIfNeeded() {
        if defaults.string(forKey: "wb.freeQuotaDate") != todayKey {
            defaults.set(todayKey, forKey: "wb.freeQuotaDate")
            defaults.set(0, forKey: "wb.freeQuickUsed")
            defaults.set(0, forKey: "wb.freePlaylistUsed")
        }
    }

    let quickLimit = 15
    let playlistLimit = 3

    var quickRemaining: Int {
        resetIfNeeded()
        return max(0, quickLimit - defaults.integer(forKey: "wb.freeQuickUsed"))
    }

    var playlistRemaining: Int {
        resetIfNeeded()
        return max(0, playlistLimit - defaults.integer(forKey: "wb.freePlaylistUsed"))
    }

    func consumeQuick(_ count: Int = 1) -> Bool {
        resetIfNeeded()
        let used = defaults.integer(forKey: "wb.freeQuickUsed")
        guard used + count <= quickLimit else { return false }
        defaults.set(used + count, forKey: "wb.freeQuickUsed")
        return true
    }

    func consumePlaylist() -> Bool {
        resetIfNeeded()
        let used = defaults.integer(forKey: "wb.freePlaylistUsed")
        guard used < playlistLimit else { return false }
        defaults.set(used + 1, forKey: "wb.freePlaylistUsed")
        return true
    }

    func reset() {
        defaults.set(0, forKey: "wb.freeQuickUsed")
        defaults.set(0, forKey: "wb.freePlaylistUsed")
    }
}
