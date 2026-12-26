import Foundation
import ActivityKit

struct LoopActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var title: String
        var artist: String
        var loopStart: Double
        var loopEnd: Double
        var isPlaying: Bool
    }

    var trackID: String
}
