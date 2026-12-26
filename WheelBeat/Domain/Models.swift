import Foundation

struct Track: Identifiable, Codable, Equatable, Hashable {
    var id: String
    var fileName: String
    var relativePath: String
    var contentHash: String
    var format: String
    var duration: Double
    var sampleRate: Double?
    var bitrate: Int?
    var folder: String
    var fileTitle: String?
    var fileArtist: String?
    var fileAlbum: String?
    var fileTrackNo: Int?
    var fileGenre: String?
    var fileYear: Int?
    var displayTitle: String?
    var displayArtist: String?
    var displayAlbum: String?
    var displayTrackNo: Int?
    var displayGenre: String?
    var displayYear: Int?
    var artworkFileName: String?
    var hasEmbeddedArt: Bool
    var waveformFileName: String?
    var needsReview: Bool
    var aiState: String
    var isAudiobook: Bool
    var playCount: Int
    var lastPlayedAt: Double?
    var createdAt: Double
    var updatedAt: Double
    var isDemo: Bool

    init(
        id: String = UUID().uuidString,
        fileName: String,
        relativePath: String,
        contentHash: String,
        format: String,
        duration: Double,
        sampleRate: Double? = nil,
        bitrate: Int? = nil,
        folder: String = "",
        fileTitle: String? = nil,
        fileArtist: String? = nil,
        fileAlbum: String? = nil,
        fileTrackNo: Int? = nil,
        fileGenre: String? = nil,
        fileYear: Int? = nil,
        displayTitle: String? = nil,
        displayArtist: String? = nil,
        displayAlbum: String? = nil,
        displayTrackNo: Int? = nil,
        displayGenre: String? = nil,
        displayYear: Int? = nil,
        artworkFileName: String? = nil,
        hasEmbeddedArt: Bool = false,
        waveformFileName: String? = nil,
        needsReview: Bool = false,
        aiState: String = "none",
        isAudiobook: Bool = false,
        playCount: Int = 0,
        lastPlayedAt: Double? = nil,
        createdAt: Double = Date().timeIntervalSince1970,
        updatedAt: Double = Date().timeIntervalSince1970,
        isDemo: Bool = false
    ) {
        self.id = id
        self.fileName = fileName
        self.relativePath = relativePath
        self.contentHash = contentHash
        self.format = format
        self.duration = duration
        self.sampleRate = sampleRate
        self.bitrate = bitrate
        self.folder = folder
        self.fileTitle = fileTitle
        self.fileArtist = fileArtist
        self.fileAlbum = fileAlbum
        self.fileTrackNo = fileTrackNo
        self.fileGenre = fileGenre
        self.fileYear = fileYear
        self.displayTitle = displayTitle
        self.displayArtist = displayArtist
        self.displayAlbum = displayAlbum
        self.displayTrackNo = displayTrackNo
        self.displayGenre = displayGenre
        self.displayYear = displayYear
        self.artworkFileName = artworkFileName
        self.hasEmbeddedArt = hasEmbeddedArt
        self.waveformFileName = waveformFileName
        self.needsReview = needsReview
        self.aiState = aiState
        self.isAudiobook = isAudiobook
        self.playCount = playCount
        self.lastPlayedAt = lastPlayedAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.isDemo = isDemo
    }

    var title: String {
        if let t = displayTitle, !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return t }
        if let t = fileTitle, !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return t }
        return (fileName as NSString).deletingPathExtension
    }

    var artist: String {
        if let a = displayArtist, !a.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return a }
        if let a = fileArtist, !a.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return a }
        return ""
    }

    var album: String {
        if let a = displayAlbum, !a.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return a }
        if let a = fileAlbum, !a.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return a }
        return ""
    }

    var albumArtist: String { artist }

    var trackNo: Int? { displayTrackNo ?? fileTrackNo }
    var genre: String { displayGenre ?? fileGenre ?? "" }
    var year: Int? { displayYear ?? fileYear }

    var artistDisplay: String { artist.isEmpty ? String(localized: "Unknown Artist") : artist }
    var albumDisplay: String { album.isEmpty ? String(localized: "Unknown Album") : album }

    var durationText: String {
        let total = max(0, Int(duration.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

struct LoopRegionValue: Equatable, Codable, Sendable {
    var a: Double
    var b: Double
}

struct LoopRegionRecord: Identifiable, Codable, Equatable {
    var id: String
    var trackID: String
    var label: String
    var startSec: Double
    var endSec: Double
    var loopCount: Int
    var gapSec: Double
    var rate: Double
    var colorHex: String
    var sortOrder: Int
    var createdAt: Double
    var updatedAt: Double

    init(id: String = UUID().uuidString, trackID: String, label: String, startSec: Double, endSec: Double, loopCount: Int = 0, gapSec: Double = 0, rate: Double = 1.0, colorHex: String = "#FF6A1A", sortOrder: Int = 0, createdAt: Double = Date().timeIntervalSince1970, updatedAt: Double = Date().timeIntervalSince1970) {
        self.id = id
        self.trackID = trackID
        self.label = label
        self.startSec = startSec
        self.endSec = endSec
        self.loopCount = loopCount
        self.gapSec = gapSec
        self.rate = rate
        self.colorHex = colorHex
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

struct Playlist: Identifiable, Codable, Equatable, Hashable {
    var id: String
    var name: String
    var kind: String
    var createdAt: Double
    var updatedAt: Double
}

struct TrackFixSnapshot: Codable, Equatable {
    var title: String
    var artist: String
    var album: String
    var trackNo: Int?
    var genre: String?
    var year: Int?
}

struct TrackFixSuggestion: Identifiable, Codable, Equatable {
    var id: String
    var trackID: String
    var before: TrackFixSnapshot
    var after: TrackFixSnapshot
    var confidence: Double
    var needsReview: Bool
    var reason: String
    var source: String
    var applied: Bool
}

struct AISuggestionRecord: Identifiable, Codable, Equatable {
    var id: String
    var trackID: String
    var batchID: String
    var source: String
    var providerModel: String?
    var beforeJSON: String
    var suggestionJSON: String
    var confidence: Double
    var needsReview: Bool
    var state: String
    var cacheKey: String?
    var createdAt: Double
    var appliedAt: Double?
}

struct TrackFixInput: Codable, Sendable {
    let id: String
    let fileName: String
    let folder: String
    let title: String
    let artist: String
    let album: String
    let trackNo: Int?
    let duration: Double
    let ocr: String?
}

struct SmartPlaylistCandidate: Codable, Sendable {
    let id: String
    let title: String
    let artist: String
    let album: String
    let genre: String?
    let year: Int?
    let duration: Double
}

struct SmartPlaylistPlan: Codable, Sendable {
    let name: String
    let trackIds: [String]
    let reason: String
}

enum LoopTapResult: Equatable {
    case setA(TimeInterval)
    case setB(TimeInterval)
    case invalidB
    case cleared
}

enum PlaybackState: Equatable {
    case empty
    case stopped
    case paused
    case playing
}

enum RepeatMode: String, CaseIterable, Codable {
    case off
    case all
    case one
}

enum AITask: Sendable {
    case quickFix
    case batchLibrary
    case smartPlaylist
    case coverOCR
    case duplicateReview
}

enum AIBackend: String, Sendable {
    case appleOnDevice
    case applePCC
    case glmHosted
    case byo

    var displayName: String {
        switch self {
        case .appleOnDevice: return "On-device"
        case .applePCC: return "Private Cloud"
        case .glmHosted: return "GLM-5.3-Flash"
        case .byo: return "Your key"
        }
    }
}

enum ImportSkipReason: String, Codable, Sendable {
    case unsupported = "Unsupported format"
    case drmProtected = "DRM protected"
    case corrupt = "Corrupt file"
    case notPlayable = "Not playable"
    case noSpace = "Not enough space"
    case copyFailed = "Copy failed"
}

struct ImportSkippedItem: Identifiable, Codable, Equatable, Sendable {
    var id: String = UUID().uuidString
    let name: String
    let reason: ImportSkipReason
}

struct ImportReport: Equatable, Sendable {
    var added: Int = 0
    var duplicates: Int = 0
    var skipped: [ImportSkippedItem] = []
    var needsAICount: Int = 0
    var addedTrackIDs: [String] = []
    var folderCount: Int = 0
}

struct ImportProgress: Equatable, Sendable {
    var completed: Int
    var total: Int
    var currentName: String
    var isRunning: Bool
}

struct PlaybackStateRecord: Codable, Equatable {
    var trackID: String?
    var position: Double
    var queueIDs: [String]
    var loop: LoopRegionValue?
}

enum SkinID: String, CaseIterable, Identifiable, Codable {
    case silverClassic, graphiteClassic, sunrise, cassetteDeck, compactDisc, pocketDisc
    case boombox, vinylTable, receiver, neonEQ, splitFlap, modernGlass

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .silverClassic: return String(localized: "Silver Classic")
        case .graphiteClassic: return String(localized: "Graphite Classic")
        case .sunrise: return String(localized: "Sunrise")
        case .cassetteDeck: return String(localized: "Cassette Deck")
        case .compactDisc: return String(localized: "Compact Disc")
        case .pocketDisc: return String(localized: "Pocket Disc")
        case .boombox: return String(localized: "Boombox")
        case .vinylTable: return String(localized: "Vinyl Table")
        case .receiver: return String(localized: "Receiver")
        case .neonEQ: return String(localized: "Neon EQ")
        case .splitFlap: return String(localized: "Split-Flap")
        case .modernGlass: return String(localized: "Modern Glass")
        }
    }
}
