import Foundation
import AVFoundation
import CryptoKit
import UIKit

struct CleanedMetadata: Sendable, Equatable {
    var title: String
    var artist: String?
    var album: String?
    var trackNo: Int?
    var needsReview: Bool
}

enum DeterministicCleaner {
    private static let trackPrefix = try! NSRegularExpression(pattern: #"^\s*(\d{1,3})(?:[\s._\-–—]+)(.+)$"#)
    private static let artistTitle = try! NSRegularExpression(pattern: #"^\s*(.+?)\s+[-–—]\s+(.+?)\s*$"#)

    static func clean(fileName: String, rawTitle: String?, rawArtist: String?, rawAlbum: String?, rawTrackNo: Int?) -> CleanedMetadata {
        var stem = (fileName as NSString).deletingPathExtension.trimmingCharacters(in: .whitespacesAndNewlines)
        var title = rawTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        title = title.replacingOccurrences(of: #"\.(mp3|m4a|flac|wav|aiff|aac|caf)$"#, with: "", options: [.regularExpression, .caseInsensitive])
        var artist = rawArtist?.trimmingCharacters(in: .whitespacesAndNewlines)
        if artist?.isEmpty == true { artist = nil }
        var album = rawAlbum?.trimmingCharacters(in: .whitespacesAndNewlines)
        if album?.isEmpty == true { album = nil }
        var trackNo = rawTrackNo

        func match(_ regex: NSRegularExpression, _ text: String) -> [String]? {
            guard let m = regex.firstMatch(in: text, range: NSRange(location: 0, length: (text as NSString).length)),
                  m.numberOfRanges >= 3 else { return nil }
            return (1..<m.numberOfRanges).map { (text as NSString).substring(with: m.range(at: $0)) }
        }

        if let g = match(trackPrefix, stem) {
            if trackNo == nil, let n = Int(g[0]) { trackNo = n }
            stem = g[1].trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if artist == nil, let g = match(artistTitle, stem) {
            let candidateArtist = g[0].trimmingCharacters(in: .whitespacesAndNewlines)
            let candidateTitle = g[1].trimmingCharacters(in: .whitespacesAndNewlines)
            if !candidateArtist.isEmpty && !candidateTitle.isEmpty {
                artist = candidateArtist
                stem = candidateTitle
            }
        }
        if title.isEmpty { title = stem }
        if title.isEmpty { title = "Untitled" }
        if let range = title.range(of: #"\.(mp3|m4a|flac|wav|aiff|aac|caf)$"#, options: [.regularExpression, .caseInsensitive]) {
            title.removeSubrange(range)
        }

        var needsReview = false
        if artist == nil { needsReview = true }
        if album == nil { needsReview = true }
        if title == "Untitled" { needsReview = true }
        return CleanedMetadata(title: title, artist: artist, album: album, trackNo: trackNo, needsReview: needsReview)
    }
}

struct ExtractedMetadata: Sendable {
    var title: String?
    var artist: String?
    var album: String?
    var artworkData: Data?
    var duration: Double
    var sampleRate: Double?
}

enum ImportError: Error {
    case notPlayable
    case drmProtected
    case corrupt
    case noSpace
    case copyFailed
}

struct MetadataExtractor: Sendable {
    func extract(url: URL) async throws -> ExtractedMetadata {
        let asset = AVURLAsset(url: url)
        let playable = try await asset.load(.isPlayable)
        guard playable else { throw ImportError.notPlayable }
        if asset.hasProtectedContent { throw ImportError.drmProtected }
        let duration = try await asset.load(.duration).seconds
        guard duration.isFinite, duration > 0 else { throw ImportError.corrupt }
        var meta = ExtractedMetadata(duration: duration)
        let common = try await asset.load(.commonMetadata)
        for item in common {
            switch item.commonKey {
            case .commonKeyTitle:
                if meta.title == nil { meta.title = try? await item.load(.stringValue) }
            case .commonKeyArtist:
                if meta.artist == nil { meta.artist = try? await item.load(.stringValue) }
            case .commonKeyAlbumName:
                if meta.album == nil { meta.album = try? await item.load(.stringValue) }
            case .commonKeyArtwork:
                if meta.artworkData == nil { meta.artworkData = try? await item.load(.dataValue) }
            default:
                break
            }
        }
        if let audioFile = try? AVAudioFile(forReading: url) {
            meta.sampleRate = audioFile.processingFormat.sampleRate
        }
        return meta
    }
}

enum WaveformAnalyzer {
    static func computePeaks(url: URL, bucketCount: Int = 512) -> [Float] {
        guard let file = try? AVAudioFile(forReading: url) else { return [] }
        let format = file.processingFormat
        let total = file.length
        guard total > 0 else { return [] }
        let chunkFrames: AVAudioFrameCount = 16384
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: chunkFrames) else { return [] }
        var peaks = [Float](repeating: 0, count: bucketCount)
        var frameIndex: AVAudioFramePosition = 0
        let framesPerBucket = max(1.0, Double(total) / Double(bucketCount))
        while frameIndex < total {
            do {
                try file.read(into: buffer)
            } catch {
                break
            }
            let n = Int(buffer.frameLength)
            if n == 0 { break }
            if let channels = buffer.floatChannelData {
                let channelCount = Int(format.channelCount)
                for i in 0..<n {
                    var peak: Float = 0
                    for c in 0..<channelCount {
                        peak = max(peak, abs(channels[c][i]))
                    }
                    let bucket = min(bucketCount - 1, Int(Double(frameIndex + AVAudioFramePosition(i)) / framesPerBucket))
                    if peak > peaks[bucket] { peaks[bucket] = peak }
                }
            }
            frameIndex += AVAudioFramePosition(n)
        }
        let maxVal = peaks.max() ?? 0
        if maxVal > 0 {
            peaks = peaks.map { min(1, $0 / maxVal) }
        }
        return peaks
    }

    static func snapToPause(peaks: [Float], near time: Double, duration: Double, forward: Bool) -> Double {
        guard !peaks.isEmpty, duration > 0 else { return time }
        let count = peaks.count
        let window = 1.5
        let start = max(0, time - (forward ? 0.15 : window))
        let end = min(duration, time + (forward ? window : 0.15))
        let startIdx = max(0, Int(start / duration * Double(count)))
        let endIdx = min(count - 1, Int(end / duration * Double(count)))
        guard startIdx <= endIdx else { return time }
        var bestIdx = min(count - 1, max(0, Int(time / duration * Double(count))))
        var bestValue = peaks[bestIdx]
        for i in startIdx...endIdx {
            if peaks[i] < bestValue {
                bestValue = peaks[i]
                bestIdx = i
            }
        }
        return Double(bestIdx) / Double(count) * duration
    }

    static func autoSegments(peaks: [Float], duration: Double, maxSegments: Int = 30) -> [(start: Double, end: Double)] {
        guard peaks.count > 16, duration > 1 else { return [] }
        let threshold: Float = 0.08
        let minGapPoints = max(2, Int(Double(peaks.count) * 0.25 / duration))
        var segments: [(Double, Double)] = []
        var segStart = 0
        var i = 0
        let count = peaks.count
        while i < count {
            if peaks[i] < threshold {
                let gapStart = i
                while i < count && peaks[i] < threshold { i += 1 }
                let gapLength = i - gapStart
                if gapLength >= minGapPoints {
                    if gapStart > segStart + 1 {
                        let s = Double(segStart) / Double(count) * duration
                        let e = Double(gapStart) / Double(count) * duration
                        if e - s >= 0.4 { segments.append((s, e)) }
                    }
                    segStart = i
                }
            } else {
                i += 1
            }
        }
        if segStart < count - 1 {
            let s = Double(segStart) / Double(count) * duration
            if duration - s >= 0.4 { segments.append((s, duration)) }
        }
        if segments.count > maxSegments {
            let strideValue = max(1, segments.count / maxSegments)
            return strideMap(segments, stride: strideValue)
        }
        return segments
    }

    private static func strideMap(_ segments: [(Double, Double)], stride: Int) -> [(Double, Double)] {
        var out: [(Double, Double)] = []
        var i = 0
        while i < segments.count {
            out.append(segments[i])
            i += stride
        }
        return out
    }
}

enum DemoAudioGenerator {
    struct DemoSpec {
        let filename: String
        let duration: Double
        let beat: Double
        let melody: [Int]
        let restEvery: Int
        let bassOffset: Int
    }

    static func generateDemoFiles() -> [URL] {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("WheelBeat Demo", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let specs: [DemoSpec] = [
            DemoSpec(filename: "01 - WheelBeat - First Spin.caf", duration: 18, beat: 0.25, melody: [72, 76, 79, 76, 74, 77, 81, 77, 72, 76, 79, 84], restEvery: 0, bassOffset: -24),
            DemoSpec(filename: "02 - WheelBeat - Loop Study.caf", duration: 20, beat: 0.3, melody: [67, 0, 0, 71, 0, 0, 74, 0, 0, 0, 72, 0, 0, 76, 0, 0, 79, 0, 0, 0], restEvery: 8, bassOffset: -24),
            DemoSpec(filename: "03 - WheelBeat - Night Drive.caf", duration: 18, beat: 0.22, melody: [60, 63, 67, 70, 63, 67, 70, 72, 60, 63, 67, 70, 63, 67, 70, 75], restEvery: 0, bassOffset: -12)
        ]
        var urls: [URL] = []
        for spec in specs {
            let url = dir.appendingPathComponent(spec.filename)
            if fm.fileExists(atPath: url.path) {
                urls.append(url)
                continue
            }
            if let written = writeDemo(spec: spec, to: url) {
                urls.append(written)
            }
        }
        return urls
    }

    private static func writeDemo(spec: DemoSpec, to url: URL) -> URL? {
        let sampleRate = 44100.0
        guard let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 2, interleaved: false) else { return nil }
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 2,
            AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsFloatKey: true,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: true
        ]
        guard let file = try? AVAudioFile(forWriting: url, settings: settings) else { return nil }
        let totalFrames = Int(spec.duration * sampleRate)
        let chunkSize = 4096
        var frameOffset = 0
        while frameOffset < totalFrames {
            let frames = min(chunkSize, totalFrames - frameOffset)
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)) else { break }
            buffer.frameLength = AVAudioFrameCount(frames)
            guard let left = buffer.floatChannelData?[0], let right = buffer.floatChannelData?[1] else { break }
            for i in 0..<frames {
                let t = Double(frameOffset + i) / sampleRate
                let noteIndex = Int(t / spec.beat)
                let note = spec.melody[noteIndex % spec.melody.count]
                let isRest = note == 0 || (spec.restEvery > 0 && noteIndex % spec.restEvery >= spec.restEvery - 2)
                let phase = (t.truncatingRemainder(dividingBy: spec.beat)) / spec.beat
                let env = sin(min(phase * 6, 1) * .pi / 2) * exp(-phase * 3.2)
                var sample = 0.0
                if !isRest {
                    let freq = 440.0 * pow(2.0, Double(note - 69) / 12.0)
                    sample += sin(2 * .pi * freq * t) * 0.26 * env
                    sample += sin(2 * .pi * freq * 2 * t) * 0.08 * env
                }
                let bassNote = note == 0 ? 60 : note
                let bassFreq = 440.0 * pow(2.0, Double(bassNote + spec.bassOffset - 69) / 12.0)
                let bassEnv = 0.5 + 0.5 * sin(2 * .pi * (1.0 / (spec.beat * 4)) * t)
                sample += sin(2 * .pi * bassFreq * t) * 0.14 * bassEnv
                let beatPos = t.truncatingRemainder(dividingBy: spec.beat * 2) / (spec.beat * 2)
                if beatPos < 0.14 {
                    let kickEnv = exp(-beatPos * 26)
                    sample += sin(2 * .pi * (58 + 70 * exp(-beatPos * 40)) * t) * 0.32 * kickEnv
                }
                let fade = min(1, t / 0.05) * min(1, max(0, spec.duration - t) / 0.6)
                let value = Float(max(-0.95, min(0.95, sample * fade)))
                left[i] = value
                right[i] = value * 0.94
            }
            do {
                try file.write(from: buffer)
            } catch {
                return nil
            }
            frameOffset += frames
        }
        return url
    }
}

actor ImportCoordinator {
    private let db: AppDatabase
    private let fileStore: FileStore
    private let extractor = MetadataExtractor()
    private let allowedExtensions: Set<String> = ["mp3", "m4a", "aac", "alac", "flac", "wav", "aif", "aiff", "caf", "m4b"]
    private var isCancelled = false

    init(db: AppDatabase, fileStore: FileStore) {
        self.db = db
        self.fileStore = fileStore
    }

    func cancel() {
        isCancelled = true
    }

    func resetCancel() {
        isCancelled = false
    }

    func importURLs(_ urls: [URL], source: String = "files", progress: @escaping @MainActor @Sendable (ImportProgress) -> Void) async -> ImportReport {
        isCancelled = false
        let startedAt = Date().timeIntervalSince1970
        var report = ImportReport()
        let fm = FileManager.default
        var accessed: [URL] = []
        for url in urls {
            if url.startAccessingSecurityScopedResource() { accessed.append(url) }
        }
        defer {
            for url in accessed { url.stopAccessingSecurityScopedResource() }
        }
        let (files, folderCount) = expand(urls)
        report.folderCount = folderCount
        var completed = 0
        let total = files.count
        if total == 0 {
            await progress(ImportProgress(completed: 0, total: 0, currentName: "", isRunning: false))
            return report
        }
        await progress(ImportProgress(completed: 0, total: total, currentName: files[0].lastPathComponent, isRunning: true))
        for url in files {
            if isCancelled { break }
            let name = url.lastPathComponent
            do {
                if let reason = try precheck(url) {
                    report.skipped.append(ImportSkippedItem(name: name, reason: reason))
                    completed += 1
                    await progress(ImportProgress(completed: completed, total: total, currentName: name, isRunning: true))
                    continue
                }
                let copied = try copyToTempAndHash(url)
                defer { try? fm.removeItem(at: copied.url) }
                if db.contains(hash: copied.hash) {
                    report.duplicates += 1
                    completed += 1
                    await progress(ImportProgress(completed: completed, total: total, currentName: name, isRunning: true))
                    continue
                }
                let raw = try await extractor.extract(url: copied.url)
                let cleaned = DeterministicCleaner.clean(fileName: name, rawTitle: raw.title, rawArtist: raw.artist, rawAlbum: raw.album, rawTrackNo: nil)
                let ext = url.pathExtension.lowercased()
                let destName = "\(copied.hash).\(ext)"
                let dest = fileStore.mediaDir.appendingPathComponent(destName)
                try fm.moveItem(at: copied.url, to: dest)
                var artworkName: String? = nil
                if let data = raw.artworkData {
                    artworkName = fileStore.saveArtwork(data: data, hash: copied.hash)
                }
                let folder = url.deletingLastPathComponent().lastPathComponent
                let isAudiobook = ext == "m4b"
                let now = Date().timeIntervalSince1970
                let record = Track(
                    fileName: name,
                    relativePath: destName,
                    contentHash: copied.hash,
                    format: ext,
                    duration: raw.duration,
                    sampleRate: raw.sampleRate,
                    bitrate: nil,
                    folder: folder,
                    fileTitle: raw.title,
                    fileArtist: raw.artist,
                    fileAlbum: raw.album,
                    fileTrackNo: nil,
                    fileGenre: nil,
                    fileYear: nil,
                    displayTitle: cleaned.title,
                    displayArtist: cleaned.artist,
                    displayAlbum: cleaned.album,
                    displayTrackNo: cleaned.trackNo,
                    displayGenre: nil,
                    displayYear: nil,
                    artworkFileName: artworkName,
                    hasEmbeddedArt: raw.artworkData != nil,
                    waveformFileName: nil,
                    needsReview: cleaned.needsReview,
                    aiState: "none",
                    isAudiobook: isAudiobook,
                    playCount: 0,
                    lastPlayedAt: nil,
                    createdAt: now,
                    updatedAt: now,
                    isDemo: source == "demo"
                )
                try db.insertTrack(record)
                report.added += 1
                report.addedTrackIDs.append(record.id)
                if cleaned.needsReview { report.needsAICount += 1 }
            } catch ImportError.drmProtected {
                report.skipped.append(ImportSkippedItem(name: name, reason: .drmProtected))
            } catch ImportError.notPlayable {
                report.skipped.append(ImportSkippedItem(name: name, reason: .notPlayable))
            } catch ImportError.corrupt {
                report.skipped.append(ImportSkippedItem(name: name, reason: .corrupt))
            } catch ImportError.noSpace {
                report.skipped.append(ImportSkippedItem(name: name, reason: .noSpace))
            } catch {
                report.skipped.append(ImportSkippedItem(name: name, reason: .copyFailed))
            }
            completed += 1
            await progress(ImportProgress(completed: completed, total: total, currentName: name, isRunning: true))
        }
        await progress(ImportProgress(completed: completed, total: total, currentName: "", isRunning: false))
        db.logImportJob(source: source, report: report, startedAt: startedAt)
        return report
    }

    private func expand(_ urls: [URL]) -> ([URL], Int) {
        let fm = FileManager.default
        var result: [URL] = []
        var folders = 0
        for url in urls {
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { continue }
            if isDir.boolValue {
                folders += 1
                let keys: [URLResourceKey] = [.isRegularFileKey, .isDirectoryKey, .nameKey]
                if let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]) {
                    for case let file as URL in enumerator {
                        let depth = file.pathComponents.count - url.pathComponents.count
                        if depth > 8 { enumerator.skipDescendants(); continue }
                        if allowedExtensions.contains(file.pathExtension.lowercased()) {
                            result.append(file)
                        }
                    }
                }
            } else if allowedExtensions.contains(url.pathExtension.lowercased()) {
                result.append(url)
            } else {
                result.append(url)
            }
        }
        return (result, folders)
    }

    private func precheck(_ url: URL) throws -> ImportSkipReason? {
        let ext = url.pathExtension.lowercased()
        guard allowedExtensions.contains(ext) else { return .unsupported }
        let values = try? url.resourceValues(forKeys: [.isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey, .volumeAvailableCapacityForImportantUsageKey, .fileSizeKey])
        if values?.isUbiquitousItem == true, values?.ubiquitousItemDownloadingStatus != .current {
            try? FileManager.default.startDownloadingUbiquitousItem(at: url)
            var waited = 0
            while waited < 60 {
                let status = (try? url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]))?.ubiquitousItemDownloadingStatus
                if status == .current || status == .downloaded { break }
                if status == nil { break }
                Thread.sleep(forTimeInterval: 0.5)
                waited += 1
            }
            let finalStatus = (try? url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]))?.ubiquitousItemDownloadingStatus
            if finalStatus != .current && finalStatus != .downloaded {
                return .copyFailed
            }
        }
        if let free = values?.volumeAvailableCapacityForImportantUsage, let size = values?.fileSize {
            if free > 0 && free < Int64(size) + 50_000_000 { return .noSpace }
        }
        return nil
    }

    private func copyToTempAndHash(_ source: URL) throws -> (url: URL, hash: String) {
        let fm = FileManager.default
        let ext = source.pathExtension.lowercased()
        let tmp = fileStore.tempDir.appendingPathComponent(UUID().uuidString + (ext.isEmpty ? "" : "." + ext))
        guard fm.createFile(atPath: tmp.path, contents: nil) else { throw ImportError.copyFailed }
        let input = try FileHandle(forReadingFrom: source)
        let output = try FileHandle(forWritingTo: tmp)
        defer {
            try? input.close()
            try? output.close()
        }
        var hasher = SHA256()
        while true {
            let chunk = try input.read(upToCount: 1 << 20) ?? Data()
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
            try output.write(contentsOf: chunk)
        }
        let hash = hasher.finalize().map { String(format: "%02x", $0) }.joined()
        return (tmp, hash)
    }
}
