import Foundation
import UIKit

final class FileStore: @unchecked Sendable {
    let baseDir: URL
    let mediaDir: URL
    let artworkDir: URL
    let waveformDir: URL
    let recentlyDeletedDir: URL
    let tempDir: URL

    init() throws {
        let fm = FileManager.default
        let support = try fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        baseDir = support.appendingPathComponent("WheelBeat", isDirectory: true)
        mediaDir = baseDir.appendingPathComponent("Media", isDirectory: true)
        artworkDir = baseDir.appendingPathComponent("Artwork", isDirectory: true)
        waveformDir = baseDir.appendingPathComponent("Waveforms", isDirectory: true)
        recentlyDeletedDir = baseDir.appendingPathComponent("RecentlyDeleted", isDirectory: true)
        tempDir = fm.temporaryDirectory.appendingPathComponent("WheelBeatImport", isDirectory: true)
        for dir in [baseDir, mediaDir, artworkDir, waveformDir, recentlyDeletedDir, tempDir] {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        cleanOrphanTempFiles()
        cleanRecentlyDeleted()
    }

    var databaseURL: URL {
        baseDir.appendingPathComponent("Library.sqlite")
    }

    func mediaURL(relativePath: String) -> URL {
        mediaDir.appendingPathComponent(relativePath)
    }

    func mediaURL(for track: Track) -> URL {
        mediaURL(relativePath: track.relativePath)
    }

    func artworkURL(fileName: String?) -> URL? {
        guard let fileName, !fileName.isEmpty else { return nil }
        let url = artworkDir.appendingPathComponent(fileName)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    func saveArtwork(data: Data, hash: String) -> String? {
        guard let image = UIImage(data: data) else { return nil }
        let maxSide: CGFloat = 768
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let target = CGSize(width: max(1, image.size.width * scale), height: max(1, image.size.height * scale))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let rendered = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        guard let jpeg = rendered.jpegData(compressionQuality: 0.82) else { return nil }
        let name = "\(hash).jpg"
        let url = artworkDir.appendingPathComponent(name)
        do {
            try jpeg.write(to: url, options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    func saveWaveform(peaks: [Float], hash: String) -> String? {
        let name = "\(hash).f32"
        let url = waveformDir.appendingPathComponent(name)
        let data = peaks.withUnsafeBufferPointer { Data(buffer: $0) }
        do {
            try data.write(to: url, options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    func loadWaveform(hash: String) -> [Float]? {
        let url = waveformDir.appendingPathComponent("\(hash).f32")
        guard let data = try? Data(contentsOf: url), !data.isEmpty else { return nil }
        let count = data.count / MemoryLayout<Float>.size
        return data.withUnsafeBytes { raw in
            let buffer = raw.bindMemory(to: Float.self)
            return Array(buffer.prefix(count))
        }
    }

    func moveToRecentlyDeleted(relativePath: String) -> String? {
        let source = mediaURL(relativePath: relativePath)
        guard FileManager.default.fileExists(atPath: source.path) else { return nil }
        let token = "\(Int(Date().timeIntervalSince1970))-\(UUID().uuidString.prefix(8))-\(source.lastPathComponent)"
        let dest = recentlyDeletedDir.appendingPathComponent(token)
        do {
            try FileManager.default.moveItem(at: source, to: dest)
            return token
        } catch {
            return nil
        }
    }

    func restoreFromRecentlyDeleted(token: String, relativePath: String) -> Bool {
        let source = recentlyDeletedDir.appendingPathComponent(token)
        let dest = mediaURL(relativePath: relativePath)
        guard FileManager.default.fileExists(atPath: source.path) else { return false }
        do {
            try FileManager.default.moveItem(at: source, to: dest)
            return true
        } catch {
            return false
        }
    }

    private func cleanOrphanTempFiles() {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(at: tempDir, includingPropertiesForKeys: [.contentModificationDateKey]) else { return }
        let cutoff = Date().addingTimeInterval(-86400)
        for url in items {
            let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date.distantPast
            if date < cutoff {
                try? fm.removeItem(at: url)
            }
        }
    }

    private func cleanRecentlyDeleted() {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(at: recentlyDeletedDir, includingPropertiesForKeys: [.contentModificationDateKey]) else { return }
        let cutoff = Date().addingTimeInterval(-30 * 86400)
        for url in items {
            let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date.distantPast
            if date < cutoff {
                try? fm.removeItem(at: url)
            }
        }
    }

    func storageUsageBytes() -> Int64 {
        let fm = FileManager.default
        var total: Int64 = 0
        for dir in [mediaDir, artworkDir, waveformDir] {
            if let enumerator = fm.enumerator(at: dir, includingPropertiesForKeys: [.fileSizeKey]) {
                for case let url as URL in enumerator {
                    total += Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
                }
            }
        }
        return total
    }
}

final class ArtworkCache {
    static let shared = ArtworkCache()
    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.countLimit = 200
    }

    func image(for track: Track, fileStore: FileStore) -> UIImage? {
        guard let name = track.artworkFileName else { return nil }
        if let cached = cache.object(forKey: name as NSString) { return cached }
        guard let url = fileStore.artworkURL(fileName: name), let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache.setObject(image, forKey: name as NSString)
        return image
    }
}
