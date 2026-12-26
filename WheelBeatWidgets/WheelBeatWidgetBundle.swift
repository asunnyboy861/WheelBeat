import WidgetKit
import SwiftUI

@main
struct WheelBeatWidgetBundle: WidgetBundle {
    var body: some Widget {
        WheelBeatWidget()
        WheelBeatLiveActivityWidget()
    }
}

struct WheelBeatWidgetEntry: TimelineEntry {
    let date: Date
    let title: String
    let artist: String
    let isLooping: Bool
}

struct WheelBeatProvider: TimelineProvider {
    func placeholder(in context: Context) -> WheelBeatWidgetEntry {
        WheelBeatWidgetEntry(date: Date(), title: "WheelBeat", artist: "Your music, your wheel", isLooping: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (WheelBeatWidgetEntry) -> Void) {
        completion(currentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WheelBeatWidgetEntry>) -> Void) {
        let entry = currentEntry()
        let next = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date()
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func currentEntry() -> WheelBeatWidgetEntry {
        let defaults = UserDefaults(suiteName: "group.com.zzoutuo.WheelBeat")
        let title = defaults?.string(forKey: "widget.currentTitle") ?? "WheelBeat"
        let artist = defaults?.string(forKey: "widget.currentArtist") ?? "Your music, your wheel"
        let looping = defaults?.bool(forKey: "widget.isLooping") ?? false
        return WheelBeatWidgetEntry(date: Date(), title: title, artist: artist, isLooping: looping)
    }
}

struct WheelBeatWidgetEntryView: View {
    var entry: WheelBeatWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: entry.isLooping ? "repeat" : "opticaldisc")
                    .foregroundStyle(Color(red: 1.0, green: 0.416, blue: 0.102))
                Text("WheelBeat")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Text(entry.title)
                .font(family == .systemSmall ? .headline : .title3.weight(.semibold))
                .lineLimit(2)
            Text(entry.artist)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            if entry.isLooping {
                Label("A-B Loop", systemImage: "waveform.path")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color(red: 1.0, green: 0.416, blue: 0.102))
            }
        }
        .containerBackground(for: .widget) {
            Color(red: 0.063, green: 0.067, blue: 0.075)
        }
        .foregroundStyle(Color(red: 0.965, green: 0.945, blue: 0.906))
    }
}

struct WheelBeatWidget: Widget {
    let kind = "WheelBeatWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: WheelBeatProvider()) { entry in
            WheelBeatWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("WheelBeat")
        .description("See what's playing and whether A-B Loop is on.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
