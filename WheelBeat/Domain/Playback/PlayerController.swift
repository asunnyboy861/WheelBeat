import Foundation
import Combine
import UIKit

@MainActor
final class PlayerController: NSObject, ObservableObject {
    let engine = PlaybackEngine()
    private let db: AppDatabase
    private let fileStore: FileStore
    private let nowPlaying = NowPlayingCenter()
    private let liveActivity = LiveActivityManager()

    @Published private(set) var queue: [Track] = []
    @Published private(set) var queueIndex: Int = 0
    @Published private(set) var currentTrack: Track?
    @Published private(set) var isPlaying = false
    @Published private(set) var position: Double = 0
    @Published private(set) var duration: Double = 0
    @Published var rate: Float = 1.0 {
        didSet { engine.setRate(min(max(rate, 0.5), 2.0)) }
    }
    @Published var pitchSemitones: Double = 0 {
        didSet { engine.setPitch(semitones: pitchSemitones) }
    }
    @Published var volume: Float = 0.9 {
        didSet { engine.volume = volume }
    }
    @Published var shuffleEnabled = false
    @Published var repeatMode: RepeatMode = .off
    @Published var eqPresetName: String = "Flat"
    @Published var eqGains: [Float] = [0, 0, 0, 0, 0, 0] {
        didSet { engine.applyEQ(eqGains) }
    }
    @Published private(set) var sleepTimerEnd: Date?
    @Published private(set) var sleepTimerRemaining: TimeInterval = 0
    @Published var trainerEnabled = false
    @Published var trainerTargetRate: Float = 1.0
    @Published var trainerEveryLoops: Int = 2
    @Published private(set) var loopsCompleted = 0
    @Published private(set) var lastError: String?

    private var loopCountSetting = 0
    private var gapSetting: Double = 0
    private var timer: Timer?
    private var lastTickPosition: Double = 0
    private var shuffledOrder: [Int] = []
    private var loadTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()
    private var tickCount = 0
    var onTrackStarted: ((Track) -> Void)?
    var onTrackDeleted: ((Track) -> Void)?

    static let eqPresets: [(name: String, gains: [Float])] = [
        ("Flat", [0, 0, 0, 0, 0, 0]),
        ("Rock", [4, 3, -1, -2, 2, 4]),
        ("Pop", [-1, 2, 4, 3, 1, -1]),
        ("Jazz", [3, 1, -1, 1, 2, 3]),
        ("Classical", [3, 2, 0, 0, 2, 3]),
        ("Bass", [8, 6, 3, 0, 0, 0]),
        ("Vocal", [-2, 0, 4, 5, 3, 0])
    ]

    init(db: AppDatabase, fileStore: FileStore) {
        self.db = db
        self.fileStore = fileStore
        super.init()
        engine.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
        engine.onTrackEnded = { [weak self] _ in
            self?.handleTrackEnded()
        }
        nowPlaying.onPlay = { [weak self] in self?.play() }
        nowPlaying.onPause = { [weak self] in self?.pause() }
        nowPlaying.onToggle = { [weak self] in self?.togglePlayPause() }
        nowPlaying.onNext = { [weak self] in self?.next() }
        nowPlaying.onPrevious = { [weak self] in self?.previous() }
        nowPlaying.onSeek = { [weak self] time in self?.seek(to: time) }
        let loadedVolume = UserDefaults.standard.object(forKey: "wb.volume") as? Float ?? 0.9
        volume = loadedVolume
        engine.volume = loadedVolume
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    var upNext: [Track] {
        guard queueIndex + 1 < queue.count else { return [] }
        return Array(queue[(queueIndex + 1)...])
    }

    var currentLoopRegion: LoopRegionValue? { engine.loopRegion }
    var pendingATime: TimeInterval? { engine.pendingATime }
    var isLooping: Bool { engine.isLooping }

    func playTracks(_ tracks: [Track], startAt index: Int) {
        guard !tracks.isEmpty, index >= 0, index < tracks.count else { return }
        queue = tracks
        shuffledOrder = []
        if shuffleEnabled {
            let selected = tracks[index]
            var rest = tracks.enumerated().filter { $0.offset != index }.map { $0.element }
            rest.shuffle()
            queue = [selected] + rest
            queueIndex = 0
        } else {
            queueIndex = index
        }
        loadAndPlay(queue[queueIndex])
    }

    private func loadAndPlay(_ track: Track, startAt: Double = 0) {
        loadTask?.cancel()
        currentTrack = track
        duration = max(track.duration, 0.01)
        position = startAt
        lastTickPosition = startAt
        loopsCompleted = 0
        isPlaying = false
        lastError = nil
        let url = fileStore.mediaURL(for: track)
        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                try await self.engine.load(url: url, trackID: track.id)
                if startAt > 0 { self.engine.seek(to: startAt) }
                self.applySettingsToEngine()
                self.engine.play()
                self.isPlaying = self.engine.isPlaying
                self.onTrackStarted?(track)
                self.db.setPlayed(trackID: track.id, at: Date())
                self.updateNowPlaying()
                self.saveState()
            } catch {
                self.isPlaying = false
                self.lastError = String(localized: "That file couldn't be played. Your original file is safe.")
            }
        }
    }

    private func applySettingsToEngine() {
        engine.setRate(rate)
        engine.setPitch(semitones: pitchSemitones)
        engine.volume = volume
        engine.applyEQ(eqGains)
        engine.loopCountLimit = loopCountSetting
        engine.gapSeconds = gapSetting
    }

    func play() {
        guard currentTrack != nil else { return }
        if case .paused = engine.state, engine.position >= engine.duration - 0.05, !engine.isLooping {
            seek(to: 0)
        }
        engine.play()
        isPlaying = engine.isPlaying
        updateNowPlaying()
        saveState()
    }

    func pause() {
        engine.pause()
        isPlaying = false
        updateNowPlaying()
        saveState()
        liveActivity.updatePlaying(false)
    }

    func togglePlayPause() {
        if isPlaying || engine.state == .playing {
            pause()
        } else {
            play()
        }
    }

    func next() {
        guard !queue.isEmpty else { return }
        if let idx = nextIndex(auto: false) {
            queueIndex = idx
            loadAndPlay(queue[idx])
        } else {
            engine.stop()
            isPlaying = false
            position = 0
            updateNowPlaying()
        }
    }

    func previous() {
        guard !queue.isEmpty else { return }
        if position > 3 {
            seek(to: 0)
            return
        }
        let idx = queueIndex > 0 ? queueIndex - 1 : (repeatMode == .all ? queue.count - 1 : 0)
        queueIndex = idx
        loadAndPlay(queue[idx])
    }

    private func nextIndex(auto: Bool) -> Int? {
        guard !queue.isEmpty else { return nil }
        if shuffleEnabled {
            if shuffledOrder.count != queue.count {
                shuffledOrder = Array(queue.indices)
                if let pos = shuffledOrder.firstIndex(of: queueIndex) {
                    shuffledOrder.remove(at: pos)
                    shuffledOrder.insert(queueIndex, at: 0)
                    let tail = shuffledOrder.dropFirst().shuffled()
                    shuffledOrder = [queueIndex] + Array(tail)
                }
            }
            if let pos = shuffledOrder.firstIndex(of: queueIndex) {
                let nextPos = pos + 1
                if nextPos < shuffledOrder.count { return shuffledOrder[nextPos] }
            }
            return repeatMode == .all ? shuffledOrder.first : nil
        }
        let next = queueIndex + 1
        if next < queue.count { return next }
        return repeatMode == .all ? 0 : nil
    }

    private func handleTrackEnded() {
        if repeatMode == .one {
            seek(to: 0)
            play()
            return
        }
        if let idx = nextIndex(auto: true) {
            queueIndex = idx
            loadAndPlay(queue[idx])
        } else {
            isPlaying = false
            position = duration
            updateNowPlaying()
            saveState()
            liveActivity.end()
        }
    }

    func seek(to time: Double) {
        let clamped = min(max(0, time), max(0, duration))
        engine.seek(to: clamped)
        position = clamped
        lastTickPosition = clamped
        loopsCompleted = 0
        updateNowPlaying()
        saveState()
    }

    func jumpToQueueIndex(_ index: Int) {
        guard index >= 0, index < queue.count else { return }
        queueIndex = index
        loadAndPlay(queue[index])
    }

    func removeFromQueue(at index: Int) {
        guard index >= 0, index < queue.count else { return }
        let wasCurrent = index == queueIndex
        queue.remove(at: index)
        if index < queueIndex { queueIndex -= 1 }
        if wasCurrent {
            if queue.isEmpty {
                engine.stop()
                currentTrack = nil
                isPlaying = false
            } else {
                queueIndex = min(queueIndex, queue.count - 1)
                loadAndPlay(queue[queueIndex])
            }
        }
    }

    func updateQueueTracks(_ tracks: [Track]) {
        guard let current = currentTrack else { return }
        let updatedQueue = queue.map { item in tracks.first(where: { $0.id == item.id }) ?? item }
        queue = updatedQueue
        if let idx = queue.firstIndex(where: { $0.id == current.id }) {
            queueIndex = idx
            currentTrack = queue[idx]
        } else if let fresh = tracks.first(where: { $0.id == current.id }) {
            currentTrack = fresh
        }
        updateNowPlaying()
    }

    @discardableResult
    func tapLoopButton() -> LoopTapResult {
        let result = engine.tapLoopButton()
        switch result {
        case .setA:
            WBHaptics.light()
        case .setB:
            WBHaptics.loopLock()
            loopsCompleted = 0
            lastTickPosition = engine.position
            updateLiveActivity()
        case .invalidB:
            WBHaptics.warning()
        case .cleared:
            WBHaptics.soft()
            liveActivity.end()
        }
        saveState()
        return result
    }

    func clearLoop() {
        engine.clearLoop()
        loopsCompleted = 0
        lastTickPosition = engine.position
        liveActivity.end()
        saveState()
    }

    @discardableResult
    func updateLoop(a: Double, b: Double) -> Bool {
        let ok = engine.updateLoop(a: a, b: b)
        if ok {
            loopsCompleted = 0
            lastTickPosition = a
            updateLiveActivity()
            saveState()
        }
        return ok
    }

    func setLoopSettings(count: Int, gap: Double) {
        loopCountSetting = max(0, count)
        gapSetting = max(0, gap)
        engine.loopCountLimit = loopCountSetting
        engine.gapSeconds = gapSetting
        loopsCompleted = 0
        saveState()
    }

    func loopSettings() -> (count: Int, gap: Double) {
        (loopCountSetting, gapSetting)
    }

    func setRateFromStudio(_ newRate: Float) {
        rate = min(max(newRate, 0.5), 2.0)
    }

    func applyEQPreset(_ name: String) {
        guard let preset = Self.eqPresets.first(where: { $0.name == name }) else { return }
        eqPresetName = name
        eqGains = preset.gains
    }

    func setSleepTimer(minutes: Int?) {
        if let minutes {
            sleepTimerEnd = Date().addingTimeInterval(TimeInterval(minutes * 60))
            sleepTimerRemaining = TimeInterval(minutes * 60)
        } else {
            sleepTimerEnd = nil
            sleepTimerRemaining = 0
        }
    }

    func setTrainer(enabled: Bool, target: Float, every: Int) {
        trainerEnabled = enabled
        trainerTargetRate = min(max(target, 0.5), 2.0)
        trainerEveryLoops = max(1, every)
    }

    func cycleRepeatMode() {
        switch repeatMode {
        case .off: repeatMode = .all
        case .all: repeatMode = .one
        case .one: repeatMode = .off
        }
    }

    private func tick() {
        let pos = engine.position
        if engine.isLooping, let region = engine.loopRegion, engine.state == .playing {
            let length = max(0.2, region.b - region.a)
            if lastTickPosition - pos > length * 0.5 {
                handleLoopWrap(region: region)
            }
        }
        lastTickPosition = pos
        position = pos
        if engine.duration > 0 { duration = engine.duration }
        let playingNow = engine.state == .playing
        if playingNow != isPlaying { isPlaying = playingNow }
        if let end = sleepTimerEnd {
            let remaining = end.timeIntervalSinceNow
            sleepTimerRemaining = max(0, remaining)
            if remaining <= 0 {
                sleepTimerEnd = nil
                pause()
            }
        }
        tickCount += 1
        if tickCount % 50 == 0 { saveState() }
        if tickCount % 10 == 0 { updateNowPlaying() }
    }

    private func handleLoopWrap(region: LoopRegionValue) {
        loopsCompleted += 1
        if loopCountSetting > 0 && loopsCompleted >= loopCountSetting {
            engine.finishLoopAtB()
            loopsCompleted = 0
            isPlaying = engine.isPlaying
            lastTickPosition = engine.position
            WBHaptics.success()
            liveActivity.end()
            updateNowPlaying()
            saveState()
            return
        }
        if trainerEnabled, trainerEveryLoops > 0, loopsCompleted % trainerEveryLoops == 0 {
            let target = min(max(trainerTargetRate, 0.5), 2.0)
            let updated = min(target, rate + 0.05)
            if abs(updated - rate) > 0.001 {
                rate = updated
                WBHaptics.light()
            }
        }
        if gapSetting > 0 {
            engine.pause()
            isPlaying = false
            let expectedA = region.a
            let expectedB = region.b
            Task { [weak self] in
                let ns = UInt64(max(0.05, gapSetting) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: ns)
                guard let self, self.engine.isLooping, let current = self.engine.loopRegion else { return }
                if abs(current.a - expectedA) < 0.02, abs(current.b - expectedB) < 0.02 {
                    self.engine.restartLoopFromA()
                    self.isPlaying = true
                    self.lastTickPosition = self.engine.position
                    self.updateNowPlaying()
                }
            }
        }
        updateLiveActivity()
    }

    private func updateNowPlaying() {
        let artwork = currentTrack.flatMap { ArtworkCache.shared.image(for: $0, fileStore: fileStore) }
        nowPlaying.update(track: currentTrack, position: position, duration: duration, isPlaying: isPlaying, artwork: artwork)
        if let current = currentTrack {
            let defaults = UserDefaults(suiteName: "group.com.zzoutuo.WheelBeat")
            defaults?.set(current.title, forKey: "widget.currentTitle")
            defaults?.set(current.artistDisplay, forKey: "widget.currentArtist")
            defaults?.set(engine.isLooping, forKey: "widget.isLooping")
        }
    }

    private func updateLiveActivity() {
        guard let track = currentTrack, let region = engine.loopRegion else { return }
        liveActivity.startOrUpdate(track: track, region: region, isPlaying: isPlaying)
    }

    func saveState() {
        let record = PlaybackStateRecord(trackID: currentTrack?.id, position: position, queueIDs: queue.map { $0.id }, loop: engine.loopRegion)
        db.savePlaybackState(record)
        UserDefaults.standard.set(volume, forKey: "wb.volume")
    }

    func restoreLastSession(tracks: [Track]) {
        guard let record = db.loadPlaybackState(), let trackID = record.trackID else { return }
        let map = Dictionary(uniqueKeysWithValues: tracks.map { ($0.id, $0) })
        guard let track = map[trackID] else { return }
        let restoredQueue = record.queueIDs.compactMap { map[$0] }
        queue = restoredQueue.isEmpty ? [track] : restoredQueue
        queueIndex = queue.firstIndex(where: { $0.id == trackID }) ?? 0
        currentTrack = track
        duration = max(track.duration, 0.01)
        position = record.position
        lastTickPosition = record.position
        let savedLoop = record.loop
        let url = fileStore.mediaURL(for: track)
        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                try await self.engine.load(url: url, trackID: track.id)
                if record.position > 0 { self.engine.seek(to: min(record.position, max(0, track.duration - 0.2))) }
                self.applySettingsToEngine()
                if let savedLoop { await self.engine.restoreLoop(savedLoop) }
                self.isPlaying = false
                self.updateNowPlaying()
            } catch {
                self.currentTrack = nil
            }
        }
    }
}
