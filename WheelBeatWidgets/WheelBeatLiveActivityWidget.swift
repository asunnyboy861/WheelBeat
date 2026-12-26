import WidgetKit
import SwiftUI
import ActivityKit

struct WheelBeatLiveActivityView: View {
    let context: ActivityViewContext<LoopActivityAttributes>

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "repeat")
                    .foregroundStyle(Color(red: 1.0, green: 0.416, blue: 0.102))
                Text("A-B Loop")
                    .font(.caption.weight(.bold))
                Spacer()
                Text("\(formatted(context.state.loopStart)) – \(formatted(context.state.loopEnd))")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(Color(red: 1.0, green: 0.416, blue: 0.102))
            }
            Text(context.state.title)
                .font(.headline)
                .lineLimit(1)
            Text(context.state.artist)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Link(destination: URL(string: "wheelbeat://loop/exit")!) {
                Label("Exit Loop", systemImage: "xmark.circle.fill")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color(red: 1.0, green: 0.416, blue: 0.102).opacity(0.18), in: Capsule())
            }
        }
        .padding(14)
        .activityBackgroundTint(Color(red: 0.063, green: 0.067, blue: 0.075))
        .activitySystemActionForegroundColor(Color(red: 0.965, green: 0.945, blue: 0.906))
    }

    private func formatted(_ value: Double) -> String {
        let total = max(0, value)
        return String(format: "%d:%04.1f", Int(total) / 60, total.truncatingRemainder(dividingBy: 60))
    }
}

struct WheelBeatLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LoopActivityAttributes.self) { context in
            WheelBeatLiveActivityView(context: context)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("A-B Loop", systemImage: "repeat")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color(red: 1.0, green: 0.416, blue: 0.102))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.state.title)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(context.state.artist)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(formatted(context.state.loopStart)) – \(formatted(context.state.loopEnd))")
                            .font(.caption2.monospacedDigit())
                    }
                }
            } compactLeading: {
                Image(systemName: "repeat")
                    .foregroundStyle(Color(red: 1.0, green: 0.416, blue: 0.102))
            } compactTrailing: {
                Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                    .foregroundStyle(Color(red: 1.0, green: 0.416, blue: 0.102))
            } minimal: {
                Image(systemName: "repeat")
                    .foregroundStyle(Color(red: 1.0, green: 0.416, blue: 0.102))
            }
        }
    }

    private func formatted(_ value: Double) -> String {
        let total = max(0, value)
        return String(format: "%d:%04.1f", Int(total) / 60, total.truncatingRemainder(dividingBy: 60))
    }
}
