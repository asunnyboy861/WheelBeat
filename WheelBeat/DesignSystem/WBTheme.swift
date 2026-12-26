import SwiftUI
import UIKit

extension Color {
    static let wbAmber = Color(red: 1.0, green: 0.416, blue: 0.102)
    static let wbCharcoal = Color(red: 0.063, green: 0.067, blue: 0.075)
    static let wbCream = Color(red: 0.965, green: 0.945, blue: 0.906)
    static let wbLCD = Color(red: 0.718, green: 0.827, blue: 0.42)
    static let wbWarning = Color(red: 1.0, green: 0.69, blue: 0.125)
    static let wbError = Color(red: 0.898, green: 0.282, blue: 0.302)
    static let wbSuccess = Color(red: 0.188, green: 0.643, blue: 0.424)
    static let wbPanel = Color(red: 0.11, green: 0.115, blue: 0.13)
}

enum WBHaptics {
    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: "wb.hapticsEnabled") as? Bool ?? true
    }

    static func selection() {
        guard isEnabled else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func light() {
        guard isEnabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func soft() {
        guard isEnabled else { return }
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }

    static func success() {
        guard isEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        guard isEnabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }

    static func loopLock() {
        guard isEnabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }
}

struct WBPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, design: .rounded, weight: .semibold))
            .foregroundStyle(Color.wbCream)
            .padding(.vertical, 14)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.wbAmber.opacity(configuration.isPressed ? 0.8 : 1))
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

struct WBSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, design: .rounded, weight: .semibold))
            .foregroundStyle(Color.primary)
            .padding(.vertical, 14)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(.secondarySystemBackground))
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

struct WBCardModifier: ViewModifier {
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color(.secondarySystemBackground))
            )
    }
}

extension View {
    func wbCard(padding: CGFloat = 16) -> some View {
        modifier(WBCardModifier(padding: padding))
    }
}

struct TrackArtworkView: View {
    let track: Track?
    let fileStore: FileStore
    var size: CGFloat = 52
    var cornerRadius: CGFloat = 10

    var body: some View {
        Group {
            if let track, let image = ArtworkCache.shared.image(for: track, fileStore: fileStore) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    LinearGradient(colors: [Color.wbAmber.opacity(0.85), Color.wbCharcoal], startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: "music.note")
                        .font(.system(size: size * 0.36, weight: .semibold))
                        .foregroundStyle(Color.wbCream.opacity(0.9))
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .accessibilityHidden(true)
    }
}

struct SectionHeaderView: View {
    let title: String
    var trailing: String? = nil
    var body: some View {
        HStack {
            Text(LocalizedStringKey(title))
                .font(.system(.title3, design: .rounded, weight: .bold))
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 20)
    }
}

extension TimeInterval {
    var mmss: String {
        let total = max(0, self)
        let minutes = Int(total) / 60
        let seconds = Int(total) % 60
        let tenths = Int((total - floor(total)) * 10)
        if self < 10 {
            return String(format: "%d:%02d.%d", minutes, seconds, tenths)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }

    var mmssPrecise: String {
        let total = max(0, self)
        let minutes = Int(total) / 60
        let seconds = Int(total) % 60
        let hundredths = Int((total - floor(total)) * 100)
        return String(format: "%d:%02d.%02d", minutes, seconds, hundredths)
    }
}

func formattedPlaylistDuration(_ tracks: [Track]) -> String {
    let total = Int(tracks.reduce(0) { $0 + $1.duration })
    if total < 3600 {
        return "\(total / 60) min"
    }
    return "\(total / 3600) hr \((total % 3600) / 60) min"
}
