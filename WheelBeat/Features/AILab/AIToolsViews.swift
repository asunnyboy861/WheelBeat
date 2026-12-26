import SwiftUI
import PhotosUI

struct SmartPlaylistView: View {
    @EnvironmentObject private var app: AppModel
    @StateObject private var purchase = PurchaseManager.shared
    @State private var prompt = ""
    @State private var plan: SmartPlaylistPlan?
    @State private var matchedTracks: [Track] = []
    @State private var isWorking = false
    @State private var note: String?
    @State private var savedName: String?

    private let ideas = ["Workout energy", "Late night jazz", "Study focus", "Road trip classics", "Rainy Sunday"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Describe a moment")
                        .font(.headline)
                    TextField("e.g. Upbeat songs for a morning run", text: $prompt)
                        .textFieldStyle(.roundedBorder)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(ideas, id: \.self) { idea in
                                Button {
                                    prompt = idea
                                } label: {
                                    Text(LocalizedStringKey(idea))
                                        .font(.caption.weight(.semibold))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(Color(.tertiarySystemBackground), in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    Button {
                        makePlaylist()
                    } label: {
                        HStack {
                            if isWorking { ProgressView().tint(.white) }
                            Label(isWorking ? "Making playlist..." : "Make Playlist", systemImage: "sparkles")
                        }
                    }
                    .buttonStyle(WBPrimaryButtonStyle())
                    .disabled(isWorking)
                    if app.tracks.isEmpty {
                        Text("Add some music to your library first.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .wbCard()
                if let note {
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle.fill")
                            .foregroundStyle(Color.wbAmber)
                        Text(note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .padding(12)
                    .background(Color.wbAmber.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                if let plan {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(plan.name)
                                .font(.headline)
                            Spacer()
                            Text("\(matchedTracks.count) tracks")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        if !plan.reason.isEmpty {
                            Text(plan.reason)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        if matchedTracks.isEmpty {
                            Text("No tracks matched that request. Try different words or include a genre, artist, or mood.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(matchedTracks) { track in
                                HStack(spacing: 10) {
                                    TrackArtworkView(track: track, fileStore: app.fileStore, size: 40, cornerRadius: 8)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(track.title)
                                            .font(.subheadline.weight(.medium))
                                            .lineLimit(1)
                                        Text(track.artistDisplay)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    Text(track.durationText)
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Button {
                                let playlist = app.createPlaylist(name: plan.name, kind: "smart", trackIDs: plan.trackIds)
                                savedName = playlist.name
                                WBHaptics.success()
                            } label: {
                                Label("Save Playlist", systemImage: "plus.circle.fill")
                            }
                            .buttonStyle(WBPrimaryButtonStyle())
                            if let savedName {
                                Label("Saved \"\(savedName)\" to Playlists", systemImage: "checkmark.circle.fill")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Color.wbSuccess)
                            }
                        }
                    }
                    .wbCard()
                }
                Text("Free plan: \(FreeQuotaStore.shared.playlistRemaining) AI playlists left today. Local matching is always free.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(20)
            .padding(.bottom, 80)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Make a Playlist")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func chosenBackend() -> AIBackend? {
        let router = AIRouter()
        let inputs = app.routerInputs()
        return router.backend(for: .smartPlaylist, inputs)
    }

    private func makePlaylist() {
        guard !app.tracks.isEmpty else { return }
        let requestText = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !requestText.isEmpty else {
            note = String(localized: "Type a few words about the playlist you want.")
            return
        }
        isWorking = true
        note = nil
        savedName = nil
        var backend = chosenBackend()
        if backend == .appleOnDevice, !purchase.isPro {
            if !FreeQuotaStore.shared.consumePlaylist() {
                backend = nil
                note = String(localized: "You've used today's 3 free AI playlists. Your music keeps playing — here's a local match.")
            }
        }
        let tracks = app.tracks
        let jws = purchase.entitlementJWS
        Task { @MainActor in
            var result: SmartPlaylistPlan?
            if let backend {
                do {
                    result = try await LibraryAIService.aiSmartPlaylist(prompt: requestText, tracks: tracks, backend: backend, appTransaction: jws)
                    note = String(localized: "Made with \(backend.displayName).")
                } catch {
                    note = String(localized: "AI unavailable (\(error.localizedDescription)) — used local matching.")
                }
            }
            let finalPlan = result ?? LibraryAIService.localSmartPlaylist(prompt: requestText, tracks: tracks)
            if result == nil && note == nil {
                note = String(localized: "Made on-device with local matching.")
            }
            plan = finalPlan
            matchedTracks = finalPlan.trackIds.compactMap { id in tracks.first(where: { $0.id == id }) }
            isWorking = false
        }
    }
}

struct MatchedCoverRow: Identifiable {
    let id = UUID()
    let index: Int
    let title: String
    let trackID: String?
    let trackTitle: String?
}

struct CoverScannerView: View {
    @EnvironmentObject private var app: AppModel
    @StateObject private var purchase = PurchaseManager.shared
    @State private var pickerItem: PhotosPickerItem?
    @State private var selectedImage: UIImage?
    @State private var base64JPEG: String?
    @State private var rawText = ""
    @State private var titles: [String] = []
    @State private var albumTitle = ""
    @State private var artistName = ""
    @State private var isProcessing = false
    @State private var note: String?
    @State private var errorMessage: String?
    @State private var matchedRows: [MatchedCoverRow] = []
    @State private var didMatch = false
    @State private var appliedMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Photograph the back of a CD")
                        .font(.headline)
                    Text("We read the tracklist on your device, then let you confirm every match before anything changes. Only the photo you choose is sent for cloud reading.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
                        Label(selectedImage == nil ? "Choose Photo" : "Choose Another Photo", systemImage: "photo.on.rectangle")
                    }
                    .buttonStyle(WBPrimaryButtonStyle())
                    .onChange(of: pickerItem) { _, newItem in
                        guard let newItem else { return }
                        Task { await load(item: newItem) }
                    }
                    if let image = selectedImage {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 220)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .frame(maxWidth: .infinity)
                    }
                    if isProcessing {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("Reading the cover...")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if let note {
                        Text(note)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.wbAmber)
                    }
                    if let errorMessage {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(Color.wbError)
                    }
                }
                .wbCard()
                if selectedImage != nil && base64JPEG != nil {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Tracklist")
                                .font(.headline)
                            Spacer()
                            Button {
                                runCloudVision()
                            } label: {
                                Label("Cloud Vision (Pro)", systemImage: "camera.viewfinder")
                                    .font(.caption.weight(.bold))
                            }
                        }
                        TextField("Album name", text: $albumTitle)
                            .textFieldStyle(.roundedBorder)
                        TextField("Artist", text: $artistName)
                            .textFieldStyle(.roundedBorder)
                        if titles.isEmpty {
                            Text("No numbered tracks found. You can try Cloud Vision, or type the tracklist below.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                                HStack(spacing: 8) {
                                    Text("\(index + 1).")
                                        .font(.caption.monospacedDigit().weight(.bold))
                                        .foregroundStyle(.secondary)
                                        .frame(width: 24, alignment: .leading)
                                    Text(title)
                                        .font(.subheadline)
                                    Spacer()
                                    Button {
                                        titles.remove(at: index)
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .foregroundStyle(.tertiary)
                                    }
                                    .accessibilityLabel("Remove track")
                                }
                            }
                        }
                        HStack {
                            TextField("Add a track title", text: Binding(get: { newTitle }, set: { newTitle = $0 }))
                                .textFieldStyle(.roundedBorder)
                            Button("Add") {
                                let trimmed = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !trimmed.isEmpty else { return }
                                titles.append(trimmed)
                                newTitle = ""
                            }
                            .buttonStyle(.bordered)
                        }
                        if !rawText.isEmpty {
                            DisclosureGroup("OCR text") {
                                Text(rawText)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        Divider()
                        if app.tracks.isEmpty {
                            Text("Import your music first, then scan the CD to match tracks.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Button {
                                matchToLibrary()
                            } label: {
                                Label("Match to My Library", systemImage: "link")
                            }
                            .buttonStyle(WBPrimaryButtonStyle())
                            .disabled(titles.isEmpty)
                        }
                        if didMatch {
                            ForEach(matchedRows) { row in
                                HStack(spacing: 8) {
                                    Image(systemName: row.trackID == nil ? "questionmark.circle.fill" : "checkmark.circle.fill")
                                        .foregroundStyle(row.trackID == nil ? Color.wbWarning : Color.wbSuccess)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text("\(row.index + 1). \(row.title)")
                                            .font(.subheadline.weight(.medium))
                                        Text(row.trackTitle ?? String(localized: "No match in your library"))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                }
                            }
                            let matchedCount = matchedRows.filter { $0.trackID != nil }.count
                            if matchedCount > 0 {
                                HStack(spacing: 10) {
                                    Button {
                                        applyTags()
                                    } label: {
                                        Label("Apply Tags (\(matchedCount))", systemImage: "tag.fill")
                                    }
                                    .buttonStyle(WBPrimaryButtonStyle())
                                    Button {
                                        savePlaylist()
                                    } label: {
                                        Label("Save Playlist", systemImage: "text.badge.plus")
                                    }
                                    .buttonStyle(WBSecondaryButtonStyle())
                                }
                            }
                            if let appliedMessage {
                                Label(appliedMessage, systemImage: "checkmark.seal.fill")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Color.wbSuccess)
                            }
                        }
                    }
                    .wbCard()
                }
            }
            .padding(20)
            .padding(.bottom, 80)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Scan CD Cover")
        .navigationBarTitleDisplayMode(.inline)
    }

    @State private var newTitle = ""

    private func load(item: PhotosPickerItem) async {
        errorMessage = nil
        note = nil
        didMatch = false
        matchedRows = []
        appliedMessage = nil
        isProcessing = true
        defer { isProcessing = false }
        do {
            guard let data = try await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
                errorMessage = String(localized: "That photo couldn't be opened. Try another one.")
                return
            }
            selectedImage = image
            let compressed = LibraryAIService.compressForAI(image)
            base64JPEG = compressed?.jpegBase64
            guard compressed != nil else {
                errorMessage = String(localized: "Couldn't prepare that photo.")
                return
            }
            let text = await OCRService.recognizeText(in: compressed?.uiImage ?? image)
            rawText = text
            titles = LibraryAIService.parseTracklistText(text)
            if titles.isEmpty {
                note = String(localized: "No numbered tracklist found by on-device OCR. Try Cloud Vision or add titles manually.")
            } else {
                note = String(localized: "Found \(titles.count) tracks on-device.")
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func runCloudVision() {
        guard let base64JPEG else { return }
        guard let backend = cloudBackend() else {
            app.requestPro(reason: String(localized: "Cloud cover scanning is a Pro feature"))
            return
        }
        errorMessage = nil
        note = nil
        isProcessing = true
        let systemPrompt = "You extract tracklists from user-provided CD back cover photos. Return ONLY JSON: {\"albumTitle\":\"...\",\"artist\":\"...\",\"tracks\":[{\"index\":1,\"title\":\"...\"}],\"confidence\":0.0}. If text is unreadable, return empty fields and low confidence. Do not guess."
        let userText = "Read this CD back cover. Return the album, artist, and numbered track titles."
        Task { @MainActor in
            defer { isProcessing = false }
            do {
                let raw: String
                if backend == .byo {
                    let config = BYOStore.shared.config
                    guard let key = BYOStore.shared.apiKey else { throw AIError.byoNotConfigured }
                    raw = try await BYOClient.complete(config: config, apiKey: key, system: systemPrompt, user: userText, imageBase64: base64JPEG)
                } else {
                    raw = try await GLMClient.shared.chatWithImage(base64JPEG: base64JPEG, systemPrompt: systemPrompt, userText: userText, maxTokens: 8192, appTransaction: purchase.entitlementJWS)
                }
                let cleaned = ResponseValidator.stripCodeFences(raw)
                guard let data = cleaned.data(using: .utf8), let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    throw AIError.glmInvalidResponse
                }
                if let album = json["albumTitle"] as? String, !album.isEmpty { albumTitle = album }
                if let artist = json["artist"] as? String, !artist.isEmpty { artistName = artist }
                if let arr = json["tracks"] as? [[String: Any]] {
                    let parsed = arr.compactMap { $0["title"] as? String }.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
                    if !parsed.isEmpty { titles = parsed }
                }
                note = String(localized: "Cloud Vision read \(titles.count) tracks.")
                WBHaptics.success()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func cloudBackend() -> AIBackend? {
        if BYOStore.shared.isConfigured { return .byo }
        if purchase.isPro || GLMClient.shared.hasDevKey { return .glmHosted }
        return nil
    }

    private func normalize(_ text: String) -> String {
        text.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted).joined()
    }

    private func matchToLibrary() {
        var used = Set<String>()
        var rows: [MatchedCoverRow] = []
        let library = app.tracks
        for (index, title) in titles.enumerated() {
            let key = normalize(title)
            var best: Track?
            var bestScore = 0
            for track in library where !used.contains(track.id) {
                let tKey = normalize(track.title)
                guard !key.isEmpty, !tKey.isEmpty else { continue }
                var score = 0
                if tKey == key { score = 100 }
                else if tKey.contains(key) || key.contains(tKey) { score = 70 }
                else {
                    let words = Set(title.lowercased().components(separatedBy: .whitespaces).filter { $0.count > 2 })
                    let tWords = Set(track.title.lowercased().components(separatedBy: .whitespaces).filter { $0.count > 2 })
                    let overlap = words.intersection(tWords).count
                    if overlap > 0 { score = overlap * 20 }
                }
                if score > bestScore {
                    bestScore = score
                    best = track
                }
            }
            if let best, bestScore >= 40 {
                used.insert(best.id)
                rows.append(MatchedCoverRow(index: index, title: title, trackID: best.id, trackTitle: best.title))
            } else {
                rows.append(MatchedCoverRow(index: index, title: title, trackID: nil, trackTitle: nil))
            }
        }
        matchedRows = rows
        didMatch = true
        WBHaptics.selection()
    }

    private func applyTags() {
        let batchID = UUID().uuidString
        var applied = 0
        for row in matchedRows {
            guard let trackID = row.trackID, let track = app.tracks.first(where: { $0.id == trackID }) else { continue }
            let snapshot = TrackFixSnapshot(
                title: row.title,
                artist: artistName.trimmingCharacters(in: .whitespaces).isEmpty ? track.artist : artistName.trimmingCharacters(in: .whitespaces),
                album: albumTitle.trimmingCharacters(in: .whitespaces).isEmpty ? track.album : albumTitle.trimmingCharacters(in: .whitespaces),
                trackNo: row.index + 1,
                genre: track.genre.isEmpty ? nil : track.genre,
                year: track.year
            )
            app.applyFixToTrack(track, snapshot: snapshot, confidence: 0.92, needsReview: false, source: "CD scan", batchID: batchID)
            applied += 1
        }
        appliedMessage = String(localized: "Applied \(applied) fixes · Undo available above")
    }

    private func savePlaylist() {
        let ids = matchedRows.compactMap { $0.trackID }
        guard !ids.isEmpty else { return }
        let name = albumTitle.trimmingCharacters(in: .whitespaces).isEmpty ? String(localized: "Scanned CD") : albumTitle.trimmingCharacters(in: .whitespaces)
        _ = app.createPlaylist(name: name, kind: "manual", trackIDs: ids)
        appliedMessage = String(localized: "Saved \"\(name)\" to Playlists")
        WBHaptics.success()
    }
}

struct DuplicateDetectiveView: View {
    @EnvironmentObject private var app: AppModel
    @StateObject private var purchase = PurchaseManager.shared
    @State private var groups: [DuplicateGroup] = []
    @State private var explanations: [String: String] = [:]
    @State private var pendingDelete: Track?
    @State private var showDeleteConfirm = false
    @State private var isExplaining: String?
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Duplicate Detective")
                            .font(.headline)
                        Text("Exact copies and near-duplicates, grouped for review.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        refresh()
                    } label: {
                        Label("Scan", systemImage: "arrow.clockwise")
                            .font(.caption.weight(.bold))
                    }
                }
                .wbCard()
                if let errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(Color.wbError)
                }
                if groups.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 40))
                            .foregroundStyle(Color.wbSuccess)
                        Text("No duplicates found")
                            .font(.headline)
                        Text("Every track in your library looks unique.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .wbCard()
                } else {
                    ForEach(groups) { group in
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Label(group.reason, systemImage: "square.on.square")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(Color.wbAmber)
                                Spacer()
                                Button {
                                    explain(group)
                                } label: {
                                    HStack(spacing: 4) {
                                        if isExplaining == group.id { ProgressView() }
                                        Image(systemName: "sparkles")
                                        Text("Explain")
                                    }
                                    .font(.caption.weight(.bold))
                                }
                                .accessibilityLabel("Explain duplicate differences")
                            }
                            ForEach(Array(group.tracks.enumerated()), id: \.element.id) { index, track in
                                HStack(spacing: 10) {
                                    TrackArtworkView(track: track, fileStore: app.fileStore, size: 44, cornerRadius: 10)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(track.title)
                                            .font(.subheadline.weight(.semibold))
                                            .lineLimit(1)
                                        Text("\(track.artistDisplay) · \(track.durationText) · \(track.format.uppercased()) · \(track.folder.isEmpty ? "Library" : track.folder)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    if index == 0 {
                                        Text("KEEP")
                                            .font(.caption2.weight(.black))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(Color.wbSuccess, in: Capsule())
                                    } else {
                                        Button("Delete") {
                                            pendingDelete = track
                                            showDeleteConfirm = true
                                        }
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(Color.wbError)
                                    }
                                }
                                if let explanation = explanations[group.id], index == group.tracks.count - 1 {
                                    Text(explanation)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .wbCard()
                    }
                    Text("Deleting moves files to Recently Deleted with a 12-second Undo. Nothing is removed permanently right away.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(20)
            .padding(.bottom, 80)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Duplicate Detective")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { refresh() }
        .onChange(of: app.tracks) { _, _ in refresh() }
        .confirmationDialog("Delete this duplicate?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            if let pendingDelete {
                Button("Delete Duplicate", role: .destructive) {
                    app.deleteTrack(pendingDelete)
                    refresh()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("A copy of the file stays in Recently Deleted for 30 days.")
        }
    }

    private func refresh() {
        groups = LibraryAIService.findDuplicateGroups(app.tracks)
    }

    private func explain(_ group: DuplicateGroup) {
        guard purchase.isPro || BYOStore.shared.isConfigured || GLMClient.shared.hasDevKey else {
            app.requestPro(reason: String(localized: "Duplicate Detective explanations are a Pro feature"))
            return
        }
        errorMessage = nil
        isExplaining = group.id
        let rows = group.tracks.map { t in
            "{\"title\":\"\(t.title)\",\"artist\":\"\(t.artist)\",\"duration\":\(Int(t.duration)),\"format\":\"\(t.format)\",\"folder\":\"\(t.folder)\",\"playCount\":\(t.playCount)}"
        }.joined(separator: ",")
        let prompt = "Compare these tracks and explain in 2 short sentences which one to keep and why. Only use the data provided. JSON tracks: [\(rows)]"
        Task { @MainActor in
            defer { isExplaining = nil }
            do {
                let raw: String
                if BYOStore.shared.isConfigured, let key = BYOStore.shared.apiKey {
                    raw = try await BYOClient.complete(config: BYOStore.shared.config, apiKey: key, system: "You are WheelBeat's duplicate review assistant. Reply with plain text, 2 sentences max.", user: prompt, imageBase64: nil)
                } else {
                    raw = try await GLMClient.shared.chat(messages: [
                        ["role": "system", "content": "You are WheelBeat's duplicate review assistant. Reply with plain text, 2 sentences max."],
                        ["role": "user", "content": prompt]
                    ], maxTokens: 4096, thinkingLevel: "low", jsonMode: false, appTransaction: purchase.entitlementJWS)
                }
                explanations[group.id] = ResponseValidator.stripCodeFences(raw).replacingOccurrences(of: "\"", with: "")
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
