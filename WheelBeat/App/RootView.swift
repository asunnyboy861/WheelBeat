import SwiftUI
import UniformTypeIdentifiers

struct RootView: View {
    @EnvironmentObject private var app: AppModel
    @State private var selectedTab = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $selectedTab) {
                LibraryView()
                    .tabItem { Label("Library", systemImage: "music.note.list") }
                    .tag(0)
                SearchView()
                    .tabItem { Label("Search", systemImage: "magnifyingglass") }
                    .tag(1)
                AILabView()
                    .tabItem { Label("AI Lab", systemImage: "sparkles") }
                    .tag(2)
                SettingsView()
                    .tabItem { Label("Settings", systemImage: "gearshape") }
                    .tag(3)
            }
            if app.player.currentTrack != nil && !app.showNowPlaying {
                MiniPlayerBar()
                    .padding(.horizontal, 12)
                    .padding(.bottom, 54)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sheet(isPresented: $app.showImportReport) {
            ImportReportView()
                .environmentObject(app)
        }
        .sheet(isPresented: $app.showPaywall) {
            PaywallView()
                .environmentObject(app)
        }
        .fullScreenCover(isPresented: $app.showNowPlaying) {
            NowPlayingHostView()
                .environmentObject(app)
                .environmentObject(app.player)
        }
        .sheet(isPresented: $app.showDoctor) {
            NavigationStack {
                LibraryDoctorView()
                    .environmentObject(app)
                    .environmentObject(app.player)
            }
        }
        .fileImporter(
            isPresented: $app.showImporter,
            allowedContentTypes: [.audio, .folder],
            allowsMultipleSelection: true
        ) { result in
            app.handleImporterResult(result)
        }
        .overlay(alignment: .top) {
            VStack(spacing: 8) {
                if let progress = app.importProgress, progress.isRunning {
                    importProgressBanner(progress)
                }
                if let message = app.undoMessage {
                    undoToast(message)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: app.undoMessage)
            .animation(.easeInOut(duration: 0.2), value: app.importProgress)
        }
        .alert("WheelBeat", isPresented: Binding(get: { app.globalError != nil }, set: { if !$0 { app.globalError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(app.globalError ?? "")
        }
        .onOpenURL { url in
            if url.scheme == "wheelbeat" {
                if url.host == "loop" {
                    app.player.clearLoop()
                }
                return
            }
            app.importFromOpenURL(url)
        }
    }

    private func importProgressBanner(_ progress: ImportProgress) -> some View {
        HStack(spacing: 12) {
            ProgressView(value: Double(progress.completed), total: Double(max(progress.total, 1)))
                .tint(Color.wbAmber)
                .frame(width: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text("Adding \(progress.completed) of \(progress.total)")
                    .font(.subheadline.weight(.semibold))
                Text(progress.currentName.isEmpty ? "You can keep listening while we finish." : progress.currentName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Button {
                Task { await app.importer.cancel() }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .accessibilityLabel("Cancel import")
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
    }

    private func undoToast(_ message: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Color.wbSuccess)
            Text(message)
                .font(.subheadline.weight(.medium))
                .lineLimit(2)
            Spacer()
            Button("Undo") {
                app.performUndo()
            }
            .font(.subheadline.weight(.bold))
            .foregroundStyle(Color.wbAmber)
            .accessibilityLabel("Undo")
            Button {
                app.dismissUndo()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            .accessibilityLabel("Dismiss")
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.15), radius: 12, y: 4)
    }
}

struct MiniPlayerBar: View {
    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var player: PlayerController
    @StateObject private var purchase = PurchaseManager.shared

    var body: some View {
        if let track = player.currentTrack {
            HStack(spacing: 12) {
                Button {
                    app.showNowPlaying = true
                } label: {
                    HStack(spacing: 10) {
                        TrackArtworkView(track: track, fileStore: app.fileStore, size: 44, cornerRadius: 10)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(track.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            HStack(spacing: 6) {
                                Text(track.artistDisplay)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                if player.isLooping, let region = player.currentLoopRegion {
                                    Text("A-B \(region.a.mmss)–\(region.b.mmss)")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(Color.wbAmber)
                                }
                            }
                        }
                    }
                }
                .buttonStyle(.plain)
                Spacer(minLength: 4)
                Button {
                    player.togglePlayPause()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(player.isPlaying ? "Pause" : "Play")
                Button {
                    player.next()
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .frame(width: 36, height: 40)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Next track")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color(.separator).opacity(0.3), lineWidth: 0.5)
            )
            .shadow(color: .black.opacity(0.14), radius: 12, y: 4)
        }
    }
}
