import SwiftUI

enum SearchScope: String, CaseIterable, Identifiable {
    case songs = "Songs"
    case albums = "Albums"
    case artists = "Artists"
    case playlists = "Playlists"
    case folders = "Folders"
    var id: String { rawValue }
}

struct SearchView: View {
    @EnvironmentObject private var app: AppModel
    @State private var query = ""
    @State private var scope: SearchScope = .songs
    @State private var recentSearches: [String] = UserDefaults.standard.stringArray(forKey: "wb.recentSearches") ?? []

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                scopeChips
                if trimmedQuery.isEmpty {
                    emptySearchState
                } else {
                    resultsList
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Search")
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Songs, albums, artists")
            .onSubmit(of: .search) {
                saveRecent(trimmedQuery)
            }
        }
    }

    private var scopeChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(SearchScope.allCases) { item in
                    Button {
                        scope = item
                        WBHaptics.selection()
                    } label: {
                        Text(LocalizedStringKey(item.rawValue))
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .foregroundStyle(scope == item ? Color.white : Color.primary)
                            .background(scope == item ? Color.wbAmber : Color(.secondarySystemBackground), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(LocalizedStringKey(item.rawValue)))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
    }

    private var emptySearchState: some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(Color.wbAmber)
                    .padding(.top, 50)
                Text("Search your library")
                    .font(.system(.title3, design: .rounded, weight: .bold))
                Text("Find songs, albums, artists, playlists, and folders in a blink.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
                if !recentSearches.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Recent searches")
                            .font(.headline)
                            .padding(.horizontal, 20)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], alignment: .leading, spacing: 8) {
                            ForEach(recentSearches, id: \.self) { term in
                                Button {
                                    query = term
                                } label: {
                                    Text(term)
                                        .font(.subheadline)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(Color(.secondarySystemBackground), in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                }
                Spacer(minLength: 40)
            }
        }
        .scrollIndicators(.hidden)
    }

    @ViewBuilder
    private var resultsList: some View {
        let q = trimmedQuery.lowercased()
        switch scope {
        case .songs:
            let matches = app.tracks.filter { "\($0.title) \($0.artist) \($0.album) \($0.genre) \($0.folder)".lowercased().contains(q) }.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            if matches.isEmpty {
                noResults
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(matches) { track in
                            TrackRow(track: track)
                            Divider().padding(.leading, 84)
                        }
                    }
                    .padding(.bottom, 100)
                }
                .scrollIndicators(.hidden)
            }
        case .albums:
            let matches = app.tracks.filter { "\($0.albumDisplay) \($0.artistDisplay)".lowercased().contains(q) }
            let groups = groupAlbums(matches)
            if groups.isEmpty { noResults } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(groups) { group in
                            NavigationLink {
                                TrackListView(title: group.name, subtitle: "\(group.tracks.count) tracks", tracks: group.tracks)
                            } label: {
                                resultRow(icon: "square.stack.fill", title: group.name, subtitle: group.artist)
                            }
                            .buttonStyle(.plain)
                            Divider().padding(.leading, 80)
                        }
                    }
                    .padding(.bottom, 100)
                }
                .scrollIndicators(.hidden)
            }
        case .artists:
            let matches = Dictionary(grouping: app.tracks.filter { $0.artistDisplay.lowercased().contains(q) }) { $0.artistDisplay }
            if matches.isEmpty { noResults } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(matches.keys.sorted(), id: \.self) { artist in
                            NavigationLink {
                                TrackListView(title: artist, subtitle: "\(matches[artist]?.count ?? 0) tracks", tracks: matches[artist] ?? [])
                            } label: {
                                resultRow(icon: "person.fill", title: artist, subtitle: "\(matches[artist]?.count ?? 0) tracks")
                            }
                            .buttonStyle(.plain)
                            Divider().padding(.leading, 80)
                        }
                    }
                    .padding(.bottom, 100)
                }
                .scrollIndicators(.hidden)
            }
        case .playlists:
            let matches = app.playlists.filter { $0.name.lowercased().contains(q) }
            if matches.isEmpty { noResults } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(matches) { playlist in
                            NavigationLink {
                                PlaylistDetailView(playlist: playlist)
                            } label: {
                                resultRow(icon: "music.note.list", title: playlist.name, subtitle: "\(app.db.playlistTrackCount(playlistID: playlist.id)) tracks")
                            }
                            .buttonStyle(.plain)
                            Divider().padding(.leading, 80)
                        }
                    }
                    .padding(.bottom, 100)
                }
                .scrollIndicators(.hidden)
            }
        case .folders:
            let matches = Dictionary(grouping: app.tracks.filter { ($0.folder.isEmpty ? String(localized: "Library") : $0.folder).lowercased().contains(q) }) { $0.folder.isEmpty ? String(localized: "Library") : $0.folder }
            if matches.isEmpty { noResults } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(matches.keys.sorted(), id: \.self) { folder in
                            NavigationLink {
                                TrackListView(title: folder, subtitle: "\(matches[folder]?.count ?? 0) tracks", tracks: matches[folder] ?? [])
                            } label: {
                                resultRow(icon: "folder.fill", title: folder, subtitle: "\(matches[folder]?.count ?? 0) tracks")
                            }
                            .buttonStyle(.plain)
                            Divider().padding(.leading, 80)
                        }
                    }
                    .padding(.bottom, 100)
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private var noResults: some View {
        VStack(spacing: 10) {
            Image(systemName: "music.note.list")
                .font(.system(size: 36))
                .foregroundStyle(.tertiary)
            Text("No matches for \"\(trimmedQuery)\"")
                .font(.subheadline.weight(.semibold))
            Text("Try a shorter word or a different category.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(.top, 60)
        .frame(maxWidth: .infinity)
    }

    private func resultRow(icon: String, title: String, subtitle: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Color.wbAmber)
                .frame(width: 48, height: 48)
                .background(Color.wbAmber.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(subtitle)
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

    private func groupAlbums(_ tracks: [Track]) -> [AlbumGroup] {
        var dict: [String: [Track]] = [:]
        for t in tracks {
            dict["\(t.albumDisplay)|\(t.artistDisplay)", default: []].append(t)
        }
        return dict.map { key, value in
            let parts = key.split(separator: "|", maxSplits: 1).map(String.init)
            return AlbumGroup(name: parts.first ?? String(localized: "Unknown Album"), artist: parts.count > 1 ? parts[1] : "", tracks: value)
        }
    }

    private func saveRecent(_ term: String) {
        guard !term.isEmpty else { return }
        var list = recentSearches.filter { $0.lowercased() != term.lowercased() }
        list.insert(term, at: 0)
        if list.count > 6 { list = Array(list.prefix(6)) }
        recentSearches = list
        UserDefaults.standard.set(list, forKey: "wb.recentSearches")
    }
}
