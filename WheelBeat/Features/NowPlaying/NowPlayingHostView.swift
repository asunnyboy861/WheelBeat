import SwiftUI
import UIKit

struct NowPlayingSnapshot {
    var trackID: String
    var title: String
    var artist: String
    var album: String
    var artwork: UIImage?
    var position: Double
    var duration: Double
    var isPlaying: Bool
    var loop: LoopRegionValue?
    var pendingA: Double?
    var rate: Float
    var volume: Float
    var eqGains: [Float]
}

struct PlayerActions {
    var back: () -> Void
    var togglePlayPause: () -> Void
    var next: () -> Void
    var previous: () -> Void
    var seek: (Double) -> Void
    var tapLoop: () -> Void
    var clearLoop: () -> Void
    var openLoopStudio: () -> Void
    var openSkins: () -> Void
    var setVolume: (Float) -> Void
    var openEQ: () -> Void
}

enum SkinFactory {
    @MainActor
    static func make(id: SkinID, snapshot: NowPlayingSnapshot, actions: PlayerActions) -> AnyView {
        switch id {
        case .silverClassic: return AnyView(SilverClassicSkin(snapshot: snapshot, actions: actions))
        case .graphiteClassic: return AnyView(GraphiteClassicSkin(snapshot: snapshot, actions: actions))
        case .sunrise: return AnyView(SunriseSkin(snapshot: snapshot, actions: actions))
        case .cassetteDeck: return AnyView(CassetteDeckSkin(snapshot: snapshot, actions: actions))
        case .compactDisc: return AnyView(CompactDiscSkin(snapshot: snapshot, actions: actions))
        case .pocketDisc: return AnyView(PocketDiscSkin(snapshot: snapshot, actions: actions))
        case .boombox: return AnyView(BoomboxSkin(snapshot: snapshot, actions: actions))
        case .vinylTable: return AnyView(VinylTableSkin(snapshot: snapshot, actions: actions))
        case .receiver: return AnyView(ReceiverSkin(snapshot: snapshot, actions: actions))
        case .neonEQ: return AnyView(NeonEQSkin(snapshot: snapshot, actions: actions))
        case .splitFlap: return AnyView(SplitFlapSkin(snapshot: snapshot, actions: actions))
        case .modernGlass: return AnyView(ModernGlassSkin(snapshot: snapshot, actions: actions))
        }
    }
}

struct NowPlayingHostView: View {
    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var player: PlayerController
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showSkins = false
    @State private var showQueue = false
    @State private var showEQ = false
    @State private var showSleepDialog = false
    @State private var showAddToPlaylist = false
    @State private var hint: String?
    @State private var hintTask: Task<Void, Never>?

    private var snapshot: NowPlayingSnapshot {
        let track = player.currentTrack
        let artwork = track.flatMap { ArtworkCache.shared.image(for: $0, fileStore: app.fileStore) }
        return NowPlayingSnapshot(
            trackID: track?.id ?? "",
            title: track?.title ?? "Nothing playing",
            artist: track?.artistDisplay ?? "Pick a track from your library",
            album: track?.albumDisplay ?? "",
            artwork: artwork,
            position: player.position,
            duration: player.duration,
            isPlaying: player.isPlaying,
            loop: player.currentLoopRegion,
            pendingA: player.pendingATime,
            rate: player.rate,
            volume: player.volume,
            eqGains: player.eqGains
        )
    }

    private var actions: PlayerActions {
        PlayerActions(
            back: { dismiss() },
            togglePlayPause: { player.togglePlayPause() },
            next: { player.next() },
            previous: { player.previous() },
            seek: { player.seek(to: $0) },
            tapLoop: { handleLoopTap() },
            clearLoop: { player.clearLoop(); showHint(String(localized: "Loop cleared")) },
            openLoopStudio: { app.showLoopStudio = true },
            openSkins: { showSkins = true },
            setVolume: { player.volume = min(max($0, 0), 1) },
            openEQ: { showEQ = true }
        )
    }

    var body: some View {
        ZStack {
            SkinFactory.make(id: app.selectedSkin, snapshot: snapshot, actions: actions)
                .ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                bottomChrome
            }
        }
        .sheet(isPresented: $showSkins) {
            SkinDrawerView()
                .environmentObject(app)
        }
        .sheet(isPresented: $app.showLoopStudio) {
            LoopStudioView()
                .environmentObject(app)
                .environmentObject(player)
        }
        .sheet(isPresented: $showQueue) {
            QueueView()
                .environmentObject(player)
                .environmentObject(app)
        }
        .sheet(isPresented: $showEQ) {
            EQView()
                .environmentObject(player)
        }
        .sheet(isPresented: $showAddToPlaylist) {
            if let track = player.currentTrack {
                AddToPlaylistSheet(track: track)
                    .environmentObject(app)
            }
        }
        .confirmationDialog("Sleep Timer", isPresented: $showSleepDialog, titleVisibility: .visible) {
            ForEach([15, 30, 45, 60], id: \.self) { minutes in
                Button("\(minutes) minutes") {
                    player.setSleepTimer(minutes: minutes)
                    showHint(String(localized: "Sleep timer set for \(minutes) minutes"))
                }
            }
            if player.sleepTimerEnd != nil {
                Button("Cancel Timer", role: .destructive) {
                    player.setSleepTimer(minutes: nil)
                    showHint(String(localized: "Sleep timer cancelled"))
                }
            }
            Button("Close", role: .cancel) {}
        }
        .onDisappear {
            hintTask?.cancel()
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.headline.weight(.bold))
                    .frame(width: 42, height: 42)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .accessibilityLabel("Close player")
            .accessibilityIdentifier("nowPlayingClose")
            Spacer()
            if let remaining = player.sleepTimerEnd, remaining > Date() {
                HStack(spacing: 4) {
                    Image(systemName: "moon.zzz.fill")
                    Text(player.sleepTimerRemaining.mmss)
                        .font(.caption.monospacedDigit().weight(.semibold))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.ultraThinMaterial, in: Capsule())
                .accessibilityLabel("Sleep timer active")
            }
            Button {
                showSkins = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "paintpalette.fill")
                    Text(LocalizedStringKey(app.selectedSkin.displayName))
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial, in: Capsule())
            }
            .accessibilityLabel("Choose skin")
            .accessibilityIdentifier("chooseSkin")
            Menu {
                Button {
                    showQueue = true
                } label: {
                    Label("Up Next", systemImage: "list.bullet")
                }
                Button {
                    showEQ = true
                } label: {
                    Label("Equalizer & Speed", systemImage: "slider.vertical.3")
                }
                Button {
                    showAddToPlaylist = true
                } label: {
                    Label("Add to Playlist", systemImage: "text.badge.plus")
                }
                Button {
                    showSleepDialog = true
                } label: {
                    Label("Sleep Timer", systemImage: "moon.zzz")
                }
                if let track = player.currentTrack {
                    ShareLink(item: "Listening to \(track.title) by \(track.artistDisplay) on WheelBeat — Own your music. Feel the wheel.") {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.headline.weight(.bold))
                    .frame(width: 42, height: 42)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .accessibilityLabel("More options")
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var bottomChrome: some View {
        VStack(spacing: 10) {
            if let hint {
                Text(hint)
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(.ultraThinMaterial, in: Capsule())
                    .transition(.opacity)
                    .accessibilityLabel(hint)
            }
            Button {
                handleLoopTap()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: loopButtonIcon)
                        .font(.system(size: 20, weight: .bold))
                    Text(loopButtonTitle)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .foregroundStyle(loopButtonForeground)
                .frame(maxWidth: 420)
                .frame(height: 60)
                .background(loopButtonBackground, in: Capsule())
                .overlay(
                    Capsule().strokeBorder(loopButtonBorder, lineWidth: 2)
                )
            }
            .buttonStyle(.plain)
            .simultaneousGesture(LongPressGesture(minimumDuration: 0.8).onEnded { _ in
                if player.isLooping || player.pendingATime != nil {
                    player.clearLoop()
                    showHint(String(localized: "Loop cleared"))
                }
            })
            .accessibilityLabel(loopButtonAccessibilityLabel)
            .accessibilityIdentifier("abCapsule")
            HStack(spacing: 12) {
                Button {
                    actions.openLoopStudio()
                } label: {
                    Label("Loop Studio", systemImage: "waveform.path")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .accessibilityLabel("Open Loop Studio")
                .accessibilityIdentifier("openLoopStudio")
                Button {
                    showEQ = true
                } label: {
                    Text(String(format: "%.2gx", player.rate))
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .accessibilityLabel("Playback speed")
                if player.isLooping {
                    Button {
                        player.clearLoop()
                        showHint(String(localized: "Loop cleared"))
                    } label: {
                        Label("Clear", systemImage: "xmark")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(.ultraThinMaterial, in: Capsule())
                    }
                    .accessibilityLabel("Clear loop")
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 14)
    }

    private var loopButtonTitle: String {
        if player.isLooping, let region = player.currentLoopRegion {
            return String(localized: "Looping \(region.a.mmss) – \(region.b.mmss)")
        }
        if let a = player.pendingATime {
            return String(localized: "Set B · A \(a.mmss)")
        }
        return String(localized: "A-B Loop")
    }

    private var loopButtonIcon: String {
        if player.isLooping { return "repeat" }
        if player.pendingATime != nil { return "b.circle.fill" }
        return "a.circle.fill"
    }

    private var loopButtonForeground: Color {
        if player.isLooping { return Color.white }
        if player.pendingATime != nil { return Color.white }
        return Color.primary
    }

    private var loopButtonBackground: AnyShapeStyle {
        if player.isLooping { return AnyShapeStyle(Color.wbAmber) }
        if player.pendingATime != nil { return AnyShapeStyle(Color.wbWarning) }
        return AnyShapeStyle(.ultraThinMaterial)
    }

    private var loopButtonBorder: Color {
        if player.isLooping { return Color.wbAmber }
        if player.pendingATime != nil { return Color.wbWarning }
        return Color.wbAmber.opacity(0.6)
    }

    private var loopButtonAccessibilityLabel: String {
        if player.isLooping, let region = player.currentLoopRegion {
            return "Looping from \(region.a.mmss) to \(region.b.mmss). Tap to clear."
        }
        if let a = player.pendingATime {
            return "A is set at \(a.mmss). Tap to set B."
        }
        return "A-B Loop. Tap to set point A."
    }

    private func handleLoopTap() {
        let result = player.tapLoopButton()
        switch result {
        case .setA(let a):
            showHint(String(localized: "A set at \(a.mmss). Tap again to set B."))
        case .setB(let b):
            showHint(String(localized: "Looping to \(b.mmss)"))
        case .invalidB:
            showHint(String(localized: "B needs to be after A. Tap once more."))
        case .cleared:
            showHint(String(localized: "Loop cleared"))
        }
    }

    private func showHint(_ text: String) {
        hintTask?.cancel()
        withAnimation(.easeInOut(duration: 0.2)) {
            hint = text
        }
        hintTask = Task {
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeInOut(duration: 0.2)) {
                    self.hint = nil
                }
            }
        }
    }
}

struct SkinDrawerView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(SkinID.allCases) { skin in
                        let selected = app.selectedSkin == skin
                        Button {
                            app.selectSkin(skin)
                        } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(LinearGradient(colors: skinPreviewColors(skin), startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(height: 86)
                                    Image(systemName: skinPreviewIcon(skin))
                                        .font(.system(size: 34, weight: .semibold))
                                        .foregroundStyle(.white.opacity(0.92))
                                    if selected {
                                        VStack {
                                            HStack {
                                                Spacer()
                                                Image(systemName: "checkmark.circle.fill")
                                                    .foregroundStyle(.white)
                                                    .padding(8)
                                            }
                                            Spacer()
                                        }
                                    }
                                }
                                Text(LocalizedStringKey(skin.displayName))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                            }
                            .padding(10)
                            .background(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .fill(Color(.secondarySystemBackground))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(selected ? Color.wbAmber : Color.clear, lineWidth: 2)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(LocalizedStringKey(skin.displayName)))
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Skins")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func skinPreviewColors(_ skin: SkinID) -> [Color] {
        switch skin {
        case .silverClassic: return [Color(white: 0.78), Color(white: 0.42)]
        case .graphiteClassic: return [Color(white: 0.25), Color(white: 0.06)]
        case .sunrise: return [Color(red: 1.0, green: 0.78, blue: 0.55), Color.wbAmber]
        case .cassetteDeck: return [Color(red: 0.22, green: 0.24, blue: 0.2), Color(red: 0.5, green: 0.36, blue: 0.2)]
        case .compactDisc: return [Color(red: 0.1, green: 0.12, blue: 0.2), Color(red: 0.36, green: 0.44, blue: 0.62)]
        case .pocketDisc: return [Color(red: 0.05, green: 0.3, blue: 0.36), Color(red: 0.08, green: 0.58, blue: 0.55)]
        case .boombox: return [Color(red: 0.3, green: 0.2, blue: 0.12), Color(red: 0.55, green: 0.38, blue: 0.16)]
        case .vinylTable: return [Color(red: 0.18, green: 0.11, blue: 0.07), Color.black]
        case .receiver: return [Color(red: 0.4, green: 0.25, blue: 0.14), Color(red: 0.12, green: 0.11, blue: 0.1)]
        case .neonEQ: return [Color(red: 0.05, green: 0.02, blue: 0.15), Color(red: 0.5, green: 0.05, blue: 0.5)]
        case .splitFlap: return [Color(red: 0.12, green: 0.12, blue: 0.13), Color(red: 0.2, green: 0.2, blue: 0.22)]
        case .modernGlass: return [Color(red: 0.55, green: 0.65, blue: 0.9), Color(red: 0.92, green: 0.55, blue: 0.4)]
        }
    }

    private func skinPreviewIcon(_ skin: SkinID) -> String {
        switch skin {
        case .silverClassic, .graphiteClassic, .sunrise: return "opticaldisc"
        case .cassetteDeck: return "cassette"
        case .compactDisc, .pocketDisc: return "opticaldisc.fill"
        case .boombox: return "speaker.wave.2.fill"
        case .vinylTable: return "record.circle"
        case .receiver: return "slider.horizontal.3"
        case .neonEQ: return "waveform"
        case .splitFlap: return "square.split.2x2"
        case .modernGlass: return "rectangle.stack.fill"
        }
    }
}

struct QueueView: View {
    @EnvironmentObject private var player: PlayerController
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Now Playing") {
                    if let current = player.currentTrack {
                        HStack(spacing: 10) {
                            Image(systemName: "waveform")
                                .foregroundStyle(Color.wbAmber)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(current.title)
                                    .font(.subheadline.weight(.semibold))
                                Text(current.artistDisplay)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section("Up Next (\(max(0, player.queue.count - player.queueIndex - 1)))") {
                    if player.upNext.isEmpty {
                        Text("Nothing queued. Pick a song from your library.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(Array(player.upNext.enumerated()), id: \.element.id) { offset, track in
                        let index = player.queueIndex + 1 + offset
                        Button {
                            player.jumpToQueueIndex(index)
                            dismiss()
                        } label: {
                            HStack(spacing: 10) {
                                Text(track.title)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Spacer()
                                Text(track.durationText)
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .onDelete { offsets in
                        for offset in offsets.sorted(by: >) {
                            let index = player.queueIndex + 1 + offset
                            if index > player.queueIndex, index < player.queue.count {
                                player.removeFromQueue(at: index)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Up Next")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

struct EQView: View {
    @EnvironmentObject private var player: PlayerController
    @Environment(\.dismiss) private var dismiss

    private let bandNames = ["60", "150", "400", "1K", "2.4K", "6K"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Presets")
                            .font(.headline)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(PlayerController.eqPresets, id: \.name) { preset in
                                    Button {
                                        player.applyEQPreset(preset.name)
                                    } label: {
                                        Text(LocalizedStringKey(preset.name))
                                            .font(.subheadline.weight(.semibold))
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 8)
                                            .foregroundStyle(player.eqPresetName == preset.name ? Color.white : Color.primary)
                                            .background(player.eqPresetName == preset.name ? Color.wbAmber : Color(.secondarySystemBackground), in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        Text("6-Band Equalizer")
                            .font(.headline)
                        ForEach(0..<6, id: \.self) { index in
                            HStack(spacing: 12) {
                                Text(bandNames[index])
                                    .font(.caption.monospacedDigit())
                                    .frame(width: 40, alignment: .leading)
                                Slider(value: Binding(get: { Double(player.eqGains[index]) }, set: { newValue in
                                    var gains = player.eqGains
                                    gains[index] = Float(newValue)
                                    player.eqGains = gains
                                    player.eqPresetName = "Custom"
                                }), in: -12...12, step: 0.5)
                                .tint(Color.wbAmber)
                                Text(String(format: "%+.1f", player.eqGains[index]))
                                    .font(.caption.monospacedDigit())
                                    .frame(width: 44, alignment: .trailing)
                            }
                            .accessibilityLabel("\(bandNames[index]) hertz band")
                        }
                    }
                    .wbCard()
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Speed")
                                .font(.headline)
                            Spacer()
                            Text(String(format: "%.2fx", player.rate))
                                .font(.subheadline.weight(.bold).monospacedDigit())
                                .foregroundStyle(Color.wbAmber)
                        }
                        Slider(value: Binding(get: { Double(player.rate) }, set: { player.setRateFromStudio(Float($0)) }), in: 0.5...2.0, step: 0.05)
                            .tint(Color.wbAmber)
                        Text("Keeps the pitch natural for language practice and audiobooks.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        HStack {
                            Text("Pitch")
                                .font(.headline)
                            Spacer()
                            Text(String(format: "%+.0f semitones", player.pitchSemitones))
                                .font(.subheadline.weight(.bold).monospacedDigit())
                                .foregroundStyle(Color.wbAmber)
                        }
                        Slider(value: $player.pitchSemitones, in: -12...12, step: 1)
                            .tint(Color.wbAmber)
                        Button("Reset Pitch") { player.pitchSemitones = 0 }
                            .font(.footnote.weight(.semibold))
                    }
                    .wbCard()
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Volume")
                            .font(.headline)
                        Slider(value: $player.volume, in: 0...1)
                            .tint(Color.wbAmber)
                    }
                    .wbCard()
                    HStack(spacing: 12) {
                        Button {
                            player.shuffleEnabled.toggle()
                        } label: {
                            Label(player.shuffleEnabled ? "Shuffle On" : "Shuffle Off", systemImage: "shuffle")
                        }
                        .buttonStyle(WBSecondaryButtonStyle())
                        Button {
                            player.cycleRepeatMode()
                        } label: {
                            Label(repeatLabel, systemImage: repeatIcon)
                        }
                        .buttonStyle(WBSecondaryButtonStyle())
                    }
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Equalizer & Speed")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var repeatLabel: String {
        switch player.repeatMode {
        case .off: return String(localized: "Repeat Off")
        case .all: return String(localized: "Repeat All")
        case .one: return String(localized: "Repeat One")
        }
    }

    private var repeatIcon: String {
        switch player.repeatMode {
        case .off: return "repeat"
        case .all: return "repeat"
        case .one: return "repeat.1"
        }
    }
}
