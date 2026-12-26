import SwiftUI

enum BrowseMode: String, CaseIterable, Identifiable {
    case songs = "Songs"
    case albums = "Albums"
    case artists = "Artists"
    case playlists = "Playlists"
    case folders = "Folders"
    var id: String { rawValue }
}

struct AlbumGroup: Identifiable, Hashable {
    let name: String
    let artist: String
    let tracks: [Track]
    var id: String { "\(name)|\(artist)" }
}

struct LibraryView: View {
    @EnvironmentObject private var app: AppModel
    @State private var browseMode: BrowseMode = .songs
    @State private var showNewPlaylistAlert = false
    @State private var newPlaylistName = ""

    private var needsReviewCount: Int {
        app.tracks.filter { $0.needsReview }.count
    }

    var body: some View {
        NavigationStack {
            Group {
                if app.tracks.isEmpty {
                    emptyState
                } else {
                    libraryContent
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Library")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        app.showImporter = true
                    } label: {
                        Label("Add Music", systemImage: "plus.circle.fill")
                            .font(.title3)
                    }
                    .accessibilityLabel("Add Music")
                }
            }
            .navigationDestination(for: AlbumGroup.self) { group in
                AlbumDetailView(group: group)
            }
            .alert("New Playlist", isPresented: $showNewPlaylistAlert) {
                TextField("Playlist name", text: $newPlaylistName)
                Button("Create") {
                    let name = newPlaylistName.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !name.isEmpty else { return }
                    _ = app.createPlaylist(name: name)
                    newPlaylistName = ""
                }
                Button("Cancel", role: .cancel) { newPlaylistName = "" }
            } message: {
                Text("Give your playlist a name.")
            }
        }
    }

    private var emptyState: some View {
        ScrollView {
            VStack(spacing: 22) {
                Spacer(minLength: 60)
                ZStack {
                    Circle()
                        .fill(Color.wbAmber.opacity(0.15))
                        .frame(width: 140, height: 140)
                    Image(systemName: "opticaldisc.fill")
                        .font(.system(size: 64, weight: .semibold))
                        .foregroundStyle(Color.wbAmber)
                }
                VStack(spacing: 8) {
                    Text("Your pocket is empty.")
                        .font(.system(.title, design: .rounded, weight: .bold))
                    Text("Bring in MP3s, FLACs, or your whole folder. No account. No ads.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
                VStack(spacing: 12) {
                    Button {
                        app.showImporter = true
                    } label: {
                        Label("Add Music", systemImage: "plus")
                    }
                    .buttonStyle(WBPrimaryButtonStyle())
                    .accessibilityLabel("Add Music")
                    .accessibilityIdentifier("addMusicButton")
                    Button {
                        app.addDemoTracks()
                    } label: {
                        HStack {
                            if app.isPreparingDemo { ProgressView().tint(.primary) }
                            Text(app.isPreparingDemo ? "Preparing demo..." : "Try a Demo")
                        }
                    }
                    .buttonStyle(WBSecondaryButtonStyle())
                    .disabled(app.isPreparingDemo)
                    .accessibilityLabel("Try a Demo")
                    .accessibilityIdentifier("tryDemoButton")
                    Text("3 original tracks. No import needed.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 28)
                Text("Your files stay on your iPhone.")
                    .font(.footnote)
                    .foregroundStyle(.tertiary)
                    .padding(.top, 8)
            }
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
        }
        .scrollIndicators(.hidden)
    }

    private var libraryContent: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 22) {
                if needsReviewCount > 0 {
                    NavigationLink {
                        LibraryDoctorView()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "wand.and.stars")
                                .font(.title2)
                                .foregroundStyle(Color.wbAmber)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(needsReviewCount) tracks could use a tag fix")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text("Fix your library with AI — preview every change.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(.tertiary)
                        }
                        .wbCard(padding: 14)
                        .padding(.horizontal, 20)
                    }
                    .buttonStyle(.plain)
                }
                recentlyAddedSection
                playlistsRow
                browseSection
            }
            .padding(.vertical, 12)
            .padding(.bottom, 160)
        }
        .scrollIndicators(.hidden)
    }

    private var recentlyAddedSection: some View {
        let albums = groupedAlbums(from: app.tracks.sorted { $0.createdAt > $1.createdAt })
        return VStack(alignment: .leading, spacing: 12) {
            SectionHeaderView(title: "Recently Added")
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 14) {
                    ForEach(albums.prefix(10)) { group in
                        NavigationLink(value: group) {
                            VStack(alignment: .leading, spacing: 6) {
                                TrackArtworkView(track: group.tracks.first, fileStore: app.fileStore, size: 132, cornerRadius: 18)
                                Text(group.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Text(group.artist)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            .frame(width: 132, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
            }
        }
    }

    @ViewBuilder
    private var playlistsRow: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionHeaderView(title: "Playlists")
                Button {
                    showNewPlaylistAlert = true
                } label: {
                    Label("New", systemImage: "plus")
                        .font(.footnote.weight(.semibold))
                        .padding(.trailing, 20)
                }
                .accessibilityLabel("New playlist")
            }
            if app.playlists.isEmpty {
                Text("Make a playlist for your commute, your workout, or a single album.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 20)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(app.playlists) { playlist in
                            NavigationLink {
                                PlaylistDetailView(playlist: playlist)
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    Image(systemName: playlist.kind == "smart" ? "sparkles" : "music.note.list")
                                        .font(.system(size: 26, weight: .semibold))
                                        .foregroundStyle(Color.wbAmber)
                                        .frame(width: 100, height: 100)
                                        .background(Color.wbAmber.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    Text(playlist.name)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(2)
                                    Text("\(app.db.playlistTrackCount(playlistID: playlist.id)) tracks")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .frame(width: 100, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 20)
                }
            }
        }
    }

    private var browseSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(BrowseMode.allCases) { mode in
                        Button {
                            browseMode = mode
                            WBHaptics.selection()
                        } label: {
                            Text(LocalizedStringKey(mode.rawValue))
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .foregroundStyle(browseMode == mode ? Color.white : Color.primary)
                                .background(browseMode == mode ? Color.wbAmber : Color(.secondarySystemBackground), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(LocalizedStringKey(mode.rawValue)))
                    }
                }
                .padding(.horizontal, 20)
            }
            switch browseMode {
            case .songs:
                songsList
            case .albums:
                albumsList
            case .artists:
                artistsList
            case .playlists:
                playlistsList
            case .folders:
                foldersList
            }
        }
    }

    private var songsList: some View {
        let sorted = app.tracks.sorted { lhs, rhs in
            lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }
        return LazyVStack(spacing: 0) {
            ForEach(sorted) { track in
                TrackRow(track: track)
                Divider().padding(.leading, 84)
            }
        }
    }

    private var albumsList: some View {
        let groups = groupedAlbums(from: app.tracks)
        return LazyVStack(spacing: 0) {
            ForEach(groups) { group in
                NavigationLink(value: group) {
                    HStack(spacing: 12) {
                        TrackArtworkView(track: group.tracks.first, fileStore: app.fileStore, size: 56, cornerRadius: 12)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(group.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Text("\(group.artist) · \(group.tracks.count) tracks")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                }
                .buttonStyle(.plain)
                Divider().padding(.leading, 88)
            }
        }
    }

    private var artistsList: some View {
        let groups = Dictionary(grouping: app.tracks) { $0.artistDisplay }
            .sorted { $0.key.localizedCaseInsensitiveCompare($1.key) == .orderedAscending }
        return LazyVStack(spacing: 0) {
            ForEach(groups, id: \.key) { artist, tracks in
                NavigationLink {
                    TrackListView(title: artist, subtitle: "\(tracks.count) tracks", tracks: tracks)
                } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle().fill(Color.wbAmber.opacity(0.15))
                            Text(String(artist.prefix(1)).uppercased())
                                .font(.headline.weight(.bold))
                                .foregroundStyle(Color.wbAmber)
                        }
                        .frame(width: 48, height: 48)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(artist)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text("\(tracks.count) tracks")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                }
                .buttonStyle(.plain)
                Divider().padding(.leading, 80)
            }
        }
    }

    private var playlistsList: some View {
        LazyVStack(spacing: 0) {
            if app.playlists.isEmpty {
                Text("No playlists yet. Tap New to make one.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 24)
            }
            ForEach(app.playlists) { playlist in
                NavigationLink {
                    PlaylistDetailView(playlist: playlist)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: playlist.kind == "smart" ? "sparkles" : "music.note.list")
                            .font(.title3)
                            .foregroundStyle(Color.wbAmber)
                            .frame(width: 48, height: 48)
                            .background(Color.wbAmber.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(playlist.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text("\(app.db.playlistTrackCount(playlistID: playlist.id)) tracks")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                }
                .buttonStyle(.plain)
                Divider().padding(.leading, 80)
            }
        }
    }

    private var foldersList: some View {
        let groups = Dictionary(grouping: app.tracks) { $0.folder.isEmpty ? String(localized: "Library") : $0.folder }
            .sorted { $0.key.localizedCaseInsensitiveCompare($1.key) == .orderedAscending }
        return LazyVStack(spacing: 0) {
            ForEach(groups, id: \.key) { folder, tracks in
                NavigationLink {
                    TrackListView(title: folder, subtitle: "\(tracks.count) tracks", tracks: tracks)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "folder.fill")
                            .font(.title3)
                            .foregroundStyle(Color.wbAmber)
                            .frame(width: 48, height: 48)
                            .background(Color.wbAmber.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(folder)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text("\(tracks.count) tracks")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                }
                .buttonStyle(.plain)
                Divider().padding(.leading, 80)
            }
        }
    }
}

extension LibraryView {
    func groupedAlbums(from tracks: [Track]) -> [AlbumGroup] {
        var dict: [String: [Track]] = [:]
        for t in tracks {
            let key = "\(t.albumDisplay)|\(t.artistDisplay)"
            dict[key, default: []].append(t)
        }
        return dict.map { key, items in
            let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
            let sortedItems = items.sorted { lhs, rhs in
                if let lt = lhs.trackNo, let rt = rhs.trackNo, lt != rt { return lt < rt }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
            return AlbumGroup(name: parts.first ?? "Unknown Album", artist: parts.count > 1 ? parts[1] : "Unknown Artist", tracks: sortedItems)
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}

struct TrackRow: View {
    @EnvironmentObject private var app: AppModel
    let track: Track
    var showAlbum: Bool = true
    var onRemove: (() -> Void)? = nil
    @State private var showPlaylistSheet = false
    @State private var showDeleteConfirm = false

    var body: some View {
        Button {
            app.play(track: track)
        } label: {
            HStack(spacing: 12) {
                TrackArtworkView(track: track, fileStore: app.fileStore, size: 56, cornerRadius: 12)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(track.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        if track.needsReview {
                            Text("Review")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(Color.wbWarning)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.wbWarning.opacity(0.15), in: Capsule())
                        }
                    }
                    Text(showAlbum ? "\(track.artistDisplay) · \(track.albumDisplay)" : track.artistDisplay)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Text(track.durationText)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                Menu {
                    Button {
                        app.play(track: track)
                    } label: {
                        Label("Play", systemImage: "play.fill")
                    }
                    Button {
                        showPlaylistSheet = true
                    } label: {
                        Label("Add to Playlist", systemImage: "text.badge.plus")
                    }
                    if let onRemove {
                        Button(role: .destructive) {
                            onRemove()
                        } label: {
                            Label("Remove from Playlist", systemImage: "minus.circle")
                        }
                    }
                    Divider()
                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 36, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("More options for \(track.title)")
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showPlaylistSheet) {
            AddToPlaylistSheet(track: track)
                .environmentObject(app)
                .presentationDetents([.medium, .large])
        }
        .confirmationDialog("Delete \"\(track.title)\"?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete Track", role: .destructive) {
                app.deleteTrack(track)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The file moves to Recently Deleted. You can undo right after.")
        }
    }
}

struct AddToPlaylistSheet: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    let track: Track
    @State private var newName = ""

    var body: some View {
        NavigationStack {
            List {
                Section("Add to") {
                    if app.playlists.isEmpty {
                        Text("No playlists yet. Create one below.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(app.playlists) { playlist in
                        Button {
                            app.addTrack(track, to: playlist)
                            WBHaptics.success()
                            dismiss()
                        } label: {
                            HStack {
                                Image(systemName: playlist.kind == "smart" ? "sparkles" : "music.note.list")
                                    .foregroundStyle(Color.wbAmber)
                                Text(playlist.name)
                                Spacer()
                                Text("\(app.db.playlistTrackCount(playlistID: playlist.id))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section("New Playlist") {
                    HStack {
                        TextField("Playlist name", text: $newName)
                        Button("Create") {
                            let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !name.isEmpty else { return }
                            let playlist = app.createPlaylist(name: name)
                            app.addTrack(track, to: playlist)
                            newName = ""
                            WBHaptics.success()
                            dismiss()
                        }
                        .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .navigationTitle("Add to Playlist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

struct AlbumDetailView: View {
    @EnvironmentObject private var app: AppModel
    let group: AlbumGroup

    private var liveTracks: [Track] {
        group.tracks.compactMap { item in app.tracks.first(where: { $0.id == item.id }) }
    }

    var body: some View {
        let items = liveTracks
        ScrollView {
            VStack(spacing: 18) {
                HStack(alignment: .bottom, spacing: 16) {
                    TrackArtworkView(track: items.first ?? group.tracks.first, fileStore: app.fileStore, size: 140, cornerRadius: 20)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(group.name)
                            .font(.system(.title2, design: .rounded, weight: .bold))
                            .lineLimit(3)
                        Text(group.artist)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text("\(items.count) tracks · \(formattedPlaylistDuration(items))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button {
                            if !items.isEmpty { app.playPlaylistTracks(items) }
                        } label: {
                            Label("Play All", systemImage: "play.fill")
                                .font(.subheadline.weight(.semibold))
                        }
                        .buttonStyle(WBPrimaryButtonStyle())
                        .frame(maxWidth: 160)
                        .padding(.top, 4)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                LazyVStack(spacing: 0) {
                    ForEach(items) { track in
                        TrackRow(track: track, showAlbum: false)
                        Divider().padding(.leading, 84)
                    }
                }
            }
            .padding(.bottom, 100)
        }
        .scrollIndicators(.hidden)
        .background(Color(.systemGroupedBackground))
        .navigationTitle(LocalizedStringKey(group.name))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct TrackListView: View {
    @EnvironmentObject private var app: AppModel
    let title: String
    let subtitle: String
    let tracks: [Track]

    var body: some View {
        let live = tracks.compactMap { item in app.tracks.first(where: { $0.id == item.id }) }
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 20)
                if !live.isEmpty {
                    Button {
                        app.playPlaylistTracks(live)
                    } label: {
                        Label("Play All", systemImage: "play.fill")
                    }
                    .buttonStyle(WBPrimaryButtonStyle())
                    .padding(.horizontal, 20)
                }
                LazyVStack(spacing: 0) {
                    ForEach(live) { track in
                        TrackRow(track: track)
                        Divider().padding(.leading, 84)
                    }
                }
            }
            .padding(.top, 12)
            .padding(.bottom, 100)
        }
        .scrollIndicators(.hidden)
        .background(Color(.systemGroupedBackground))
        .navigationTitle(LocalizedStringKey(title))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PlaylistDetailView: View {
    @EnvironmentObject private var app: AppModel
    let playlist: Playlist
    @State private var showRename = false
    @State private var newName = ""
    @State private var showDeleteConfirm = false

    private var items: [Track] {
        app.db.fetchTracksForPlaylist(playlistID: playlist.id)
    }

    var body: some View {
        let tracks = items
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    Image(systemName: playlist.kind == "smart" ? "sparkles" : "music.note.list")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(Color.wbAmber)
                        .frame(width: 88, height: 88)
                        .background(Color.wbAmber.opacity(0.12), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(playlist.name)
                            .font(.system(.title2, design: .rounded, weight: .bold))
                        Text("\(tracks.count) tracks · \(formattedPlaylistDuration(tracks))")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                if tracks.isEmpty {
                    VStack(spacing: 8) {
                        Text("This playlist is empty.")
                            .font(.headline)
                        Text("Tap the ··· menu on any song and choose Add to Playlist.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(28)
                    .wbCard()
                    .padding(.horizontal, 20)
                } else {
                    Button {
                        app.player.playTracks(tracks, startAt: 0)
                        app.showNowPlaying = true
                    } label: {
                        Label("Play All", systemImage: "play.fill")
                    }
                    .buttonStyle(WBPrimaryButtonStyle())
                    .padding(.horizontal, 20)
                    LazyVStack(spacing: 0) {
                        ForEach(tracks) { track in
                            TrackRow(track: track) {
                                app.removeTrack(track, from: playlist)
                            }
                            Divider().padding(.leading, 84)
                        }
                    }
                }
            }
            .padding(.bottom, 100)
        }
        .scrollIndicators(.hidden)
        .background(Color(.systemGroupedBackground))
        .navigationTitle(LocalizedStringKey(playlist.name))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        newName = playlist.name
                        showRename = true
                    } label: {
                        Label("Rename Playlist", systemImage: "pencil")
                    }
                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Label("Delete Playlist", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("Playlist options")
            }
        }
        .alert("Rename Playlist", isPresented: $showRename) {
            TextField("Playlist name", text: $newName)
            Button("Save") {
                let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !name.isEmpty { app.renamePlaylist(playlist, to: name) }
            }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Delete this playlist?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete Playlist", role: .destructive) {
                app.deletePlaylist(playlist)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your music files stay in your library.")
        }
    }
}

struct ImportReportView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if let report = app.importReport {
                        VStack(spacing: 10) {
                            Image(systemName: report.added > 0 ? "checkmark.circle.fill" : "info.circle.fill")
                                .font(.system(size: 54))
                                .foregroundStyle(report.added > 0 ? Color.wbSuccess : Color.wbAmber)
                            Text(report.added > 0 ? "\(report.added) songs ready." : "Nothing new was added.")
                                .font(.system(.title2, design: .rounded, weight: .bold))
                            Text(summaryLine(report))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.top, 16)
                        if !report.skipped.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Skipped files")
                                    .font(.headline)
                                ForEach(report.skipped) { item in
                                    HStack(spacing: 10) {
                                        Image(systemName: icon(for: item.reason))
                                            .foregroundStyle(Color.wbWarning)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(item.name)
                                                .font(.subheadline)
                                                .lineLimit(1)
                                            Text(LocalizedStringKey(item.reason.rawValue))
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                    }
                                }
                            }
                            .wbCard()
                        }
                        if report.added > 0 {
                            VStack(spacing: 12) {
                                Button {
                                    dismiss()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                        app.playAll()
                                    }
                                } label: {
                                    Label("Play All", systemImage: "play.fill")
                                }
                                .buttonStyle(WBPrimaryButtonStyle())
                                if report.needsAICount > 0 {
                                    Button {
                                        dismiss()
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                            app.showDoctor = true
                                        }
                                    } label: {
                                        Label("Fix \(report.needsAICount) with AI", systemImage: "wand.and.stars")
                                    }
                                    .buttonStyle(WBSecondaryButtonStyle())
                                }
                                Button("Not Now") {
                                    dismiss()
                                }
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                            }
                            .padding(.top, 4)
                        } else {
                            Button("Done") { dismiss() }
                                .buttonStyle(WBPrimaryButtonStyle())
                        }
                    }
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Import Report")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private func summaryLine(_ report: ImportReport) -> String {
        var parts: [String] = []
        if report.duplicates > 0 { parts.append("\(report.duplicates) duplicates skipped") }
        if !report.skipped.isEmpty { parts.append("\(report.skipped.count) couldn't be added") }
        if report.needsAICount > 0 { parts.append("\(report.needsAICount) could use a tag fix") }
        if report.folderCount > 0 { parts.append("\(report.folderCount) folders scanned") }
        if parts.isEmpty { return String(localized: "Your library is up to date.") }
        return parts.joined(separator: " · ")
    }

    private func icon(for reason: ImportSkipReason) -> String {
        switch reason {
        case .unsupported: return "doc.questionmark"
        case .drmProtected: return "lock.fill"
        case .corrupt: return "exclamationmark.triangle.fill"
        case .notPlayable: return "play.slash.fill"
        case .noSpace: return "internaldrive.fill"
        case .copyFailed: return "xmark.circle.fill"
        }
    }
}
