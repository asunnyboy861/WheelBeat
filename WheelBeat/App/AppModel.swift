import Foundation
import SwiftUI
import Combine

enum WBConstants {
    static let supportURL = URL(string: "https://asunnyboy861.github.io/WheelBeat/support.html")!
    static let privacyURL = URL(string: "https://asunnyboy861.github.io/WheelBeat/privacy.html")!
    static let termsURL = URL(string: "https://asunnyboy861.github.io/WheelBeat/terms.html")!
    static let manageSubscriptionsURL = URL(string: "https://apps.apple.com/account/subscriptions")!
    static let feedbackBackendHost = "msg.calcs.top"
}

@MainActor
final class AppModel: ObservableObject {
    let db: AppDatabase
    let fileStore: FileStore
    let importer: ImportCoordinator
    let player: PlayerController
    let purchase = PurchaseManager.shared

    @Published var tracks: [Track] = []
    @Published var playlists: [Playlist] = []
    @Published var importProgress: ImportProgress?
    @Published var importReport: ImportReport?
    @Published var showImporter = false
    @Published var showImportReport = false
    @Published var showNowPlaying = false
    @Published var showLoopStudio = false
    @Published var showPaywall = false
    @Published var showDoctor = false
    @Published var paywallReason: String?
    @Published var selectedSkin: SkinID = .silverClassic
    @Published var undoMessage: String?
    @Published var globalError: String?
    @Published var aiConsentGranted: Bool
    @Published var isPreparingDemo = false

    private var undoAction: (() -> Void)?
    private var undoTask: Task<Void, Never>?
    private var pendingDeleteTokens: [String: String] = [:]
    private var didRestoreSession = false
    private var cancellables = Set<AnyCancellable>()

    init() {
        do {
            let store = try FileStore()
            let database = try AppDatabase(path: store.databaseURL.path)
            self.fileStore = store
            self.db = database
            self.importer = ImportCoordinator(db: database, fileStore: store)
            self.player = PlayerController(db: database, fileStore: store)
        } catch {
            fatalError("WheelBeat storage could not be initialized: \(error)")
        }
        aiConsentGranted = UserDefaults.standard.bool(forKey: "wb.aiConsent")
        if let rawSkin = UserDefaults.standard.string(forKey: "wb.selectedSkin"), let skin = SkinID(rawValue: rawSkin) {
            selectedSkin = skin
        }
        purchase.start()
        refreshLibrary()
        restoreLastSessionIfNeeded()
        player.onTrackStarted = { [weak self] _ in
            self?.objectWillChange.send()
        }
    }

    var hasCloudAIEntitlement: Bool {
        purchase.isPro || BYOStore.shared.isConfigured || GLMClient.shared.hasDevKey
    }

    func routerInputs() -> AIRouterInputs {
        AIRouterInputs(
            isPro: purchase.isPro,
            byoEnabled: BYOStore.shared.isConfigured,
            appleOnDeviceAvailable: AppleAIService.shared.isAvailable,
            pccAvailable: false,
            pccLimitReached: false,
            freeQuickRemaining: FreeQuotaStore.shared.quickRemaining,
            freePlaylistRemaining: FreeQuotaStore.shared.playlistRemaining
        )
    }

    func refreshLibrary() {
        tracks = db.fetchTracks()
        playlists = db.fetchPlaylists()
        player.updateQueueTracks(tracks)
    }

    private func restoreLastSessionIfNeeded() {
        guard !didRestoreSession else { return }
        didRestoreSession = true
        player.restoreLastSession(tracks: tracks)
    }

    func selectSkin(_ skin: SkinID) {
        selectedSkin = skin
        UserDefaults.standard.set(skin.rawValue, forKey: "wb.selectedSkin")
        WBHaptics.selection()
    }

    func setAIConsent(_ granted: Bool) {
        aiConsentGranted = granted
        UserDefaults.standard.set(granted, forKey: "wb.aiConsent")
    }

    func requestPro(reason: String) {
        paywallReason = reason
        showPaywall = true
    }

    func play(track: Track) {
        if let idx = tracks.firstIndex(where: { $0.id == track.id }) {
            player.playTracks(tracks, startAt: idx)
        } else {
            player.playTracks([track], startAt: 0)
        }
        showNowPlaying = true
    }

    func playAll() {
        guard !tracks.isEmpty else { return }
        let ordered = tracks.sorted { lhs, rhs in
            if let lt = lhs.trackNo, let rt = rhs.trackNo, lt != rt { return lt < rt }
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }
        let first = ordered.first ?? tracks[0]
        if let idx = ordered.firstIndex(where: { $0.id == first.id }) {
            player.playTracks(ordered, startAt: idx)
            showNowPlaying = true
        }
    }

    func playPlaylist(_ playlist: Playlist) {
        let items = db.fetchTracksForPlaylist(playlistID: playlist.id)
        guard !items.isEmpty else { return }
        player.playTracks(items, startAt: 0)
        showNowPlaying = true
    }

    func playPlaylistTracks(_ tracks: [Track]) {
        guard !tracks.isEmpty else { return }
        player.playTracks(tracks, startAt: 0)
        showNowPlaying = true
    }

    func handleImporterResult(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard !urls.isEmpty else { return }
            importURLs(urls, source: "files")
        case .failure(let error):
            globalError = error.localizedDescription
        }
    }

    func importURLs(_ urls: [URL], source: String = "files") {
        guard !urls.isEmpty else { return }
        Task { [weak self] in
            guard let self else { return }
            let report = await self.importer.importURLs(urls, source: source) { [weak self] progress in
                self?.importProgress = progress
            }
            self.importProgress = nil
            self.finishImport(report)
        }
    }

    func importFromOpenURL(_ url: URL) {
        let copied = FileManager.default.temporaryDirectory.appendingPathComponent(url.lastPathComponent)
        try? FileManager.default.removeItem(at: copied)
        do {
            try FileManager.default.copyItem(at: url, to: copied)
            importURLs([copied], source: "open_in")
        } catch {
            globalError = String(localized: "That file couldn't be added. Your original file is safe.")
        }
    }

    private func finishImport(_ report: ImportReport) {
        refreshLibrary()
        if report.added > 0 || report.duplicates > 0 || !report.skipped.isEmpty {
            importReport = report
            showImportReport = true
        }
    }

    func addDemoTracks() {
        guard !isPreparingDemo else { return }
        isPreparingDemo = true
        Task { [weak self] in
            let urls = await Task.detached(priority: .userInitiated) { DemoAudioGenerator.generateDemoFiles() }.value
            guard let self else { return }
            let report = await self.importer.importURLs(urls, source: "demo") { [weak self] progress in
                self?.importProgress = progress
            }
            self.importProgress = nil
            self.isPreparingDemo = false
            for id in report.addedTrackIDs {
                if var t = self.db.track(id: id) {
                    t.displayAlbum = "WheelBeat Demo"
                    t.displayArtist = "WheelBeat"
                    t.needsReview = false
                    t.aiState = "demo"
                    t.isDemo = true
                    try? self.db.updateTrack(t)
                }
            }
            self.refreshLibrary()
            if let firstID = report.addedTrackIDs.first, let first = self.tracks.first(where: { $0.id == firstID }) {
                self.play(track: first)
            } else if let existingDemo = self.tracks.first(where: { $0.isDemo }) {
                self.play(track: existingDemo)
            }
        }
    }

    func deleteTrack(_ track: Track) {
        let token = fileStore.moveToRecentlyDeleted(relativePath: track.relativePath)
        if let token { pendingDeleteTokens[track.id] = token }
        try? db.deleteTrack(id: track.id)
        if player.currentTrack?.id == track.id {
            if player.queue.count > 1 {
                player.next()
            } else {
                player.engine.stop()
            }
        }
        refreshLibrary()
        showUndo(message: String(localized: "Deleted \(track.title)")) { [weak self] in
            self?.restoreDeletedTrack(track)
        }
    }

    private func restoreDeletedTrack(_ track: Track) {
        guard let token = pendingDeleteTokens[track.id] else { return }
        if fileStore.restoreFromRecentlyDeleted(token: token, relativePath: track.relativePath) {
            pendingDeleteTokens.removeValue(forKey: track.id)
            try? db.insertTrack(track)
            refreshLibrary()
        }
    }

    func createPlaylist(name: String, kind: String = "manual", trackIDs: [String] = []) -> Playlist {
        let playlist = db.createPlaylist(name: name, kind: kind)
        for id in trackIDs {
            db.addTrackToPlaylist(playlistID: playlist.id, trackID: id)
        }
        refreshLibrary()
        return playlist
    }

    func addTrack(_ track: Track, to playlist: Playlist) {
        db.addTrackToPlaylist(playlistID: playlist.id, trackID: track.id)
        refreshLibrary()
    }

    func removeTrack(_ track: Track, from playlist: Playlist) {
        db.removeTrackFromPlaylist(playlistID: playlist.id, trackID: track.id)
        refreshLibrary()
    }

    func deletePlaylist(_ playlist: Playlist) {
        db.deletePlaylist(id: playlist.id)
        refreshLibrary()
    }

    func renamePlaylist(_ playlist: Playlist, to name: String) {
        db.renamePlaylist(id: playlist.id, name: name)
        refreshLibrary()
    }

    @discardableResult
    func applySuggestions(_ suggestions: [TrackFixSuggestion], batchID: String = UUID().uuidString) -> Int {
        var appliedCount = 0
        let encoder = JSONEncoder()
        for s in suggestions {
            guard let beforeData = try? encoder.encode(s.before), let afterData = try? encoder.encode(s.after) else { continue }
            let beforeJSON = String(decoding: beforeData, as: UTF8.self)
            let afterJSON = String(decoding: afterData, as: UTF8.self)
            db.updateDisplay(trackID: s.trackID, snapshot: s.after, needsReview: false, aiState: "applied")
            let record = AISuggestionRecord(
                id: s.id,
                trackID: s.trackID,
                batchID: batchID,
                source: s.source,
                providerModel: nil,
                beforeJSON: beforeJSON,
                suggestionJSON: afterJSON,
                confidence: s.confidence,
                needsReview: s.needsReview,
                state: "applied",
                cacheKey: nil,
                createdAt: Date().timeIntervalSince1970,
                appliedAt: Date().timeIntervalSince1970
            )
            db.insertSuggestion(record)
            appliedCount += 1
        }
        refreshLibrary()
        if appliedCount > 0 {
            showUndo(message: String(localized: "\(appliedCount) fixes applied")) { [weak self] in
                self?.undoBatch(batchID: batchID)
            }
        }
        return appliedCount
    }

    func applySingleSuggestion(_ s: TrackFixSuggestion, batchID: String) {
        _ = applySuggestions([s], batchID: batchID)
    }

    func undoBatch(batchID: String) {
        let records = db.fetchAppliedBatch(batchID: batchID)
        let decoder = JSONDecoder()
        var restored = 0
        for record in records {
            if let data = record.beforeJSON.data(using: .utf8), let before = try? decoder.decode(TrackFixSnapshot.self, from: data) {
                db.updateDisplay(trackID: record.trackID, snapshot: before, needsReview: true, aiState: "undone")
                restored += 1
            }
            db.markSuggestionState(id: record.id, state: "undone")
        }
        if restored > 0 {
            refreshLibrary()
            WBHaptics.success()
        }
    }

    func applyFixToTrack(_ track: Track, snapshot: TrackFixSnapshot, confidence: Double, needsReview: Bool, source: String, batchID: String) {
        let suggestion = TrackFixSuggestion(id: "\(source)-\(track.id)", trackID: track.id, before: LibraryAIService.snapshot(for: track), after: snapshot, confidence: confidence, needsReview: needsReview, reason: "", source: source, applied: false)
        _ = applySuggestions([suggestion], batchID: batchID)
    }

    func clearAIHistory() {
        db.clearSuggestions()
        refreshLibrary()
    }

    func showUndo(message: String, action: @escaping () -> Void) {
        undoTask?.cancel()
        undoMessage = message
        undoAction = action
        undoTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 12_000_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                self?.undoMessage = nil
                self?.undoAction = nil
            }
        }
    }

    func performUndo() {
        let action = undoAction
        undoTask?.cancel()
        undoMessage = nil
        undoAction = nil
        action?()
    }

    func dismissUndo() {
        undoTask?.cancel()
        undoMessage = nil
        undoAction = nil
    }
}
