import Foundation
import AVFoundation
import Combine

@MainActor
final class PlaybackEngine: NSObject, ObservableObject {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let timePitch = AVAudioUnitTimePitch()
    private let eq = AVAudioUnitEQ(numberOfBands: 6)

    private var file: AVAudioFile?
    private var sampleRate: Double = 44_100
    private var totalFrames: AVAudioFramePosition = 0
    private var anchorFrame: AVAudioFramePosition = 0
    private var pausedFrame: AVAudioFramePosition = 0
    private var loopFrames: AVAudioFrameCount = 0
    private var generation: UInt64 = 0
    private var queuedLoopSegments = 0
    private var configuredSampleRate: Double = 0
    private var configuredChannels: AVAudioChannelCount = 0
    private var isGraphConfigured = false
    private var wasPlayingBeforeInterruption = false
    private var hasScheduledNormalPlayback = false
    private var interruptionObserver: NSObjectProtocol?
    private var routeChangeObserver: NSObjectProtocol?

    @Published private(set) var state: PlaybackState = .empty
    @Published private(set) var currentTrackID: String?
    @Published private(set) var duration: TimeInterval = 0
    @Published private(set) var loopRegion: LoopRegionValue?
    @Published private(set) var pendingATime: TimeInterval?
    @Published private(set) var isLooping = false
    @Published var rate: Float = 1.0 {
        didSet {
            let clamped = min(max(rate, 0.5), 2.0)
            if timePitch.rate != clamped { timePitch.rate = clamped }
        }
    }
    @Published var pitch: Float = 0 {
        didSet {
            let clamped = min(max(pitch, -1200), 1200)
            if timePitch.pitch != clamped { timePitch.pitch = clamped }
        }
    }
    @Published var volume: Float = 0.9 {
        didSet {
            player.volume = min(max(volume, 0), 1)
        }
    }
    var loopCountLimit: Int = 0
    var gapSeconds: TimeInterval = 0
    var onTrackEnded: (@MainActor (String?) -> Void)?

    override init() {
        super.init()
        engine.attach(player)
        engine.attach(timePitch)
        engine.attach(eq)
        timePitch.overlap = 8.0
        configureEQ()
        configureAudioSession()
        player.volume = volume
    }

    var isPlaying: Bool { state == .playing }

    var position: TimeInterval {
        let frame: AVAudioFramePosition
        switch state {
        case .playing:
            frame = currentPlayingFrame()
        case .paused:
            frame = pausedFrame
        case .stopped, .empty:
            frame = anchorFrame
        }
        return min(duration, max(0, Double(frame) / sampleRate))
    }

    var positionFrame: AVAudioFramePosition {
        switch state {
        case .playing: return currentPlayingFrame()
        case .paused: return pausedFrame
        case .stopped, .empty: return anchorFrame
        }
    }

    private func currentPlayingFrame() -> AVAudioFramePosition {
        guard let nodeTime = player.lastRenderTime,
              let playerTime = player.playerTime(forNodeTime: nodeTime) else {
            return pausedFrame
        }
        let elapsed = max(0, playerTime.sampleTime)
        if isLooping, loopFrames > 0 {
            let offset = elapsed % AVAudioFramePosition(loopFrames)
            return min(totalFrames, anchorFrame + offset)
        }
        return min(totalFrames, anchorFrame + elapsed)
    }

    func load(url: URL, trackID: String) async throws {
        stopInternal()
        let audioFile = try AVAudioFile(forReading: url)
        file = audioFile
        currentTrackID = trackID
        sampleRate = audioFile.processingFormat.sampleRate
        totalFrames = audioFile.length
        duration = Double(totalFrames) / sampleRate
        anchorFrame = 0
        pausedFrame = 0
        loopRegion = nil
        pendingATime = nil
        isLooping = false
        loopFrames = 0
        try configureGraphIfNeeded(format: audioFile.processingFormat)
        state = .paused
    }

    private func configureGraphIfNeeded(format: AVAudioFormat) throws {
        if isGraphConfigured,
           abs(configuredSampleRate - format.sampleRate) < 0.01,
           configuredChannels == format.channelCount {
            return
        }
        engine.stop()
        player.stop()
        if isGraphConfigured {
            engine.disconnectNodeOutput(player)
            engine.disconnectNodeOutput(timePitch)
            engine.disconnectNodeOutput(eq)
        }
        engine.connect(player, to: timePitch, format: format)
        engine.connect(timePitch, to: eq, format: format)
        engine.connect(eq, to: engine.mainMixerNode, format: format)
        engine.prepare()
        isGraphConfigured = true
        configuredSampleRate = format.sampleRate
        configuredChannels = format.channelCount
    }

    func play() {
        guard file != nil else { return }
        if state == .playing { return }
        if state == .paused, !isLooping, hasScheduledNormalPlayback {
            startEngineIfNeeded()
            player.play()
            state = .playing
            return
        }
        if state == .paused, isLooping {
            startEngineIfNeeded()
            player.play()
            state = .playing
            return
        }
        if isLooping, let region = loopRegion, let file {
            activateLoop(file: file, region: region, autoPlay: true)
        } else if let file {
            let start = pausedFrame >= totalFrames ? 0 : min(max(0, pausedFrame), max(0, totalFrames - 1))
            scheduleNormal(file: file, from: start)
        }
    }

    func pause() {
        guard state == .playing else { return }
        pausedFrame = currentPlayingFrame()
        player.pause()
        state = .paused
    }

    func togglePlayPause() {
        if state == .playing { pause() } else { play() }
    }

    func stop() {
        stopInternal()
        state = file == nil ? .empty : .stopped
    }

    private func stopInternal() {
        generation &+= 1
        isLooping = false
        queuedLoopSegments = 0
        hasScheduledNormalPlayback = false
        player.stop()
        loopFrames = 0
    }

    func seek(to time: TimeInterval) {
        guard let file else { return }
        let wasPlaying = (state == .playing)
        let clamped = min(max(0, time), duration)
        let frame = AVAudioFramePosition((clamped * sampleRate).rounded())
        generation &+= 1
        isLooping = false
        loopRegion = nil
        pendingATime = nil
        queuedLoopSegments = 0
        hasScheduledNormalPlayback = false
        player.stop()
        anchorFrame = frame
        pausedFrame = frame
        if wasPlaying {
            scheduleNormal(file: file, from: frame)
        } else {
            state = .paused
        }
    }

    private func scheduleNormal(file: AVAudioFile, from frame: AVAudioFramePosition) {
        generation &+= 1
        let gen = generation
        player.stop()
        isLooping = false
        queuedLoopSegments = 0
        anchorFrame = frame
        pausedFrame = frame
        hasScheduledNormalPlayback = false
        let remaining = totalFrames - frame
        guard remaining > 0 else {
            state = .paused
            return
        }
        let count = AVAudioFrameCount(min(remaining, AVAudioFramePosition(UInt32.max)))
        player.scheduleSegment(file, startingFrame: frame, frameCount: count, at: nil, completionCallbackType: .dataPlayedBack) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.generation == gen, !self.isLooping else { return }
                self.hasScheduledNormalPlayback = false
                self.pausedFrame = self.totalFrames
                self.anchorFrame = self.totalFrames
                self.state = .paused
                self.onTrackEnded?(self.currentTrackID)
            }
        }
        hasScheduledNormalPlayback = true
        startEngineIfNeeded()
        player.play()
        state = .playing
    }

    @discardableResult
    func tapLoopButton() -> LoopTapResult {
        if isLooping {
            clearLoop()
            return .cleared
        }
        if pendingATime != nil {
            let b = position
            if setLoopB(at: b) { return .setB(b) }
            return .invalidB
        }
        let a = position
        setLoopA(at: a)
        return .setA(a)
    }

    func setLoopA(at time: TimeInterval? = nil) {
        guard file != nil else { return }
        let t = min(max(0, time ?? position), duration)
        let maxA = max(0, totalFrames - AVAudioFramePosition(0.2 * sampleRate))
        let aFrame = min(AVAudioFramePosition((t * sampleRate).rounded()), maxA)
        pendingATime = Double(aFrame) / sampleRate
        loopRegion = nil
    }

    @discardableResult
    func setLoopB(at time: TimeInterval? = nil) -> Bool {
        guard let file, let aTime = pendingATime else { return false }
        let aFrame = AVAudioFramePosition((aTime * sampleRate).rounded())
        let t = min(max(0, time ?? position), duration)
        let bFrame = AVAudioFramePosition((t * sampleRate).rounded())
        let minFrames = AVAudioFramePosition((0.2 * sampleRate).rounded(.up))
        guard bFrame >= aFrame + minFrames, bFrame <= totalFrames else { return false }
        let region = LoopRegionValue(a: Double(aFrame) / sampleRate, b: Double(bFrame) / sampleRate)
        pendingATime = nil
        loopRegion = region
        activateLoop(file: file, region: region, autoPlay: true)
        return true
    }

    @discardableResult
    func updateLoop(a: TimeInterval, b: TimeInterval) -> Bool {
        guard let file else { return false }
        let aFrame = max(0, min(totalFrames - 1, AVAudioFramePosition((max(0, a) * sampleRate).rounded())))
        let bFrame = max(0, min(totalFrames, AVAudioFramePosition((max(0, b) * sampleRate).rounded())))
        let minFrames = AVAudioFramePosition((0.2 * sampleRate).rounded(.up))
        guard bFrame >= aFrame + minFrames else { return false }
        let region = LoopRegionValue(a: Double(aFrame) / sampleRate, b: Double(bFrame) / sampleRate)
        pendingATime = nil
        loopRegion = region
        activateLoop(file: file, region: region, autoPlay: true)
        return true
    }

    func restoreLoop(_ region: LoopRegionValue) async {
        guard let file else { return }
        let aFrame = max(0, min(totalFrames - 1, AVAudioFramePosition((max(0, region.a) * sampleRate).rounded())))
        let bFrame = max(0, min(totalFrames, AVAudioFramePosition((max(0, region.b) * sampleRate).rounded())))
        let minFrames = AVAudioFramePosition((0.2 * sampleRate).rounded(.up))
        guard bFrame >= aFrame + minFrames else { return }
        loopRegion = LoopRegionValue(a: Double(aFrame) / sampleRate, b: Double(bFrame) / sampleRate)
        activateLoop(file: file, region: loopRegion!, autoPlay: false)
    }

    func restartLoopFromA() {
        guard let file, let region = loopRegion else { return }
        activateLoop(file: file, region: region, autoPlay: true)
    }

    func finishLoopAtB() {
        guard let file, let region = loopRegion else {
            clearLoop()
            return
        }
        let bFrame = max(0, min(totalFrames - 1, AVAudioFramePosition((region.b * sampleRate).rounded())))
        generation &+= 1
        isLooping = false
        loopRegion = nil
        pendingATime = nil
        queuedLoopSegments = 0
        hasScheduledNormalPlayback = false
        player.stop()
        anchorFrame = bFrame
        pausedFrame = bFrame
        if state == .playing {
            scheduleNormal(file: file, from: bFrame)
        } else {
            state = .paused
        }
    }

    private func activateLoop(file: AVAudioFile, region: LoopRegionValue, autoPlay: Bool) {
        let aFrame = AVAudioFramePosition((region.a * sampleRate).rounded())
        let bFrame = AVAudioFramePosition((region.b * sampleRate).rounded())
        let count = AVAudioFrameCount(max(1, bFrame - aFrame))
        generation &+= 1
        let gen = generation
        player.stop()
        isLooping = true
        hasScheduledNormalPlayback = false
        anchorFrame = aFrame
        pausedFrame = aFrame
        loopFrames = count
        queuedLoopSegments = 0
        enqueueLoopSegment(file: file, aFrame: aFrame, count: count, gen: gen)
        enqueueLoopSegment(file: file, aFrame: aFrame, count: count, gen: gen)
        if autoPlay {
            startEngineIfNeeded()
            player.play()
            state = .playing
        } else {
            state = .paused
        }
    }

    private func enqueueLoopSegment(file: AVAudioFile, aFrame: AVAudioFramePosition, count: AVAudioFrameCount, gen: UInt64) {
        queuedLoopSegments += 1
        player.scheduleSegment(file, startingFrame: aFrame, frameCount: count, at: nil, completionCallbackType: .dataConsumed) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.generation == gen, self.isLooping else { return }
                self.queuedLoopSegments = max(0, self.queuedLoopSegments - 1)
                if self.queuedLoopSegments < 2 {
                    self.enqueueLoopSegment(file: file, aFrame: aFrame, count: count, gen: gen)
                }
            }
        }
    }

    func clearLoop() {
        guard let file else {
            pendingATime = nil
            loopRegion = nil
            isLooping = false
            return
        }
        guard isLooping else {
            pendingATime = nil
            loopRegion = nil
            return
        }
        let wasPlaying = (state == .playing)
        let resumeFrame = wasPlaying ? currentPlayingFrame() : pausedFrame
        generation &+= 1
        isLooping = false
        loopRegion = nil
        pendingATime = nil
        queuedLoopSegments = 0
        hasScheduledNormalPlayback = false
        player.stop()
        let clamped = min(max(0, resumeFrame), max(0, totalFrames - 1))
        anchorFrame = clamped
        pausedFrame = clamped
        if wasPlaying {
            scheduleNormal(file: file, from: clamped)
        } else {
            state = .paused
        }
    }

    func setRate(_ newRate: Float) {
        rate = min(max(newRate, 0.5), 2.0)
    }

    func setPitch(semitones: Double) {
        pitch = Float(min(max(semitones, -12), 12) * 100)
    }

    private func configureEQ() {
        let freqs: [Float] = [60, 150, 400, 1000, 2400, 6000]
        for (i, band) in eq.bands.enumerated() {
            band.filterType = .parametric
            band.frequency = freqs[i]
            band.bandwidth = 1.0
            band.gain = 0
            band.bypass = false
        }
        eq.bypass = true
    }

    func applyEQ(_ gains: [Float]) {
        for (i, band) in eq.bands.enumerated() where i < gains.count {
            band.gain = min(max(gains[i], -12), 12)
        }
        eq.bypass = gains.allSatisfy { abs($0) < 0.01 }
    }

    private func startEngineIfNeeded() {
        do {
            if !engine.isRunning { try engine.start() }
        } catch {
            state = .paused
        }
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.allowAirPlay, .allowBluetoothA2DP])
        try? session.setActive(true)
        interruptionObserver = NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            MainActor.assumeIsolated { self?.handleInterruption(note) }
        }
        routeChangeObserver = NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
            MainActor.assumeIsolated { self?.handleRouteChange(note) }
        }
    }

    private func handleInterruption(_ note: Notification) {
        guard let info = note.userInfo,
              let raw = info[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        if type == .began {
            wasPlayingBeforeInterruption = (state == .playing)
            pause()
        } else if type == .ended, let optRaw = info[AVAudioSessionInterruptionOptionKey] as? UInt {
            let opts = AVAudioSession.InterruptionOptions(rawValue: optRaw)
            if opts.contains(.shouldResume), wasPlayingBeforeInterruption {
                try? AVAudioSession.sharedInstance().setActive(true)
                play()
            }
        }
    }

    private func handleRouteChange(_ note: Notification) {
        guard let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason = AVAudioSession.RouteChangeReason(rawValue: raw) else { return }
        if reason == .oldDeviceUnavailable { pause() }
    }
}
