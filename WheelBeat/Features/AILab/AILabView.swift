import SwiftUI

struct AILabView: View {
    @EnvironmentObject private var app: AppModel
    @StateObject private var purchase = PurchaseManager.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    proCard
                    NavigationLink {
                        LibraryDoctorView()
                    } label: {
                        featureCard(icon: "wand.and.stars", title: "Fix My Library", subtitle: "Repair messy tags in batches. Local rules first, AI when needed. Preview every change.", badge: "Local + AI")
                    }
                    .buttonStyle(.plain)
                    NavigationLink {
                        CoverScannerView()
                    } label: {
                        featureCard(icon: "camera.viewfinder", title: "Scan CD Cover", subtitle: "Photograph a CD back cover and rebuild the tracklist.", badge: "Vision")
                    }
                    .buttonStyle(.plain)
                    NavigationLink {
                        SmartPlaylistView()
                    } label: {
                        featureCard(icon: "text.bubble", title: "Make a Playlist", subtitle: "Describe a mood or moment. We pick from your own tracks.", badge: "Smart")
                    }
                    .buttonStyle(.plain)
                    NavigationLink {
                        DuplicateDetectiveView()
                    } label: {
                        featureCard(icon: "square.on.square", title: "Duplicate Detective", subtitle: "Find repeated songs and keep the best copy.", badge: "Cleanup")
                    }
                    .buttonStyle(.plain)
                    privacyFooter
                }
                .padding(20)
                .padding(.bottom, 150)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("AI Lab")
        }
    }

    private var proCard: some View {
        HStack(spacing: 12) {
            Image(systemName: purchase.isPro ? "checkmark.seal.fill" : "sparkles")
                .font(.title2)
                .foregroundStyle(Color.wbAmber)
            VStack(alignment: .leading, spacing: 2) {
                Text(purchase.isPro ? "WheelBeat Pro is active" : "WheelBeat Pro")
                    .font(.subheadline.weight(.bold))
                Text(purchase.isPro ? "Cloud AI, CD vision, and unlimited loops are unlocked." : "Free player forever. Add AI when you need it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if !purchase.isPro {
                Button("See Pro") {
                    app.requestPro(reason: String(localized: "Unlock AI Library Doctor with WheelBeat Pro"))
                }
                .font(.caption.weight(.bold))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Color.wbAmber, in: Capsule())
                .foregroundStyle(.white)
            }
        }
        .wbCard(padding: 14)
    }

    private func featureCard(icon: String, title: String, subtitle: String, badge: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Color.wbAmber)
                .frame(width: 52, height: 52)
                .background(Color.wbAmber.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(LocalizedStringKey(title))
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(LocalizedStringKey(badge))
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Color.wbAmber)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.wbAmber.opacity(0.12), in: Capsule())
                }
                Text(LocalizedStringKey(subtitle))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.bold))
                .foregroundStyle(.tertiary)
                .padding(.top, 4)
        }
        .wbCard(padding: 16)
    }

    private var privacyFooter: some View {
        VStack(spacing: 6) {
            Image(systemName: "lock.shield.fill")
                .foregroundStyle(Color.wbSuccess)
            Text("Your audio never leaves your iPhone. AI only sees tags and cover photos you approve.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Text("Free plan: \(FreeQuotaStore.shared.quickRemaining) quick fixes and \(FreeQuotaStore.shared.playlistRemaining) smart playlists left today on-device.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 8)
    }
}

struct LibraryDoctorView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    @StateObject private var purchase = PurchaseManager.shared
    @AppStorage("wb.aiCloudAllowed") private var cloudAllowed = false

    @State private var suggestions: [TrackFixSuggestion] = []
    @State private var remainingTracks: [Track] = []
    @State private var batchID = UUID().uuidString
    @State private var didRunLocal = false
    @State private var showConsent = false
    @State private var isRunningAI = false
    @State private var aiError: String?
    @State private var aiNote: String?
    @State private var showReview = false
    @State private var lastAppliedCount = 0

    private var pendingHighConfidence: [TrackFixSuggestion] {
        suggestions.filter { !$0.applied && !$0.needsReview && $0.confidence >= 0.9 }
    }

    private var reviewSuggestions: [TrackFixSuggestion] {
        suggestions.filter { !$0.applied && $0.needsReview }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                introCard
                if app.tracks.isEmpty {
                    emptyLibraryCard
                } else if !didRunLocal {
                    startCard
                } else {
                    summaryCard
                    if !suggestions.isEmpty {
                        suggestionsHeader
                        ForEach(suggestions) { suggestion in
                            suggestionRow(suggestion)
                        }
                    } else if remainingTracks.isEmpty {
                        allCleanCard
                    }
                    if !remainingTracks.isEmpty {
                        aiRemainingCard
                    }
                    if let aiError {
                        errorCard(aiError)
                    }
                    if !pendingHighConfidence.isEmpty {
                        Button {
                            let count = pendingHighConfidence.count
                            let applied = app.applySuggestions(pendingHighConfidence, batchID: batchID)
                            markApplied(pendingHighConfidence)
                            lastAppliedCount = applied
                            WBHaptics.success()
                        } label: {
                            Label("Apply High Confidence (\(pendingHighConfidence.count))", systemImage: "checkmark.seal.fill")
                        }
                        .buttonStyle(WBPrimaryButtonStyle())
                    }
                    if !reviewSuggestions.isEmpty {
                        Button {
                            showReview = true
                        } label: {
                            Label("Review \(reviewSuggestions.count) uncertain fixes", systemImage: "eye")
                        }
                        .buttonStyle(WBSecondaryButtonStyle())
                    }
                    if !suggestions.contains(where: { !$0.applied }) && remainingTracks.isEmpty {
                        Button("Scan Again") {
                            resetScan()
                            runLocalPass()
                        }
                        .buttonStyle(WBSecondaryButtonStyle())
                    }
                }
            }
            .padding(20)
            .padding(.bottom, 80)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Library Doctor")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if !didRunLocal && !app.tracks.isEmpty && app.aiConsentGranted {
                runLocalPass()
            }
        }
        .sheet(isPresented: $showConsent) {
            AIConsentSheet { mode in
                showConsent = false
                app.setAIConsent(true)
                if mode == .cloud {
                    cloudAllowed = true
                }
                runLocalPass()
            }
        }
        .sheet(isPresented: $showReview) {
            ReviewFixesSheet(suggestions: reviewSuggestions, batchID: batchID) { applied in
                markApplied(applied)
            }
            .environmentObject(app)
        }
    }

    private var introCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "wand.and.stars")
                    .font(.title2)
                    .foregroundStyle(Color.wbAmber)
                Text("Fix your library with AI?")
                    .font(.system(.title3, design: .rounded, weight: .bold))
            }
            Text("1. On-device first. Your iPhone cleans what it can — no network needed.")
                .font(.subheadline)
            Text("2. If you allow it, Pro can send only track tags (never your audio) to WheelBeat's AI service.")
                .font(.subheadline)
            Text("3. Nothing is applied without your review. You can undo anytime.")
                .font(.subheadline)
            HStack(spacing: 8) {
                statusPill(app.aiConsentGranted ? "Consent granted" : "Consent needed", color: app.aiConsentGranted ? Color.wbSuccess : Color.wbWarning)
                statusPill(cloudAllowed ? "Cloud AI allowed" : "On-device only", color: cloudAllowed ? Color.wbAmber : Color.secondary)
            }
        }
        .wbCard()
    }

    private var emptyLibraryCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "music.note.list")
                .font(.system(size: 36))
                .foregroundStyle(.tertiary)
            Text("Your library is empty")
                .font(.headline)
            Text("Add music from the Library tab or try the demo, then come back to fix tags.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .wbCard()
    }

    private var startCard: some View {
        VStack(spacing: 14) {
            Text("Scan \(app.tracks.filter { $0.needsReview }.count) tracks that could use a tag fix")
                .font(.headline)
                .multilineTextAlignment(.center)
            Text("The instant local pass runs first and fixes what it can in under a second. You can review everything before anything changes.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                if app.aiConsentGranted {
                    runLocalPass()
                } else {
                    showConsent = true
                }
            } label: {
                Label("Start Scan", systemImage: "play.fill")
            }
            .buttonStyle(WBPrimaryButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .wbCard()
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Color.wbSuccess)
                Text("Instant local pass finished")
                    .font(.headline)
                Spacer()
                if lastAppliedCount > 0 {
                    Text("\(lastAppliedCount) applied")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.wbSuccess)
                }
            }
            Text("\(suggestions.count) suggestions ready · \(suggestions.filter { !$0.applied }.count) waiting · \(remainingTracks.count) still need AI")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .wbCard()
    }

    private var suggestionsHeader: some View {
        HStack {
            Text("Suggested fixes")
                .font(.headline)
            Spacer()
            Text("\(suggestions.filter { $0.applied }.count) of \(suggestions.count) applied")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func suggestionRow(_ suggestion: TrackFixSuggestion) -> some View {
        let track = app.tracks.first(where: { $0.id == suggestion.trackID })
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(track?.title ?? suggestion.before.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Spacer()
                confidenceDot(suggestion.confidence)
                Text(suggestion.source)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Color.wbAmber)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.wbAmber.opacity(0.12), in: Capsule())
            }
            diffLine("Title", before: suggestion.before.title, after: suggestion.after.title)
            diffLine("Artist", before: suggestion.before.artist, after: suggestion.after.artist)
            diffLine("Album", before: suggestion.before.album, after: suggestion.after.album)
            if suggestion.before.trackNo != suggestion.after.trackNo {
                diffLine("Track #", before: suggestion.before.trackNo.map { "\($0)" } ?? "—", after: suggestion.after.trackNo.map { "\($0)" } ?? "—")
            }
            HStack(spacing: 8) {
                if suggestion.applied {
                    Label("Applied", systemImage: "checkmark.circle.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.wbSuccess)
                } else if suggestion.needsReview {
                    Label("Needs review", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.wbWarning)
                    Spacer()
                    Button("Apply") {
                        let bid = UUID().uuidString
                        _ = app.applySuggestions([suggestion], batchID: bid)
                        markApplied([suggestion])
                    }
                    .font(.caption.weight(.bold))
                } else {
                    Text(suggestion.reason)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
                if !suggestion.applied {
                    Button("Ignore") {
                        suggestions.removeAll { $0.id == suggestion.id }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                }
            }
        }
        .wbCard(padding: 14)
        .opacity(suggestion.applied ? 0.72 : 1)
    }

    private func diffLine(_ label: String, before: String, after: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(label)
                .font(.caption2.weight(.bold))
                .foregroundStyle(.secondary)
                .frame(width: 48, alignment: .leading)
            if before == after {
                Text(before.isEmpty ? "—" : before)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                if !before.isEmpty {
                    Text(before)
                        .font(.caption)
                        .foregroundStyle(Color.wbError)
                        .strikethrough()
                        .lineLimit(1)
                }
                Image(systemName: "arrow.right")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(after.isEmpty ? "—" : after)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.wbSuccess)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }

    private func confidenceDot(_ confidence: Double) -> some View {
        let color: Color = confidence >= 0.9 ? .wbSuccess : (confidence >= 0.7 ? .wbWarning : .wbError)
        return HStack(spacing: 3) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text("\(Int(confidence * 100))%")
                .font(.caption2.monospacedDigit().weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }

    private var aiRemainingCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("\(remainingTracks.count) tracks still need AI")
                    .font(.headline)
                Spacer()
                if isRunningAI { ProgressView() }
            }
            Text("Local rules couldn't find a reliable artist or album. AI can suggest them from file names, folders, and siblings — you'll still confirm every change.")
                .font(.caption)
                .foregroundStyle(.secondary)
            if let note = aiNote {
                Text(note)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.wbAmber)
            }
            if let backend = chosenBackend() {
                Button {
                    runCloudFix(backend: backend)
                } label: {
                    Label(isRunningAI ? "Thinking..." : "Fix \(remainingTracks.count) with \(backend.displayName)", systemImage: "sparkles")
                }
                .buttonStyle(WBPrimaryButtonStyle())
                .disabled(isRunningAI)
            } else {
                Text("Cloud AI is part of WheelBeat Pro, or bring your own key in Settings → AI Engine.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    Button {
                        app.requestPro(reason: String(localized: "Fix the rest of your library with cloud AI"))
                    } label: {
                        Text("See Pro")
                    }
                    .buttonStyle(WBPrimaryButtonStyle())
                    Button {
                        dismiss()
                    } label: {
                        Text("Not Now")
                    }
                    .buttonStyle(WBSecondaryButtonStyle())
                }
            }
        }
        .wbCard()
    }

    private var allCleanCard: some View {
        VStack(spacing: 8) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 36))
                .foregroundStyle(Color.wbSuccess)
            Text("Your library looks clean")
                .font(.headline)
            Text("No missing tags were found.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .wbCard()
    }

    private func errorCard(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color.wbError)
            VStack(alignment: .leading, spacing: 6) {
                Text(message)
                    .font(.footnote)
                if purchase.isPro {
                    HStack(spacing: 12) {
                        Button("Restore Purchases") {
                            Task { await purchase.restore() }
                        }
                        .font(.caption.weight(.bold))
                        NavigationLink("Contact Support") {
                            ContactSupportView()
                        }
                        .font(.caption.weight(.bold))
                    }
                } else {
                    Button("See Pro") {
                        app.requestPro(reason: String(localized: "Unlock cloud AI for your library"))
                    }
                    .font(.caption.weight(.bold))
                }
            }
            Spacer()
        }
        .padding(12)
        .background(Color.wbError.opacity(0.1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func statusPill(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.12), in: Capsule())
    }

    private func chosenBackend() -> AIBackend? {
        let inputs = app.routerInputs()
        if inputs.byoEnabled { return .byo }
        if inputs.appleOnDeviceAvailable, inputs.isPro || inputs.freeQuickRemaining > 0 { return .appleOnDevice }
        if cloudAllowed, inputs.isPro || GLMClient.shared.hasDevKey { return .glmHosted }
        return nil
    }

    private func runLocalPass() {
        let needsWork = app.tracks.filter { $0.needsReview }
        let pool = needsWork.isEmpty ? app.tracks : needsWork
        let result = LibraryAIService.localPass(on: needsWork.isEmpty ? app.tracks : pool)
        suggestions = result.suggestions
        remainingTracks = result.remainingTracks
        batchID = UUID().uuidString
        didRunLocal = true
        aiError = nil
        aiNote = nil
        WBHaptics.soft()
    }

    private func resetScan() {
        suggestions = []
        remainingTracks = []
        didRunLocal = false
        aiError = nil
        aiNote = nil
        lastAppliedCount = 0
    }

    private func markApplied(_ items: [TrackFixSuggestion]) {
        let ids = Set(items.map { $0.id })
        for index in suggestions.indices where ids.contains(suggestions[index].id) {
            suggestions[index].applied = true
        }
        let remainingIDs = Set(remainingTracks.map { $0.id })
        let stillPending = suggestions.filter { !$0.applied && remainingIDs.contains($0.trackID) }
        _ = stillPending
    }

    private func runCloudFix(backend: AIBackend) {
        guard !remainingTracks.isEmpty else { return }
        if backend == .appleOnDevice, !purchase.isPro {
            let needed = min(remainingTracks.count, 15)
            guard FreeQuotaStore.shared.consumeQuick(needed) else {
                aiError = String(localized: "You've used today's 15 free on-device AI fixes. Your music keeps playing.")
                return
            }
        }
        isRunningAI = true
        aiError = nil
        aiNote = nil
        let tracksToFix = remainingTracks
        let jws = purchase.entitlementJWS
        Task { @MainActor in
            do {
                let results = try await LibraryAIService.cloudFix(tracks: tracksToFix, backend: backend, appTransaction: jws)
                var merged = suggestions
                for result in results {
                    guard let track = app.tracks.first(where: { $0.id == result.id }) else { continue }
                    let newSuggestion = LibraryAIService.suggestion(from: result, track: track, source: backend.displayName)
                    let after = newSuggestion.after
                    let before = newSuggestion.before
                    let changed = after.title != before.title || after.artist != before.artist || after.album != before.album || after.trackNo != before.trackNo || after.genre != before.genre || after.year != before.year
                    if !changed { continue }
                    merged.removeAll { $0.trackID == result.id && $0.source == backend.displayName }
                    if result.confidence >= 0.7 || result.needsReview {
                        merged.append(newSuggestion)
                    }
                }
                suggestions = merged
                let fixedIDs = Set(results.map { $0.id })
                remainingTracks.removeAll { fixedIDs.contains($0.id) }
                aiNote = String(localized: "AI reviewed \(tracksToFix.count) tracks and suggested \(results.count) fixes.")
                WBHaptics.success()
            } catch {
                aiError = error.localizedDescription
                WBHaptics.warning()
            }
            isRunningAI = false
        }
    }
}

enum AIConsentMode {
    case onDeviceOnly
    case cloud
}

struct AIConsentSheet: View {
    @Environment(\.dismiss) private var dismiss
    var onChoose: (AIConsentMode) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 12) {
                        Image(systemName: "hand.raised.fill")
                            .font(.largeTitle)
                            .foregroundStyle(Color.wbAmber)
                        Text("Fix your library with AI?")
                            .font(.system(.title2, design: .rounded, weight: .bold))
                    }
                    consentPoint(number: 1, title: "On-device first", detail: "Your iPhone cleans what it can — no network needed.")
                    consentPoint(number: 2, title: "Tags only, never audio", detail: "If you allow cloud AI, Pro can send only track tags (never your audio) to WheelBeat's AI service. No account required.")
                    consentPoint(number: 3, title: "You stay in control", detail: "Nothing is applied without your review. You can undo anytime.")
                    VStack(spacing: 10) {
                        Button {
                            onChoose(.onDeviceOnly)
                        } label: {
                            Label("Use On-Device Only", systemImage: "iphone")
                        }
                        .buttonStyle(WBSecondaryButtonStyle())
                        Button {
                            onChoose(.cloud)
                        } label: {
                            Label("Allow Cloud AI (Pro)", systemImage: "cloud.fill")
                        }
                        .buttonStyle(WBPrimaryButtonStyle())
                        Button("Cancel") {
                            dismiss()
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    }
                    .padding(.top, 6)
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
    }

    private func consentPoint(number: Int, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(Color.wbAmber, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct ReviewFixesSheet: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    let suggestions: [TrackFixSuggestion]
    let batchID: String
    var onApplied: ([TrackFixSuggestion]) -> Void
    @State private var appliedIDs = Set<String>()

    var body: some View {
        NavigationStack {
            List {
                if suggestions.allSatisfy({ appliedIDs.contains($0.id) }) && !suggestions.isEmpty {
                    Section {
                        Label("All reviewed fixes applied.", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(Color.wbSuccess)
                    }
                }
                ForEach(suggestions) { suggestion in
                    let track = app.tracks.first(where: { $0.id == suggestion.trackID })
                    VStack(alignment: .leading, spacing: 6) {
                        Text(track?.title ?? suggestion.before.title)
                            .font(.subheadline.weight(.semibold))
                        Text("Artist: \(suggestion.before.artist.isEmpty ? "—" : suggestion.before.artist) → \(suggestion.after.artist.isEmpty ? "—" : suggestion.after.artist)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("Album: \(suggestion.before.album.isEmpty ? "—" : suggestion.before.album) → \(suggestion.after.album.isEmpty ? "—" : suggestion.after.album)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if let titleChange = titleDiff(suggestion) {
                            Text(titleChange)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        if let reason = suggestion.reason.isEmpty ? nil : suggestion.reason {
                            Text(reason)
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        HStack {
                            Spacer()
                            if appliedIDs.contains(suggestion.id) {
                                Label("Applied", systemImage: "checkmark.circle.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(Color.wbSuccess)
                            } else {
                                Button("Apply") {
                                    let bid = UUID().uuidString
                                    _ = app.applySuggestions([suggestion], batchID: bid)
                                    appliedIDs.insert(suggestion.id)
                                    onApplied([suggestion])
                                }
                                .font(.caption.weight(.bold))
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Review Uncertain Fixes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func titleDiff(_ s: TrackFixSuggestion) -> String? {
        guard s.before.title != s.after.title else { return nil }
        return "Title: \(s.before.title) → \(s.after.title)"
    }
}
