import Foundation
import SQLite3

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

final class AppDatabase: @unchecked Sendable {
    private var db: OpaquePointer?
    private let lock = NSLock()
    let path: String

    init(path: String) throws {
        self.path = path
        var handle: OpaquePointer?
        if sqlite3_open(path, &handle) != SQLITE_OK {
            let msg = handle.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "unknown"
            if let handle { sqlite3_close(handle) }
            throw NSError(domain: "AppDatabase", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unable to open database: \(msg)"])
        }
        self.db = handle
        try migrate()
    }

    deinit {
        if let db { sqlite3_close(db) }
    }

    private func migrate() throws {
        let sql = """
        PRAGMA journal_mode = WAL;
        PRAGMA foreign_keys = ON;
        CREATE TABLE IF NOT EXISTS track (
            id TEXT PRIMARY KEY,
            file_name TEXT NOT NULL,
            relative_path TEXT NOT NULL,
            content_hash TEXT NOT NULL UNIQUE,
            format TEXT NOT NULL,
            duration REAL NOT NULL,
            sample_rate REAL,
            bitrate INTEGER,
            folder TEXT NOT NULL DEFAULT '',
            file_title TEXT,
            file_artist TEXT,
            file_album TEXT,
            file_track_no INTEGER,
            file_genre TEXT,
            file_year INTEGER,
            display_title TEXT,
            display_artist TEXT,
            display_album TEXT,
            display_track_no INTEGER,
            display_genre TEXT,
            display_year INTEGER,
            artwork_file TEXT,
            has_embedded_art INTEGER NOT NULL DEFAULT 0,
            waveform_file TEXT,
            needs_review INTEGER NOT NULL DEFAULT 0,
            ai_state TEXT NOT NULL DEFAULT 'none',
            is_audiobook INTEGER NOT NULL DEFAULT 0,
            play_count INTEGER NOT NULL DEFAULT 0,
            last_played_at REAL,
            created_at REAL NOT NULL,
            updated_at REAL NOT NULL,
            is_demo INTEGER NOT NULL DEFAULT 0
        );
        CREATE INDEX IF NOT EXISTS idx_track_artist ON track(display_artist);
        CREATE INDEX IF NOT EXISTS idx_track_album ON track(display_album);
        CREATE INDEX IF NOT EXISTS idx_track_created ON track(created_at DESC);
        CREATE INDEX IF NOT EXISTS idx_track_review ON track(needs_review);
        CREATE TABLE IF NOT EXISTS loop_region (
            id TEXT PRIMARY KEY,
            track_id TEXT NOT NULL REFERENCES track(id) ON DELETE CASCADE,
            label TEXT NOT NULL DEFAULT '',
            start_sec REAL NOT NULL,
            end_sec REAL NOT NULL,
            loop_count INTEGER NOT NULL DEFAULT 0,
            gap_sec REAL NOT NULL DEFAULT 0,
            rate REAL NOT NULL DEFAULT 1.0,
            color_hex TEXT NOT NULL DEFAULT '#FF6A1A',
            sort_order INTEGER NOT NULL DEFAULT 0,
            created_at REAL NOT NULL,
            updated_at REAL NOT NULL
        );
        CREATE INDEX IF NOT EXISTS idx_loop_track ON loop_region(track_id, sort_order);
        CREATE TABLE IF NOT EXISTS playlist (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            kind TEXT NOT NULL DEFAULT 'manual',
            created_at REAL NOT NULL,
            updated_at REAL NOT NULL
        );
        CREATE TABLE IF NOT EXISTS playlist_item (
            playlist_id TEXT NOT NULL REFERENCES playlist(id) ON DELETE CASCADE,
            track_id TEXT NOT NULL REFERENCES track(id) ON DELETE CASCADE,
            position INTEGER NOT NULL,
            PRIMARY KEY (playlist_id, track_id)
        );
        CREATE TABLE IF NOT EXISTS playback_state (
            id INTEGER PRIMARY KEY CHECK (id = 1),
            track_id TEXT,
            position_sec REAL NOT NULL DEFAULT 0,
            queue_json TEXT,
            loop_json TEXT,
            updated_at REAL NOT NULL
        );
        CREATE TABLE IF NOT EXISTS ai_suggestion (
            id TEXT PRIMARY KEY,
            track_id TEXT REFERENCES track(id) ON DELETE CASCADE,
            batch_id TEXT,
            source TEXT NOT NULL,
            provider_model TEXT,
            before_json TEXT NOT NULL,
            suggestion_json TEXT NOT NULL,
            confidence REAL NOT NULL DEFAULT 0,
            needs_review INTEGER NOT NULL DEFAULT 1,
            state TEXT NOT NULL DEFAULT 'suggested',
            cache_key TEXT,
            created_at REAL NOT NULL,
            applied_at REAL
        );
        CREATE INDEX IF NOT EXISTS idx_ai_track ON ai_suggestion(track_id, created_at DESC);
        CREATE TABLE IF NOT EXISTS import_job (
            id TEXT PRIMARY KEY,
            source TEXT NOT NULL,
            state TEXT NOT NULL,
            total INTEGER NOT NULL DEFAULT 0,
            completed INTEGER NOT NULL DEFAULT 0,
            report_json TEXT,
            started_at REAL NOT NULL,
            updated_at REAL NOT NULL
        );
        """
        try withLock {
            try exec(sql)
        }
    }

    private func withLock<T>(_ body: () throws -> T) rethrows -> T {
        lock.lock()
        defer { lock.unlock() }
        return try body()
    }

    private func exec(_ sql: String) throws {
        var err: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &err) != SQLITE_OK {
            let message = err.map { String(cString: $0) } ?? "sqlite error"
            if let err { sqlite3_free(err) }
            throw NSError(domain: "AppDatabase", code: 2, userInfo: [NSLocalizedDescriptionKey: message])
        }
    }

    private func prepare(_ sql: String) throws -> OpaquePointer? {
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) != SQLITE_OK {
            let message = db.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "prepare error"
            throw NSError(domain: "AppDatabase", code: 3, userInfo: [NSLocalizedDescriptionKey: message])
        }
        return stmt
    }

    private func bindText(_ stmt: OpaquePointer?, _ index: Int32, _ value: String?) {
        if let value { sqlite3_bind_text(stmt, index, value, -1, SQLITE_TRANSIENT) } else { sqlite3_bind_null(stmt, index) }
    }

    private func bindDouble(_ stmt: OpaquePointer?, _ index: Int32, _ value: Double?) {
        if let value { sqlite3_bind_double(stmt, index, value) } else { sqlite3_bind_null(stmt, index) }
    }

    private func bindInt(_ stmt: OpaquePointer?, _ index: Int32, _ value: Int?) {
        if let value { sqlite3_bind_int64(stmt, index, Int64(value)) } else { sqlite3_bind_null(stmt, index) }
    }

    private func bindBool(_ stmt: OpaquePointer?, _ index: Int32, _ value: Bool) {
        sqlite3_bind_int(stmt, index, value ? 1 : 0)
    }

    private func text(_ stmt: OpaquePointer?, _ col: Int32) -> String? {
        guard sqlite3_column_type(stmt, col) != SQLITE_NULL, let c = sqlite3_column_text(stmt, col) else { return nil }
        return String(cString: c)
    }

    private func optDouble(_ stmt: OpaquePointer?, _ col: Int32) -> Double? {
        guard sqlite3_column_type(stmt, col) != SQLITE_NULL else { return nil }
        return sqlite3_column_double(stmt, col)
    }

    private func optInt(_ stmt: OpaquePointer?, _ col: Int32) -> Int? {
        guard sqlite3_column_type(stmt, col) != SQLITE_NULL else { return nil }
        return Int(sqlite3_column_int64(stmt, col))
    }

    private func run(_ sql: String, _ bind: (OpaquePointer?) -> Void) throws {
        try withLock {
            let stmt = try prepare(sql)
            defer { sqlite3_finalize(stmt) }
            bind(stmt)
            if sqlite3_step(stmt) != SQLITE_DONE {
                let message = db.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "step error"
                throw NSError(domain: "AppDatabase", code: 4, userInfo: [NSLocalizedDescriptionKey: message])
            }
        }
    }

    private func query<T>(_ sql: String, map: (OpaquePointer?) -> T) -> [T] {
        withLock {
            var results: [T] = []
            guard let stmt = try? prepare(sql) else { return results }
            defer { sqlite3_finalize(stmt) }
            while sqlite3_step(stmt) == SQLITE_ROW {
                results.append(map(stmt))
            }
            return results
        }
    }

    private func trackColumns() -> String {
        "id, file_name, relative_path, content_hash, format, duration, sample_rate, bitrate, folder, file_title, file_artist, file_album, file_track_no, file_genre, file_year, display_title, display_artist, display_album, display_track_no, display_genre, display_year, artwork_file, has_embedded_art, waveform_file, needs_review, ai_state, is_audiobook, play_count, last_played_at, created_at, updated_at, is_demo"
    }

    private func mapTrack(_ s: OpaquePointer?) -> Track {
        Track(
            id: text(s, 0) ?? "",
            fileName: text(s, 1) ?? "",
            relativePath: text(s, 2) ?? "",
            contentHash: text(s, 3) ?? "",
            format: text(s, 4) ?? "",
            duration: optDouble(s, 5) ?? 0,
            sampleRate: optDouble(s, 6),
            bitrate: optInt(s, 7),
            folder: text(s, 8) ?? "",
            fileTitle: text(s, 9),
            fileArtist: text(s, 10),
            fileAlbum: text(s, 11),
            fileTrackNo: optInt(s, 12),
            fileGenre: text(s, 13),
            fileYear: optInt(s, 14),
            displayTitle: text(s, 15),
            displayArtist: text(s, 16),
            displayAlbum: text(s, 17),
            displayTrackNo: optInt(s, 18),
            displayGenre: text(s, 19),
            displayYear: optInt(s, 20),
            artworkFileName: text(s, 21),
            hasEmbeddedArt: sqlite3_column_int(s, 22) != 0,
            waveformFileName: text(s, 23),
            needsReview: sqlite3_column_int(s, 24) != 0,
            aiState: text(s, 25) ?? "none",
            isAudiobook: sqlite3_column_int(s, 26) != 0,
            playCount: Int(sqlite3_column_int64(s, 27)),
            lastPlayedAt: optDouble(s, 28),
            createdAt: optDouble(s, 29) ?? 0,
            updatedAt: optDouble(s, 30) ?? 0,
            isDemo: sqlite3_column_int(s, 31) != 0
        )
    }

    func insertTrack(_ t: Track) throws {
        let sql = "INSERT OR IGNORE INTO track (\(trackColumns())) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)"
        try run(sql) { s in
            bindText(s, 1, t.id)
            bindText(s, 2, t.fileName)
            bindText(s, 3, t.relativePath)
            bindText(s, 4, t.contentHash)
            bindText(s, 5, t.format)
            bindDouble(s, 6, t.duration)
            bindDouble(s, 7, t.sampleRate)
            bindInt(s, 8, t.bitrate)
            bindText(s, 9, t.folder)
            bindText(s, 10, t.fileTitle)
            bindText(s, 11, t.fileArtist)
            bindText(s, 12, t.fileAlbum)
            bindInt(s, 13, t.fileTrackNo)
            bindText(s, 14, t.fileGenre)
            bindInt(s, 15, t.fileYear)
            bindText(s, 16, t.displayTitle)
            bindText(s, 17, t.displayArtist)
            bindText(s, 18, t.displayAlbum)
            bindInt(s, 19, t.displayTrackNo)
            bindText(s, 20, t.displayGenre)
            bindInt(s, 21, t.displayYear)
            bindText(s, 22, t.artworkFileName)
            bindBool(s, 23, t.hasEmbeddedArt)
            bindText(s, 24, t.waveformFileName)
            bindBool(s, 25, t.needsReview)
            bindText(s, 26, t.aiState)
            bindBool(s, 27, t.isAudiobook)
            bindInt(s, 28, t.playCount)
            bindDouble(s, 29, t.lastPlayedAt)
            bindDouble(s, 30, t.createdAt)
            bindDouble(s, 31, t.updatedAt)
            bindBool(s, 32, t.isDemo)
        }
    }

    func fetchTracks() -> [Track] {
        query("SELECT \(trackColumns()) FROM track ORDER BY created_at DESC, display_title COLLATE NOCASE ASC") { mapTrack($0) }
    }

    func track(id: String) -> Track? {
        withLock {
            guard let stmt = try? prepare("SELECT \(trackColumns()) FROM track WHERE id = ? LIMIT 1") else { return nil }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, 1, id)
            if sqlite3_step(stmt) == SQLITE_ROW {
                return mapTrack(stmt)
            }
            return nil
        }
    }

    func contains(hash: String) -> Bool {
        withLock {
            guard let stmt = try? prepare("SELECT 1 FROM track WHERE content_hash = ? LIMIT 1") else { return false }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, 1, hash)
            return sqlite3_step(stmt) == SQLITE_ROW
        }
    }

    func updateTrack(_ t: Track) throws {
        let sql = """
        UPDATE track SET display_title=?, display_artist=?, display_album=?, display_track_no=?, display_genre=?, display_year=?,
        artwork_file=?, has_embedded_art=?, waveform_file=?, needs_review=?, ai_state=?, play_count=?, last_played_at=?, updated_at=?, folder=?, is_demo=?
        WHERE id=?
        """
        try run(sql) { s in
            bindText(s, 1, t.displayTitle)
            bindText(s, 2, t.displayArtist)
            bindText(s, 3, t.displayAlbum)
            bindInt(s, 4, t.displayTrackNo)
            bindText(s, 5, t.displayGenre)
            bindInt(s, 6, t.displayYear)
            bindText(s, 7, t.artworkFileName)
            bindBool(s, 8, t.hasEmbeddedArt)
            bindText(s, 9, t.waveformFileName)
            bindBool(s, 10, t.needsReview)
            bindText(s, 11, t.aiState)
            bindInt(s, 12, t.playCount)
            bindDouble(s, 13, t.lastPlayedAt)
            bindDouble(s, 14, t.updatedAt)
            bindText(s, 15, t.folder)
            bindBool(s, 16, t.isDemo)
            bindText(s, 17, t.id)
        }
    }

    func setPlayed(trackID: String, at date: Date) {
        try? run("UPDATE track SET play_count = play_count + 1, last_played_at = ?, updated_at = ? WHERE id = ?") { s in
            bindDouble(s, 1, date.timeIntervalSince1970)
            bindDouble(s, 2, date.timeIntervalSince1970)
            bindText(s, 3, trackID)
        }
    }

    func deleteTrack(id: String) throws {
        try run("DELETE FROM track WHERE id = ?") { s in bindText(s, 1, id) }
    }

    func updateDisplay(trackID: String, snapshot: TrackFixSnapshot, needsReview: Bool, aiState: String) {
        try? run("UPDATE track SET display_title=?, display_artist=?, display_album=?, display_track_no=?, display_genre=?, display_year=?, needs_review=?, ai_state=?, updated_at=? WHERE id=?") { s in
            bindText(s, 1, snapshot.title)
            bindText(s, 2, snapshot.artist)
            bindText(s, 3, snapshot.album)
            bindInt(s, 4, snapshot.trackNo)
            bindText(s, 5, snapshot.genre)
            bindInt(s, 6, snapshot.year)
            bindBool(s, 7, needsReview)
            bindText(s, 8, aiState)
            bindDouble(s, 9, Date().timeIntervalSince1970)
            bindText(s, 10, trackID)
        }
    }

    func insertLoopRegion(_ r: LoopRegionRecord) throws {
        try run("INSERT OR REPLACE INTO loop_region (id, track_id, label, start_sec, end_sec, loop_count, gap_sec, rate, color_hex, sort_order, created_at, updated_at) VALUES (?,?,?,?,?,?,?,?,?,?,?,?)") { s in
            bindText(s, 1, r.id)
            bindText(s, 2, r.trackID)
            bindText(s, 3, r.label)
            bindDouble(s, 4, r.startSec)
            bindDouble(s, 5, r.endSec)
            bindInt(s, 6, r.loopCount)
            bindDouble(s, 7, r.gapSec)
            bindDouble(s, 8, r.rate)
            bindText(s, 9, r.colorHex)
            bindInt(s, 10, r.sortOrder)
            bindDouble(s, 11, r.createdAt)
            bindDouble(s, 12, r.updatedAt)
        }
    }

    func fetchLoopRegions(trackID: String) -> [LoopRegionRecord] {
        query("SELECT id, track_id, label, start_sec, end_sec, loop_count, gap_sec, rate, color_hex, sort_order, created_at, updated_at FROM loop_region WHERE track_id = ? ORDER BY sort_order ASC, created_at ASC", map: { s in
            LoopRegionRecord(
                id: text(s, 0) ?? "",
                trackID: text(s, 1) ?? "",
                label: text(s, 2) ?? "",
                startSec: optDouble(s, 3) ?? 0,
                endSec: optDouble(s, 4) ?? 0,
                loopCount: optInt(s, 5) ?? 0,
                gapSec: optDouble(s, 6) ?? 0,
                rate: optDouble(s, 7) ?? 1,
                colorHex: text(s, 8) ?? "#FF6A1A",
                sortOrder: optInt(s, 9) ?? 0,
                createdAt: optDouble(s, 10) ?? 0,
                updatedAt: optDouble(s, 11) ?? 0
            )
        })
    }

    func deleteLoopRegion(id: String) {
        try? run("DELETE FROM loop_region WHERE id = ?") { s in bindText(s, 1, id) }
    }

    func createPlaylist(name: String, kind: String = "manual") -> Playlist {
        let p = Playlist(id: UUID().uuidString, name: name, kind: kind, createdAt: Date().timeIntervalSince1970, updatedAt: Date().timeIntervalSince1970)
        try? run("INSERT INTO playlist (id, name, kind, created_at, updated_at) VALUES (?,?,?,?,?)") { s in
            bindText(s, 1, p.id)
            bindText(s, 2, p.name)
            bindText(s, 3, p.kind)
            bindDouble(s, 4, p.createdAt)
            bindDouble(s, 5, p.updatedAt)
        }
        return p
    }

    func fetchPlaylists() -> [Playlist] {
        query("SELECT id, name, kind, created_at, updated_at FROM playlist ORDER BY updated_at DESC", map: { s in
            Playlist(id: text(s, 0) ?? "", name: text(s, 1) ?? "", kind: text(s, 2) ?? "manual", createdAt: optDouble(s, 3) ?? 0, updatedAt: optDouble(s, 4) ?? 0)
        })
    }

    func deletePlaylist(id: String) {
        try? run("DELETE FROM playlist WHERE id = ?") { s in bindText(s, 1, id) }
    }

    func renamePlaylist(id: String, name: String) {
        try? run("UPDATE playlist SET name = ?, updated_at = ? WHERE id = ?") { s in
            bindText(s, 1, name)
            bindDouble(s, 2, Date().timeIntervalSince1970)
            bindText(s, 3, id)
        }
    }

    func addTrackToPlaylist(playlistID: String, trackID: String) {
        let next = playlistTrackCount(playlistID: playlistID)
        try? run("INSERT OR IGNORE INTO playlist_item (playlist_id, track_id, position) VALUES (?,?,?)") { s in
            bindText(s, 1, playlistID)
            bindText(s, 2, trackID)
            bindInt(s, 3, next)
        }
        try? run("UPDATE playlist SET updated_at = ? WHERE id = ?") { s in
            bindDouble(s, 1, Date().timeIntervalSince1970)
            bindText(s, 2, playlistID)
        }
    }

    func removeTrackFromPlaylist(playlistID: String, trackID: String) {
        try? run("DELETE FROM playlist_item WHERE playlist_id = ? AND track_id = ?") { s in
            bindText(s, 1, playlistID)
            bindText(s, 2, trackID)
        }
    }

    func playlistTrackCount(playlistID: String) -> Int {
        withLock {
            guard let stmt = try? prepare("SELECT COUNT(*) FROM playlist_item WHERE playlist_id = ?") else { return 0 }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, 1, playlistID)
            if sqlite3_step(stmt) == SQLITE_ROW { return Int(sqlite3_column_int64(stmt, 0)) }
            return 0
        }
    }

    func fetchTracksForPlaylist(playlistID: String) -> [Track] {
        withLock {
            var results: [Track] = []
            let cols = trackColumns().split(separator: ",").map { "t." + $0.trimmingCharacters(in: .whitespaces) }.joined(separator: ",")
            let sql = "SELECT \(cols) FROM track t JOIN playlist_item pi ON pi.track_id = t.id WHERE pi.playlist_id = ? ORDER BY pi.position ASC"
            guard let stmt = try? prepare(sql) else { return results }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, 1, playlistID)
            while sqlite3_step(stmt) == SQLITE_ROW {
                results.append(mapTrack(stmt))
            }
            return results
        }
    }

    func savePlaybackState(_ record: PlaybackStateRecord) {
        let queueJSON = (try? String(data: JSONEncoder().encode(record.queueIDs), encoding: .utf8)) ?? "[]"
        let loopJSON: String? = record.loop.flatMap { try? String(data: JSONEncoder().encode($0), encoding: .utf8) }
        try? run("INSERT OR REPLACE INTO playback_state (id, track_id, position_sec, queue_json, loop_json, updated_at) VALUES (1, ?, ?, ?, ?, ?)") { s in
            bindText(s, 1, record.trackID)
            bindDouble(s, 2, record.position)
            bindText(s, 3, queueJSON)
            bindText(s, 4, loopJSON)
            bindDouble(s, 5, Date().timeIntervalSince1970)
        }
    }

    func loadPlaybackState() -> PlaybackStateRecord? {
        query("SELECT track_id, position_sec, queue_json, loop_json FROM playback_state WHERE id = 1", map: { s in
            let queue = (text(s, 2) ?? "[]").data(using: .utf8).flatMap { try? JSONDecoder().decode([String].self, from: $0) } ?? []
            let loop = (text(s, 3) ?? "").data(using: .utf8).flatMap { try? JSONDecoder().decode(LoopRegionValue.self, from: $0) }
            return PlaybackStateRecord(trackID: text(s, 0), position: optDouble(s, 1) ?? 0, queueIDs: queue, loop: loop)
        }).first
    }

    func insertSuggestion(_ r: AISuggestionRecord) {
        try? run("INSERT OR REPLACE INTO ai_suggestion (id, track_id, batch_id, source, provider_model, before_json, suggestion_json, confidence, needs_review, state, cache_key, created_at, applied_at) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)") { s in
            bindText(s, 1, r.id)
            bindText(s, 2, r.trackID)
            bindText(s, 3, r.batchID)
            bindText(s, 4, r.source)
            bindText(s, 5, r.providerModel)
            bindText(s, 6, r.beforeJSON)
            bindText(s, 7, r.suggestionJSON)
            bindDouble(s, 8, r.confidence)
            bindBool(s, 9, r.needsReview)
            bindText(s, 10, r.state)
            bindText(s, 11, r.cacheKey)
            bindDouble(s, 12, r.createdAt)
            bindDouble(s, 13, r.appliedAt)
        }
    }

    func markSuggestionState(id: String, state: String) {
        try? run("UPDATE ai_suggestion SET state = ?, applied_at = ? WHERE id = ?") { s in
            bindText(s, 1, state)
            bindDouble(s, 2, Date().timeIntervalSince1970)
            bindText(s, 3, id)
        }
    }

    func fetchAppliedBatch(batchID: String) -> [AISuggestionRecord] {
        fetchSuggestionRows("SELECT id, track_id, batch_id, source, provider_model, before_json, suggestion_json, confidence, needs_review, state, cache_key, created_at, applied_at FROM ai_suggestion WHERE batch_id = ? AND state = 'applied' ORDER BY created_at ASC") { bindText($0, 1, batchID) }
    }

    private func fetchSuggestionRows(_ sql: String, bind: (OpaquePointer?) -> Void) -> [AISuggestionRecord] {
        var results: [AISuggestionRecord] = []
        lock.lock()
        defer { lock.unlock() }
        guard let stmt = try? prepare(sql) else { return results }
        defer { sqlite3_finalize(stmt) }
        bind(stmt)
        while sqlite3_step(stmt) == SQLITE_ROW {
            results.append(AISuggestionRecord(
                id: text(stmt, 0) ?? "",
                trackID: text(stmt, 1) ?? "",
                batchID: text(stmt, 2) ?? "",
                source: text(stmt, 3) ?? "",
                providerModel: text(stmt, 4),
                beforeJSON: text(stmt, 5) ?? "",
                suggestionJSON: text(stmt, 6) ?? "",
                confidence: optDouble(stmt, 7) ?? 0,
                needsReview: sqlite3_column_int(stmt, 8) != 0,
                state: text(stmt, 9) ?? "suggested",
                cacheKey: text(stmt, 10),
                createdAt: optDouble(stmt, 11) ?? 0,
                appliedAt: optDouble(stmt, 12)
            ))
        }
        return results
    }

    func fetchSuggestions(batchID: String) -> [AISuggestionRecord] {
        fetchSuggestionRows("SELECT id, track_id, batch_id, source, provider_model, before_json, suggestion_json, confidence, needs_review, state, cache_key, created_at, applied_at FROM ai_suggestion WHERE batch_id = ? ORDER BY created_at ASC") { bindText($0, 1, batchID) }
    }

    func fetchRecentSuggestions(limit: Int = 100) -> [AISuggestionRecord] {
        fetchSuggestionRows("SELECT id, track_id, batch_id, source, provider_model, before_json, suggestion_json, confidence, needs_review, state, cache_key, created_at, applied_at FROM ai_suggestion ORDER BY created_at DESC LIMIT \(limit)") { _ in }
    }

    func clearSuggestions() {
        try? run("DELETE FROM ai_suggestion") { _ in }
    }

    func logImportJob(source: String, report: ImportReport, startedAt: Double) {
        let id = UUID().uuidString
        let json = "{\"added\":\(report.added),\"duplicates\":\(report.duplicates),\"skipped\":\(report.skipped.count),\"needsAI\":\(report.needsAICount)}"
        try? run("INSERT INTO import_job (id, source, state, total, completed, report_json, started_at, updated_at) VALUES (?,?,?,?,?,?,?,?)") { s in
            bindText(s, 1, id)
            bindText(s, 2, source)
            bindText(s, 3, "completed")
            bindInt(s, 4, report.added + report.duplicates + report.skipped.count)
            bindInt(s, 5, report.added + report.duplicates + report.skipped.count)
            bindText(s, 6, json)
            bindDouble(s, 7, startedAt)
            bindDouble(s, 8, Date().timeIntervalSince1970)
        }
    }
}
