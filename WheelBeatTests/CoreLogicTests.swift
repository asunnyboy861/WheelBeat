import XCTest
@testable import WheelBeat

@MainActor
final class CoreLogicTests: XCTestCase {
    func testCleanerParsesTrackPrefixAndArtistTitle() {
        let result = DeterministicCleaner.clean(fileName: "01 - Artist - Song.mp3", rawTitle: nil, rawArtist: nil, rawAlbum: nil, rawTrackNo: nil)
        XCTAssertEqual(result.trackNo, 1)
        XCTAssertEqual(result.artist, "Artist")
        XCTAssertEqual(result.title, "Song")
        XCTAssertTrue(result.needsReview)
    }

    func testCleanerStripsExtensionFromTitle() {
        let result = DeterministicCleaner.clean(fileName: "Song.mp3", rawTitle: "Song.mp3", rawArtist: "Band", rawAlbum: "Record", rawTrackNo: nil)
        XCTAssertEqual(result.title, "Song")
        XCTAssertEqual(result.artist, "Band")
        XCTAssertEqual(result.album, "Record")
        XCTAssertFalse(result.needsReview)
    }

    func testCleanerHandlesDotsAndUnderscores() {
        let result = DeterministicCleaner.clean(fileName: "12. My_Song_Name.flac", rawTitle: nil, rawArtist: nil, rawAlbum: nil, rawTrackNo: nil)
        XCTAssertEqual(result.trackNo, 12)
        XCTAssertEqual(result.title, "My_Song_Name")
        XCTAssertNil(result.artist)
    }

    func testCleanerKeepsTaggedTitleWithDash() {
        let result = DeterministicCleaner.clean(fileName: "track.mp3", rawTitle: "Love - Live", rawArtist: "Artist", rawAlbum: "Album", rawTrackNo: 4)
        XCTAssertEqual(result.title, "Love - Live")
        XCTAssertEqual(result.artist, "Artist")
        XCTAssertEqual(result.album, "Album")
        XCTAssertEqual(result.trackNo, 4)
    }

    func testValidatorFiltersUnknownIDsAndClamps() {
        let json = """
        {"fixes":[
          {"id":"a","title":"One","artist":"A","album":"X","trackNo":1200,"year":3000,"confidence":5,"needsReview":false,"reason":"ok"},
          {"id":"zzz","title":"Ghost","confidence":0.99},
          {"id":"a","title":"Duplicate","confidence":0.5}
        ]}
        """
        let results = ResponseValidator.validateFixes(rawJSON: json, allowedIDs: ["a", "b"])
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].id, "a")
        XCTAssertNil(results[0].trackNo)
        XCTAssertNil(results[0].year)
        XCTAssertEqual(results[0].confidence, 1.0)
    }

    func testValidatorRejectsGarbage() {
        let results = ResponseValidator.validateFixes(rawJSON: "not json", allowedIDs: ["a"])
        XCTAssertTrue(results.isEmpty)
    }

    func testValidatorStripsCodeFences() {
        let json = """
        ```json
        {"fixes":[{"id":"b","title":"Fixed","confidence":0.95,"needsReview":false}]}
        ```
        """
        let results = ResponseValidator.validateFixes(rawJSON: json, allowedIDs: ["b"])
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].title, "Fixed")
    }

    func testRouterProUsesGLMForBatch() {
        let router = AIRouter()
        let inputs = AIRouterInputs(isPro: true, byoEnabled: false, appleOnDeviceAvailable: false, pccAvailable: false, pccLimitReached: false, freeQuickRemaining: 15, freePlaylistRemaining: 3)
        XCTAssertEqual(router.backend(for: .batchLibrary, inputs), .glmHosted)
    }

    func testRouterFreeBatchBlocked() {
        let router = AIRouter()
        let inputs = AIRouterInputs(isPro: false, byoEnabled: false, appleOnDeviceAvailable: true, pccAvailable: false, pccLimitReached: false, freeQuickRemaining: 15, freePlaylistRemaining: 3)
        XCTAssertNil(router.backend(for: .batchLibrary, inputs))
        XCTAssertEqual(router.backend(for: .quickFix, inputs), .appleOnDevice)
    }

    func testRouterBYOOverridesEverything() {
        let router = AIRouter()
        let inputs = AIRouterInputs(isPro: false, byoEnabled: true, appleOnDeviceAvailable: true, pccAvailable: true, pccLimitReached: false, freeQuickRemaining: 0, freePlaylistRemaining: 0)
        XCTAssertEqual(router.backend(for: .batchLibrary, inputs), .byo)
    }

    func testRouterFreeQuotaExhaustedReturnsNil() {
        let router = AIRouter()
        let inputs = AIRouterInputs(isPro: false, byoEnabled: false, appleOnDeviceAvailable: true, pccAvailable: false, pccLimitReached: false, freeQuickRemaining: 0, freePlaylistRemaining: 0)
        XCTAssertNil(router.backend(for: .quickFix, inputs))
        XCTAssertNil(router.backend(for: .smartPlaylist, inputs))
    }

    func testPauseSnapFindsQuietPoint() {
        var peaks = [Float](repeating: 0.8, count: 100)
        for i in 40...46 { peaks[i] = 0.01 }
        let snapped = WaveformAnalyzer.snapToPause(peaks: peaks, near: 3.0, duration: 10.0, forward: true)
        XCTAssertGreaterThanOrEqual(snapped, 3.8)
        XCTAssertLessThanOrEqual(snapped, 4.7)
    }

    func testAutoSegmentsSplitsOnSilence() {
        var peaks = [Float](repeating: 0.7, count: 200)
        for i in 60...79 { peaks[i] = 0.0 }
        for i in 130...149 { peaks[i] = 0.0 }
        let segments = WaveformAnalyzer.autoSegments(peaks: peaks, duration: 200)
        XCTAssertGreaterThanOrEqual(segments.count, 3)
        XCTAssertTrue(segments.first?.start ?? 1 == 0)
    }

    func testDuplicateGroupsDetectSameTitleSimilarLength() {
        let a = Track(fileName: "a.mp3", relativePath: "a.mp3", contentHash: "hash-a", format: "mp3", duration: 200, displayTitle: "Hello", displayArtist: "Adele")
        let b = Track(fileName: "b.mp3", relativePath: "b.mp3", contentHash: "hash-b", format: "mp3", duration: 201, displayTitle: "Hello", displayArtist: "Adele")
        let c = Track(fileName: "c.mp3", relativePath: "c.mp3", contentHash: "hash-c", format: "mp3", duration: 300, displayTitle: "Hello", displayArtist: "Adele")
        let groups = LibraryAIService.findDuplicateGroups([a, b, c])
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups[0].tracks.count, 2)
    }

    func testLocalSmartPlaylistMatchesKeyword() {
        let a = Track(fileName: "a.mp3", relativePath: "a.mp3", contentHash: "h1", format: "mp3", duration: 200, displayTitle: "Morning Run", displayArtist: "Runner")
        let b = Track(fileName: "b.mp3", relativePath: "b.mp3", contentHash: "h2", format: "mp3", duration: 180, displayTitle: "Slow Ballad", displayArtist: "Singer")
        let plan = LibraryAIService.localSmartPlaylist(prompt: "morning run", tracks: [a, b])
        XCTAssertEqual(plan.trackIds, [a.id])
    }

    func testLocalPassProducesSuggestionForMessyTrack() {
        let messy = Track(fileName: "01 - The Band - Great Song.mp3", relativePath: "x.mp3", contentHash: "h", format: "mp3", duration: 200, folder: "Best Of 90s", displayTitle: "01 - The Band - Great Song.mp3", displayArtist: "", displayAlbum: "", displayTrackNo: nil, needsReview: true)
        let result = LibraryAIService.localPass(on: [messy])
        XCTAssertEqual(result.suggestions.count, 1)
        let s = result.suggestions[0]
        XCTAssertEqual(s.after.trackNo, 1)
        XCTAssertEqual(s.after.title, "The Band - Great Song")
        XCTAssertFalse(s.after.album.isEmpty)
        XCTAssertTrue(s.needsReview)
    }

    func testLocalPassSkipsCleanTrack() {
        let clean = Track(fileName: "song.mp3", relativePath: "x.mp3", contentHash: "h2", format: "mp3", duration: 200, displayTitle: "Song", displayArtist: "Artist", displayAlbum: "Album", needsReview: false)
        let result = LibraryAIService.localPass(on: [clean])
        XCTAssertTrue(result.suggestions.isEmpty)
        XCTAssertTrue(result.remainingTracks.isEmpty)
    }

    func testParseTracklistText() {
        let text = """
        1. First Song 3:21
        2. Second Song
        10) Tenth Track 4:02
        Album Notes
        """
        let titles = LibraryAIService.parseTracklistText(text)
        XCTAssertEqual(titles, ["First Song", "Second Song", "Tenth Track"])
    }
}
