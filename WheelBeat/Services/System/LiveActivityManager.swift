import Foundation
import ActivityKit

@MainActor
final class LiveActivityManager {
    private var activity: Activity<LoopActivityAttributes>?

    private func state(for track: Track, region: LoopRegionValue, isPlaying: Bool) -> LoopActivityAttributes.ContentState {
        LoopActivityAttributes.ContentState(title: track.title, artist: track.artistDisplay, loopStart: region.a, loopEnd: region.b, isPlaying: isPlaying)
    }

    func startOrUpdate(track: Track, region: LoopRegionValue, isPlaying: Bool) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let contentState = state(for: track, region: region, isPlaying: isPlaying)
        if let activity {
            Task { await activity.update(ActivityContent(state: contentState, staleDate: nil)) }
            return
        }
        let attributes = LoopActivityAttributes(trackID: track.id)
        do {
            activity = try Activity<LoopActivityAttributes>.request(attributes: attributes, content: ActivityContent(state: contentState, staleDate: nil), pushType: nil)
        } catch {
            activity = nil
        }
    }

    func updatePlaying(_ isPlaying: Bool) {
        guard let activity else { return }
        var current = activity.content.state
        current.isPlaying = isPlaying
        Task { await activity.update(ActivityContent(state: current, staleDate: nil)) }
    }

    func end() {
        guard let activity else { return }
        self.activity = nil
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }
}
