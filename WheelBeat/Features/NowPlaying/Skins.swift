import SwiftUI
import UIKit

struct WheelPalette {
    var ringTop: Color
    var ringBottom: Color
    var ringStroke: Color
    var glyph: Color
    var centerTop: Color
    var centerBottom: Color
    var centerStroke: Color
}

struct ClickWheelView: View {
    let palette: WheelPalette
    var size: CGFloat = 232
    var onScroll: (Int) -> Void
    var onSelect: () -> Void
    var onMenu: () -> Void
    var onPrevious: () -> Void
    var onNext: () -> Void
    var onPlayPause: () -> Void

    @AppStorage("wb.wheelSensitivity") private var sensitivity: Double = 1.0
    @State private var lastAngle: Double?
    @State private var accumulated: Double = 0
    private let detent = 14.0 * .pi / 180.0

    var body: some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: [palette.ringTop, palette.ringBottom], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(Circle().strokeBorder(palette.ringStroke, lineWidth: 1.5))
                .overlay(Circle().strokeBorder(palette.ringStroke.opacity(0.35), lineWidth: 1).padding(16))
                .contentShape(Circle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            handleDrag(value.location, center: CGPoint(x: size / 2, y: size / 2), outer: size / 2)
                        }
                        .onEnded { _ in
                            lastAngle = nil
                            accumulated = 0
                        }
                )
            VStack {
                Button(action: onMenu) {
                    Text("MENU")
                        .font(.system(size: max(9, size * 0.045), weight: .bold))
                        .foregroundStyle(palette.glyph)
                        .frame(width: size * 0.32, height: size * 0.16)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Menu")
                Spacer()
                Button(action: onPlayPause) {
                    Image(systemName: "playpause.fill")
                        .font(.system(size: size * 0.055, weight: .semibold))
                        .foregroundStyle(palette.glyph)
                        .frame(width: size * 0.26, height: size * 0.16)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Play or pause")
            }
            .frame(height: size * 0.74)
            HStack {
                Button(action: onPrevious) {
                    Image(systemName: "backward.end.fill")
                        .font(.system(size: size * 0.055, weight: .semibold))
                        .foregroundStyle(palette.glyph)
                        .frame(width: size * 0.16, height: size * 0.3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Previous track")
                Spacer()
                Button(action: onNext) {
                    Image(systemName: "forward.end.fill")
                        .font(.system(size: size * 0.055, weight: .semibold))
                        .foregroundStyle(palette.glyph)
                        .frame(width: size * 0.16, height: size * 0.3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Next track")
            }
            .frame(width: size * 0.74)
            Button(action: onSelect) {
                Circle()
                    .fill(LinearGradient(colors: [palette.centerTop, palette.centerBottom], startPoint: .top, endPoint: .bottom))
                    .overlay(Circle().strokeBorder(palette.centerStroke, lineWidth: 1))
                    .frame(width: size * 0.32, height: size * 0.32)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Select")
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .contain)
        .accessibilityHint("Rotate on the outer ring to adjust volume. Use the buttons for Menu, Previous, Play, Next, and Select.")
    }

    private func handleDrag(_ location: CGPoint, center: CGPoint, outer: CGFloat) {
        let dx = location.x - center.x
        let dy = location.y - center.y
        let radius = hypot(dx, dy)
        guard radius >= outer * 0.42, radius <= outer * 1.04 else {
            lastAngle = nil
            return
        }
        let angle = atan2(dy, dx)
        if let last = lastAngle {
            var delta = angle - last
            if delta > .pi { delta -= 2 * .pi }
            if delta < -.pi { delta += 2 * .pi }
            accumulated += Double(delta) * sensitivity
            while abs(accumulated) >= detent {
                let direction = accumulated > 0 ? 1 : -1
                accumulated -= Double(direction) * detent
                onScroll(direction)
                WBHaptics.selection()
            }
        }
        lastAngle = angle
    }
}

struct SkinArtworkView: View {
    let snapshot: NowPlayingSnapshot
    var size: CGFloat
    var cornerRadius: CGFloat = 14

    var body: some View {
        Group {
            if let image = snapshot.artwork {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    LinearGradient(colors: [Color.wbAmber.opacity(0.9), Color.wbCharcoal], startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: "music.note")
                        .font(.system(size: size * 0.34, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.92))
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

struct SkinProgressBar: View {
    let fraction: Double
    let trackColor: Color
    let fillColor: Color
    var height: CGFloat = 4

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(trackColor).frame(height: height)
                Capsule().fill(fillColor)
                    .frame(width: max(0, geo.size.width * min(max(fraction, 0), 1)), height: height)
            }
        }
        .frame(height: height)
    }
}

struct ClassicWheelPalette {
    let bodyTop: Color
    let bodyBottom: Color
    let screenBackground: Color
    let screenText: Color
    let screenAccent: Color
    let edge: Color
    let wheel: WheelPalette
}

struct ClassicWheelSkinView: View {
    let snapshot: NowPlayingSnapshot
    let actions: PlayerActions
    let palette: ClassicWheelPalette

    var body: some View {
        ZStack {
            LinearGradient(colors: [palette.bodyTop, palette.bodyBottom], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 14) {
                Spacer(minLength: 56)
                HStack(spacing: 12) {
                    SkinArtworkView(snapshot: snapshot, size: 112, cornerRadius: 14)
                        .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(snapshot.title)
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.screenText)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                        Text(snapshot.artist)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(palette.screenText.opacity(0.82))
                            .lineLimit(1)
                        Text(snapshot.album)
                            .font(.system(size: 11))
                            .foregroundStyle(palette.screenText.opacity(0.62))
                            .lineLimit(1)
                        Spacer(minLength: 2)
                        SkinProgressBar(fraction: snapshot.duration > 0 ? snapshot.position / snapshot.duration : 0, trackColor: palette.screenText.opacity(0.22), fillColor: palette.screenAccent, height: 4)
                        HStack {
                            Text(snapshot.position.mmss)
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            Spacer()
                            Text(snapshot.duration.mmss)
                                .font(.system(size: 12, weight: .medium, design: .monospaced))
                        }
                        .foregroundStyle(palette.screenText.opacity(0.85))
                        if let loop = snapshot.loop {
                            Label("A-B \(loop.a.mmss)–\(loop.b.mmss)", systemImage: "repeat")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(palette.screenAccent)
                        } else if let a = snapshot.pendingA {
                            Text("A \(a.mmss) · Tap again to set B")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(palette.screenAccent)
                        } else if snapshot.rate != 1.0 {
                            Text(String(format: "%.2fx", snapshot.rate))
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(palette.screenAccent)
                        }
                    }
                    .padding(12)
                    .frame(width: 196, height: 118, alignment: .topLeading)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.screenBackground))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(palette.edge.opacity(0.55), lineWidth: 1.5))
                }
                .padding(.horizontal, 20)
                Spacer(minLength: 6)
                ClickWheelView(
                    palette: palette.wheel,
                    size: 236,
                    onScroll: { direction in
                        actions.setVolume(snapshot.volume + Float(direction) * 0.05)
                    },
                    onSelect: actions.togglePlayPause,
                    onMenu: actions.back,
                    onPrevious: actions.previous,
                    onNext: actions.next,
                    onPlayPause: actions.togglePlayPause
                )
                Spacer(minLength: 176)
            }
        }
    }
}

struct SilverClassicSkin: View {
    let snapshot: NowPlayingSnapshot
    let actions: PlayerActions

    var body: some View {
        ClassicWheelSkinView(snapshot: snapshot, actions: actions, palette: ClassicWheelPalette(
            bodyTop: Color(white: 0.83),
            bodyBottom: Color(white: 0.58),
            screenBackground: Color(red: 0.09, green: 0.12, blue: 0.1),
            screenText: Color(red: 0.86, green: 0.95, blue: 0.72),
            screenAccent: Color.wbAmber,
            edge: Color(white: 0.35),
            wheel: WheelPalette(
                ringTop: Color(white: 0.93),
                ringBottom: Color(white: 0.72),
                ringStroke: Color(white: 0.55),
                glyph: Color(white: 0.2),
                centerTop: Color(white: 0.95),
                centerBottom: Color(white: 0.76),
                centerStroke: Color(white: 0.6)
            )
        ))
    }
}

struct GraphiteClassicSkin: View {
    let snapshot: NowPlayingSnapshot
    let actions: PlayerActions

    var body: some View {
        ClassicWheelSkinView(snapshot: snapshot, actions: actions, palette: ClassicWheelPalette(
            bodyTop: Color(white: 0.24),
            bodyBottom: Color(white: 0.09),
            screenBackground: Color(red: 0.03, green: 0.04, blue: 0.05),
            screenText: Color(red: 0.88, green: 0.92, blue: 0.98),
            screenAccent: Color(red: 0.55, green: 0.78, blue: 1.0),
            edge: Color(white: 0.36),
            wheel: WheelPalette(
                ringTop: Color(white: 0.32),
                ringBottom: Color(white: 0.16),
                ringStroke: Color(white: 0.4),
                glyph: Color(white: 0.85),
                centerTop: Color(white: 0.36),
                centerBottom: Color(white: 0.18),
                centerStroke: Color(white: 0.44)
            )
        ))
    }
}

struct SunriseSkin: View {
    let snapshot: NowPlayingSnapshot
    let actions: PlayerActions

    var body: some View {
        ClassicWheelSkinView(snapshot: snapshot, actions: actions, palette: ClassicWheelPalette(
            bodyTop: Color(red: 1.0, green: 0.95, blue: 0.88),
            bodyBottom: Color(red: 0.98, green: 0.75, blue: 0.56),
            screenBackground: Color(red: 0.92, green: 0.45, blue: 0.16),
            screenText: Color(red: 1.0, green: 0.97, blue: 0.9),
            screenAccent: Color(red: 0.35, green: 0.12, blue: 0.02),
            edge: Color(red: 0.85, green: 0.55, blue: 0.35),
            wheel: WheelPalette(
                ringTop: Color(red: 1.0, green: 0.66, blue: 0.36),
                ringBottom: Color(red: 0.94, green: 0.45, blue: 0.16),
                ringStroke: Color(red: 0.78, green: 0.36, blue: 0.12),
                glyph: Color(red: 0.4, green: 0.14, blue: 0.02),
                centerTop: Color(red: 1.0, green: 0.72, blue: 0.42),
                centerBottom: Color(red: 0.96, green: 0.5, blue: 0.2),
                centerStroke: Color(red: 0.82, green: 0.4, blue: 0.14)
            )
        ))
    }
}

struct CassetteDeckSkin: View {
    let snapshot: NowPlayingSnapshot
    let actions: PlayerActions

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.2, green: 0.18, blue: 0.16), Color(red: 0.07, green: 0.07, blue: 0.07)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 16) {
                Spacer(minLength: 56)
                VStack(spacing: 0) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(snapshot.title)
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(Color(red: 0.18, green: 0.14, blue: 0.1))
                                .lineLimit(1)
                            Text(snapshot.artist)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Color(red: 0.36, green: 0.3, blue: 0.22))
                                .lineLimit(1)
                        }
                        Spacer()
                        Text("SIDE A")
                            .font(.system(size: 11, weight: .heavy, design: .monospaced))
                            .foregroundStyle(Color(red: 0.36, green: 0.3, blue: 0.22))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Color(red: 0.93, green: 0.86, blue: 0.7))
                    HStack(spacing: 24) {
                        CassetteReel(angle: snapshot.position * (snapshot.isPlaying ? 140 : 0))
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color(red: 0.12, green: 0.11, blue: 0.1))
                            .frame(width: 96, height: 40)
                            .overlay(
                                VStack(spacing: 3) {
                                    SkinProgressBar(fraction: snapshot.duration > 0 ? snapshot.position / snapshot.duration : 0, trackColor: .white.opacity(0.2), fillColor: Color.wbAmber, height: 4)
                                    Text(snapshot.position.mmss)
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundStyle(Color.wbAmber)
                                }
                                .padding(.horizontal, 10)
                            )
                        CassetteReel(angle: snapshot.position * (snapshot.isPlaying ? 140 : 0) + 90)
                    }
                    .padding(.vertical, 22)
                    .frame(maxWidth: .infinity)
                    .background(Color(red: 0.86, green: 0.78, blue: 0.62))
                    HStack(spacing: 8) {
                        ForEach(0..<6, id: \.self) { index in
                            Capsule()
                                .fill(Color(red: 0.3, green: 0.26, blue: 0.2).opacity(0.35))
                                .frame(width: 18, height: 5)
                        }
                    }
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity)
                    .background(Color(red: 0.9, green: 0.82, blue: 0.66))
                }
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color(red: 0.3, green: 0.27, blue: 0.22), lineWidth: 2))
                .padding(.horizontal, 22)
                if let loop = snapshot.loop {
                    Label("LOOP  \(loop.a.mmss) – \(loop.b.mmss)", systemImage: "repeat")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.wbAmber)
                } else {
                    Text(snapshot.isPlaying ? "PLAY ▶" : "PAUSED")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                HStack(spacing: 12) {
                    cassetteButton("REW", icon: "backward.end.fill", action: actions.previous)
                    cassetteButton(snapshot.isPlaying ? "PAUSE" : "PLAY", icon: snapshot.isPlaying ? "pause.fill" : "play.fill", action: actions.togglePlayPause, highlighted: true)
                    cassetteButton("FF", icon: "forward.end.fill", action: actions.next)
                    cassetteButton("MENU", icon: "line.3.horizontal", action: actions.back)
                }
                .padding(.horizontal, 20)
                Spacer(minLength: 178)
            }
        }
    }

    private func cassetteButton(_ title: String, icon: String, action: @escaping () -> Void, highlighted: Bool = false) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .bold))
                Text(title)
                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
            }
            .foregroundStyle(highlighted ? Color.wbCharcoal : Color(red: 0.86, green: 0.82, blue: 0.74))
            .frame(maxWidth: .infinity)
            .frame(height: 66)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(highlighted ? Color.wbAmber : Color(red: 0.2, green: 0.19, blue: 0.18))
            )
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

struct CassetteReel: View {
    let angle: Double

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(red: 0.14, green: 0.13, blue: 0.12))
                .frame(width: 76, height: 76)
            Circle()
                .strokeBorder(Color(red: 0.86, green: 0.78, blue: 0.62), lineWidth: 3)
                .frame(width: 58, height: 58)
            ForEach(0..<6, id: \.self) { index in
                Capsule()
                    .fill(Color(red: 0.86, green: 0.78, blue: 0.62))
                    .frame(width: 5, height: 22)
                    .offset(y: -14)
                    .rotationEffect(.degrees(Double(index) * 60))
            }
            Circle()
                .fill(Color(red: 0.5, green: 0.45, blue: 0.36))
                .frame(width: 14, height: 14)
        }
        .rotationEffect(.degrees(angle))
    }
}

struct CompactDiscSkin: View {
    let snapshot: NowPlayingSnapshot
    let actions: PlayerActions

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.08, green: 0.1, blue: 0.18), Color(red: 0.02, green: 0.03, blue: 0.06)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 16) {
                Spacer(minLength: 56)
                ZStack {
                    Circle()
                        .fill(AngularGradient(gradient: Gradient(colors: [.white.opacity(0.85), .cyan.opacity(0.5), .purple.opacity(0.5), .yellow.opacity(0.45), .white.opacity(0.85)]), center: .center))
                        .frame(width: 244, height: 244)
                        .overlay(
                            ForEach(1..<5, id: \.self) { ring in
                                Circle().strokeBorder(Color.black.opacity(0.08), lineWidth: 1).frame(width: CGFloat(244 - ring * 34), height: CGFloat(244 - ring * 34))
                            }
                        )
                        .rotationEffect(.degrees(snapshot.position * 70))
                        .shadow(color: .white.opacity(0.12), radius: 18)
                    Circle()
                        .fill(Color(red: 0.06, green: 0.07, blue: 0.1))
                        .frame(width: 74, height: 74)
                    if let artwork = snapshot.artwork {
                        Image(uiImage: artwork)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 62, height: 62)
                            .clipShape(Circle())
                    } else {
                        Image(systemName: "opticaldisc")
                            .font(.system(size: 26))
                            .foregroundStyle(Color.wbAmber)
                    }
                    if snapshot.loop != nil {
                        Circle()
                            .stroke(Color.wbAmber, lineWidth: 4)
                            .frame(width: 244, height: 244)
                    }
                }
                VStack(spacing: 6) {
                    Text(snapshot.title)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(red: 0.85, green: 0.92, blue: 1.0))
                        .lineLimit(1)
                    Text(snapshot.artist)
                        .font(.system(size: 13))
                        .foregroundStyle(Color(red: 0.6, green: 0.72, blue: 0.9))
                        .lineLimit(1)
                    SkinProgressBar(fraction: snapshot.duration > 0 ? snapshot.position / snapshot.duration : 0, trackColor: Color.white.opacity(0.15), fillColor: Color(red: 0.5, green: 0.8, blue: 1.0), height: 4)
                        .padding(.horizontal, 44)
                        .padding(.top, 4)
                    HStack {
                        Text("TRACK")
                        Spacer()
                        Text(snapshot.position.mmss)
                        Spacer()
                        Text(snapshot.duration.mmss)
                    }
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Color(red: 0.6, green: 0.72, blue: 0.9))
                    .padding(.horizontal, 44)
                    if let loop = snapshot.loop {
                        Text("A-B \(loop.a.mmss) – \(loop.b.mmss)")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(Color.wbAmber)
                    }
                }
                Spacer(minLength: 6)
                HStack(spacing: 26) {
                    roundButton("backward.end.fill", actions.previous)
                    roundButton(snapshot.isPlaying ? "pause.fill" : "play.fill", actions.togglePlayPause, large: true)
                    roundButton("forward.end.fill", actions.next)
                }
                Spacer(minLength: 178)
            }
        }
    }

    private func roundButton(_ icon: String, _ action: @escaping () -> Void, large: Bool = false) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: large ? 22 : 16, weight: .semibold))
                .foregroundStyle(Color(red: 0.8, green: 0.9, blue: 1.0))
                .frame(width: large ? 66 : 52, height: large ? 66 : 52)
                .background(Circle().fill(Color.white.opacity(0.08)))
                .overlay(Circle().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(icon == "play.fill" || icon == "pause.fill" ? "Play or pause" : (icon.contains("backward") ? "Previous track" : "Next track"))
    }
}

struct PocketDiscSkin: View {
    let snapshot: NowPlayingSnapshot
    let actions: PlayerActions

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.04, green: 0.24, blue: 0.3), Color(red: 0.02, green: 0.08, blue: 0.12)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 16) {
                Spacer(minLength: 56)
                VStack(alignment: .leading, spacing: 8) {
                    Text("POCKET DISC")
                        .font(.system(size: 10, weight: .heavy, design: .monospaced))
                        .foregroundStyle(Color(red: 0.4, green: 0.9, blue: 0.72))
                    Text(snapshot.title)
                        .font(.system(size: 20, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color(red: 0.72, green: 1.0, blue: 0.85))
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                    Text(snapshot.artist)
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color(red: 0.55, green: 0.9, blue: 0.75))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    SkinProgressBar(fraction: snapshot.duration > 0 ? snapshot.position / snapshot.duration : 0, trackColor: Color(red: 0.3, green: 0.6, blue: 0.5).opacity(0.4), fillColor: Color(red: 0.45, green: 1.0, blue: 0.75), height: 4)
                    HStack {
                        Text(snapshot.position.mmss)
                        Spacer()
                        Text(snapshot.duration.mmss)
                    }
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color(red: 0.55, green: 0.9, blue: 0.75))
                    if let loop = snapshot.loop {
                        Text("A-B LOOP ON")
                            .font(.system(size: 10, weight: .heavy, design: .monospaced))
                            .foregroundStyle(Color.wbAmber)
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 190)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(red: 0.02, green: 0.1, blue: 0.08)))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color(red: 0.2, green: 0.45, blue: 0.36), lineWidth: 2))
                .padding(.horizontal, 28)
                Spacer(minLength: 8)
                HStack(spacing: 14) {
                    pocketButton("backward.fill", actions.previous)
                    pocketButton(snapshot.isPlaying ? "pause.fill" : "play.fill", actions.togglePlayPause)
                    pocketButton("forward.fill", actions.next)
                    pocketButton("list.bullet", actions.back)
                }
                Spacer(minLength: 178)
            }
        }
    }

    private func pocketButton(_ icon: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Color(red: 0.75, green: 1.0, blue: 0.88))
                .frame(width: 56, height: 56)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.07)))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color(red: 0.3, green: 0.65, blue: 0.52), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Control")
    }
}

struct BoomboxSkin: View {
    let snapshot: NowPlayingSnapshot
    let actions: PlayerActions

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.3, green: 0.24, blue: 0.18), Color(red: 0.1, green: 0.08, blue: 0.06)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 14) {
                Spacer(minLength: 52)
                Capsule()
                    .strokeBorder(Color(red: 0.45, green: 0.38, blue: 0.3), lineWidth: 8)
                    .frame(width: 180, height: 34)
                HStack(spacing: 14) {
                    speakerGrill
                    VStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(snapshot.title)
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(Color(red: 0.96, green: 0.78, blue: 0.4))
                                .lineLimit(1)
                            Text(snapshot.artist)
                                .font(.system(size: 10))
                                .foregroundStyle(Color(red: 0.8, green: 0.68, blue: 0.45))
                                .lineLimit(1)
                            SkinProgressBar(fraction: snapshot.duration > 0 ? snapshot.position / snapshot.duration : 0, trackColor: Color.wbAmber.opacity(0.25), fillColor: Color.wbAmber, height: 3)
                            Text(snapshot.position.mmss)
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(Color(red: 0.9, green: 0.74, blue: 0.45))
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color(red: 0.05, green: 0.05, blue: 0.04)))
                        VUMeter(level: snapshot.isPlaying ? (0.35 + 0.55 * abs(sin(snapshot.position * 4.2 + Double(snapshot.volume) * 2))) : 0.04)
                            .frame(height: 74)
                    }
                    speakerGrill
                }
                .padding(.horizontal, 18)
                HStack(spacing: 12) {
                    boomButton("backward.fill", actions.previous)
                    boomButton(snapshot.isPlaying ? "pause.fill" : "play.fill", actions.togglePlayPause, primary: true)
                    boomButton("forward.fill", actions.next)
                    boomButton("gearshape.fill", actions.openSkins)
                }
                .padding(.horizontal, 24)
                Spacer(minLength: 178)
            }
        }
    }

    private var speakerGrill: some View {
        ZStack {
            Circle().fill(Color(red: 0.08, green: 0.08, blue: 0.08))
            ForEach(0..<4, id: \.self) { ring in
                Circle()
                    .strokeBorder(Color(red: 0.32, green: 0.28, blue: 0.22), lineWidth: 3)
                    .padding(CGFloat(6 + ring * 9))
            }
            Circle()
                .fill(Color(red: 0.2, green: 0.18, blue: 0.15))
                .frame(width: 22, height: 22)
        }
        .frame(width: 92, height: 92)
        .overlay(Circle().strokeBorder(Color(red: 0.4, green: 0.34, blue: 0.26), lineWidth: 3))
    }

    private func boomButton(_ icon: String, _ action: @escaping () -> Void, primary: Bool = false) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(primary ? Color.wbCharcoal : Color(red: 0.92, green: 0.82, blue: 0.66))
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(primary ? Color.wbAmber : Color(red: 0.24, green: 0.2, blue: 0.16)))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Boombox control")
    }
}

struct VUMeter: View {
    let level: Double

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                RoundedRectangle(cornerRadius: 6).fill(Color(red: 0.9, green: 0.82, blue: 0.62))
                RoundedRectangle(cornerRadius: 6).strokeBorder(Color(red: 0.3, green: 0.24, blue: 0.18), lineWidth: 2)
                Path { path in
                    let center = CGPoint(x: w / 2, y: h * 0.9)
                    path.addArc(center: center, radius: w * 0.28, startAngle: .degrees(200), endAngle: .degrees(340), clockwise: false)
                }
                .stroke(Color(red: 0.25, green: 0.2, blue: 0.15), lineWidth: 1.5)
                Rectangle()
                    .fill(Color(red: 0.16, green: 0.12, blue: 0.1))
                    .frame(width: 2, height: h * 0.55)
                    .offset(y: -h * 0.18)
                    .rotationEffect(.degrees(-62 + level * 124), anchor: .bottom)
            }
        }
    }
}

struct VinylTableSkin: View {
    let snapshot: NowPlayingSnapshot
    let actions: PlayerActions

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.22, green: 0.14, blue: 0.09), Color(red: 0.08, green: 0.05, blue: 0.04)], startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            VStack(spacing: 16) {
                Spacer(minLength: 56)
                ZStack(alignment: .topTrailing) {
                    ZStack {
                        Circle()
                            .fill(Color.black)
                            .frame(width: 258, height: 258)
                            .overlay(
                                ForEach(0..<7, id: \.self) { ring in
                                    Circle()
                                        .strokeBorder(Color.white.opacity(0.06), lineWidth: 1)
                                        .padding(CGFloat(12 + ring * 13))
                                }
                            )
                            .rotationEffect(.degrees(snapshot.position * 50))
                        if let artwork = snapshot.artwork {
                            Image(uiImage: artwork)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 108, height: 108)
                                .clipShape(Circle())
                                .overlay(Circle().strokeBorder(Color.black.opacity(0.4), lineWidth: 1))
                        } else {
                            Circle()
                                .fill(Color.wbAmber)
                                .frame(width: 108, height: 108)
                            Image(systemName: "music.note")
                                .font(.system(size: 34, weight: .bold))
                                .foregroundStyle(Color.wbCharcoal)
                        }
                        Circle()
                            .fill(Color(red: 0.28, green: 0.26, blue: 0.24))
                            .frame(width: 12, height: 12)
                        if let loop = snapshot.loop {
                            Circle()
                                .trim(from: loop.a / max(snapshot.duration, 0.1), to: loop.b / max(snapshot.duration, 0.1))
                                .stroke(Color.wbAmber, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                                .frame(width: 258, height: 258)
                        }
                    }
                    .padding(.horizontal, 40)
                    ZStack(alignment: .top) {
                        Circle()
                            .fill(Color(red: 0.65, green: 0.62, blue: 0.58))
                            .frame(width: 34, height: 34)
                            .offset(x: 22, y: 8)
                        Capsule()
                            .fill(LinearGradient(colors: [Color(red: 0.8, green: 0.78, blue: 0.74), Color(red: 0.45, green: 0.43, blue: 0.4)], startPoint: .leading, endPoint: .trailing))
                            .frame(width: 10, height: 148)
                            .offset(x: 22, y: 34)
                            .rotationEffect(.degrees(snapshot.isPlaying ? 14 : 28), anchor: .top)
                    }
                    .frame(width: 120, height: 170, alignment: .topTrailing)
                    .padding(.trailing, 16)
                }
                VStack(spacing: 5) {
                    Text(snapshot.title)
                        .font(.system(size: 19, weight: .bold, design: .serif))
                        .foregroundStyle(Color(red: 0.96, green: 0.9, blue: 0.8))
                        .lineLimit(1)
                    Text(snapshot.artist)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color(red: 0.8, green: 0.68, blue: 0.55))
                        .lineLimit(1)
                    SkinProgressBar(fraction: snapshot.duration > 0 ? snapshot.position / snapshot.duration : 0, trackColor: Color.white.opacity(0.12), fillColor: Color.wbAmber, height: 4)
                        .padding(.horizontal, 46)
                        .padding(.top, 6)
                    HStack {
                        Text(snapshot.position.mmss)
                        Spacer()
                        Text(snapshot.duration.mmss)
                    }
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Color(red: 0.78, green: 0.66, blue: 0.52))
                    .padding(.horizontal, 46)
                }
                Spacer(minLength: 6)
                HStack(spacing: 22) {
                    vinylButton("backward.fill", actions.previous)
                    vinylButton(snapshot.isPlaying ? "pause.fill" : "play.fill", actions.togglePlayPause, large: true)
                    vinylButton("forward.fill", actions.next)
                }
                Spacer(minLength: 178)
            }
        }
    }

    private func vinylButton(_ icon: String, _ action: @escaping () -> Void, large: Bool = false) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: large ? 20 : 15, weight: .semibold))
                .foregroundStyle(Color(red: 0.96, green: 0.9, blue: 0.8))
                .frame(width: large ? 62 : 48, height: large ? 62 : 48)
                .background(Circle().fill(Color.white.opacity(0.08)))
                .overlay(Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Vinyl control")
    }
}

struct ReceiverSkin: View {
    let snapshot: NowPlayingSnapshot
    let actions: PlayerActions
    @State private var lastVolume: Float = -1

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.35, green: 0.22, blue: 0.12), Color(red: 0.16, green: 0.1, blue: 0.06)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 16) {
                Spacer(minLength: 56)
                VStack(spacing: 14) {
                    HStack(alignment: .bottom, spacing: 8) {
                        ForEach(0..<8, id: \.self) { index in
                            let base = snapshot.eqGains.isEmpty ? 0 : snapshot.eqGains[index % 6]
                            let level = snapshot.isPlaying ? (0.4 + 0.6 * abs(sin(snapshot.position * (2.2 + Double(index) * 0.35) + Double(snapshot.volume)))) : 0.08
                            let heightValue = 10 + level * 44 + (Double(base) > 0 ? 6 : 0)
                            RoundedRectangle(cornerRadius: 2)
                                .fill(LinearGradient(colors: [Color.wbAmber, Color(red: 1.0, green: 0.8, blue: 0.35)], startPoint: .bottom, endPoint: .top))
                                .frame(maxWidth: .infinity)
                                .frame(height: max(6, heightValue))
                        }
                    }
                    .frame(height: 62, alignment: .bottom)
                    .padding(.horizontal, 6)
                    VStack(spacing: 4) {
                        Text(snapshot.title)
                            .font(.system(size: 16, weight: .bold, design: .serif))
                            .foregroundStyle(Color(red: 0.98, green: 0.82, blue: 0.5))
                            .lineLimit(1)
                        Text(snapshot.artist)
                            .font(.system(size: 12))
                            .foregroundStyle(Color(red: 0.82, green: 0.68, blue: 0.44))
                            .lineLimit(1)
                    }
                    SkinProgressBar(fraction: snapshot.duration > 0 ? snapshot.position / snapshot.duration : 0, trackColor: Color.black.opacity(0.4), fillColor: Color.wbAmber, height: 5)
                    HStack(spacing: 28) {
                        VStack(spacing: 6) {
                            Text("VOLUME")
                                .font(.system(size: 9, weight: .heavy, design: .monospaced))
                                .foregroundStyle(Color(red: 0.75, green: 0.62, blue: 0.42))
                            ZStack {
                                Circle()
                                    .fill(LinearGradient(colors: [Color(red: 0.55, green: 0.52, blue: 0.48), Color(red: 0.22, green: 0.21, blue: 0.2)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .frame(width: 86, height: 86)
                                Capsule()
                                    .fill(Color.wbAmber)
                                    .frame(width: 4, height: 34)
                                    .offset(y: -20)
                                    .rotationEffect(.degrees(-135 + Double(snapshot.volume) * 270))
                            }
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { value in
                                        let delta = Float(-value.translation.height / 140)
                                        let base = lastVolume < 0 ? snapshot.volume : lastVolume
                                        let newValue = min(max(base + delta, 0), 1)
                                        actions.setVolume(newValue)
                                    }
                                    .onEnded { _ in lastVolume = -1 }
                            )
                            .accessibilityLabel("Volume knob")
                        }
                        VStack(alignment: .leading, spacing: 10) {
                            Text("STEREOCASTER")
                                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                                .foregroundStyle(Color(red: 0.8, green: 0.68, blue: 0.45))
                            Text(snapshot.isPlaying ? "RECEIVING" : "STANDBY")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundStyle(Color.wbAmber)
                            HStack(spacing: 12) {
                                receiverButton("backward.fill", actions.previous)
                                receiverButton(snapshot.isPlaying ? "pause.fill" : "play.fill", actions.togglePlayPause)
                                receiverButton("forward.fill", actions.next)
                            }
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(LinearGradient(colors: [Color(red: 0.2, green: 0.18, blue: 0.16), Color(red: 0.1, green: 0.09, blue: 0.08)], startPoint: .top, endPoint: .bottom))
                )
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color(red: 0.5, green: 0.42, blue: 0.32), lineWidth: 2))
                .padding(.horizontal, 20)
                Spacer(minLength: 178)
            }
        }
    }

    private func receiverButton(_ icon: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Color(red: 0.96, green: 0.82, blue: 0.52))
                .frame(width: 46, height: 46)
                .background(Circle().fill(Color.white.opacity(0.08)))
                .overlay(Circle().strokeBorder(Color(red: 0.45, green: 0.38, blue: 0.28), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Receiver control")
    }
}

struct NeonEQSkin: View {
    let snapshot: NowPlayingSnapshot
    let actions: PlayerActions

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.06, green: 0.02, blue: 0.16), Color(red: 0.01, green: 0.01, blue: 0.05)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 16) {
                Spacer(minLength: 56)
                VStack(spacing: 4) {
                    Text(snapshot.title)
                        .font(.system(size: 20, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color(red: 0.3, green: 1.0, blue: 0.95))
                        .shadow(color: Color(red: 0.3, green: 1.0, blue: 0.95).opacity(0.7), radius: 8)
                        .lineLimit(1)
                    Text(snapshot.artist)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(red: 1.0, green: 0.35, blue: 0.9))
                        .shadow(color: Color(red: 1.0, green: 0.35, blue: 0.9).opacity(0.6), radius: 6)
                        .lineLimit(1)
                }
                HStack(alignment: .bottom, spacing: 5) {
                    ForEach(0..<16, id: \.self) { index in
                        let wave = snapshot.isPlaying ? (0.25 + 0.75 * abs(sin(snapshot.position * (2.4 + Double(index) * 0.22) + Double(index) * 0.7))) : 0.1
                        let barHeight = 18 + wave * 130
                        RoundedRectangle(cornerRadius: 2)
                            .fill(LinearGradient(colors: [Color(red: 0.2, green: 0.9, blue: 1.0), Color(red: 0.95, green: 0.25, blue: 0.95)], startPoint: .bottom, endPoint: .top))
                            .frame(width: 9, height: barHeight)
                            .shadow(color: Color(red: 0.6, green: 0.4, blue: 1.0).opacity(0.6), radius: 5)
                    }
                }
                .frame(height: 160, alignment: .bottom)
                SkinProgressBar(fraction: snapshot.duration > 0 ? snapshot.position / snapshot.duration : 0, trackColor: Color.white.opacity(0.1), fillColor: Color(red: 0.3, green: 1.0, blue: 0.95), height: 4)
                    .padding(.horizontal, 30)
                HStack {
                    Text(snapshot.position.mmss)
                    Spacer()
                    Text(snapshot.duration.mmss)
                }
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(Color(red: 0.3, green: 1.0, blue: 0.95))
                .padding(.horizontal, 30)
                if let loop = snapshot.loop {
                    Text("LOOP \(loop.a.mmss) – \(loop.b.mmss)")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .foregroundStyle(Color(red: 1.0, green: 0.35, blue: 0.9))
                } else {
                    Text(snapshot.isPlaying ? "READY" : "PAUSED")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .foregroundStyle(Color.white.opacity(0.4))
                }
                Spacer(minLength: 4)
                HStack(spacing: 16) {
                    neonButton("backward.fill", actions.previous)
                    neonButton(snapshot.isPlaying ? "pause.fill" : "play.fill", actions.togglePlayPause, primary: true)
                    neonButton("forward.fill", actions.next)
                    neonButton("slider.horizontal.3", actions.openEQ)
                }
                Spacer(minLength: 178)
            }
        }
    }

    private func neonButton(_ icon: String, _ action: @escaping () -> Void, primary: Bool = false) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: primary ? 18 : 15, weight: .bold))
                .foregroundStyle(primary ? Color(red: 0.05, green: 0.02, blue: 0.12) : Color(red: 0.3, green: 1.0, blue: 0.95))
                .frame(width: primary ? 62 : 48, height: primary ? 62 : 48)
                .background(Circle().fill(primary ? Color(red: 0.3, green: 1.0, blue: 0.95) : Color.white.opacity(0.06)))
                .overlay(Circle().strokeBorder(Color(red: 0.3, green: 1.0, blue: 0.95).opacity(0.6), lineWidth: 1))
                .shadow(color: Color(red: 0.3, green: 1.0, blue: 0.95).opacity(0.4), radius: primary ? 10 : 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Neon control")
    }
}

struct SplitFlapSkin: View {
    let snapshot: NowPlayingSnapshot
    let actions: PlayerActions

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.15, green: 0.15, blue: 0.16), Color(red: 0.07, green: 0.07, blue: 0.08)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 18) {
                Spacer(minLength: 56)
                VStack(spacing: 12) {
                    Text("NOW PLAYING")
                        .font(.system(size: 10, weight: .heavy, design: .monospaced))
                        .foregroundStyle(Color.white.opacity(0.45))
                    FlapTextRow(text: snapshot.title, maxCharacters: 16)
                    FlapTextRow(text: snapshot.artist, maxCharacters: 16, small: true)
                    HStack(spacing: 12) {
                        FlapTextRow(text: snapshot.position.mmss, maxCharacters: 5)
                        Text("–")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(Color.white.opacity(0.4))
                        FlapTextRow(text: snapshot.duration.mmss, maxCharacters: 5)
                    }
                    if let loop = snapshot.loop {
                        HStack(spacing: 8) {
                            flapChip("A \(loop.a.mmss)")
                            flapChip("B \(loop.b.mmss)")
                            flapChip("LOOP")
                        }
                    } else if let a = snapshot.pendingA {
                        HStack(spacing: 8) {
                            flapChip("A \(a.mmss)")
                            flapChip("SET B")
                        }
                    }
                }
                .padding(22)
                .frame(maxWidth: .infinity)
                .background(Color(red: 0.1, green: 0.1, blue: 0.11))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(.horizontal, 20)
                Spacer(minLength: 6)
                HStack(spacing: 18) {
                    flapButton("backward.fill", actions.previous)
                    flapButton(snapshot.isPlaying ? "pause.fill" : "play.fill", actions.togglePlayPause, primary: true)
                    flapButton("forward.fill", actions.next)
                }
                Spacer(minLength: 178)
            }
        }
    }

    private func flapChip(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .heavy, design: .monospaced))
            .foregroundStyle(Color.wbAmber)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 5))
    }

    private func flapButton(_ icon: String, _ action: @escaping () -> Void, primary: Bool = false) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: primary ? 18 : 15, weight: .bold))
                .foregroundStyle(primary ? Color.wbCharcoal : Color.white.opacity(0.82))
                .frame(width: primary ? 62 : 50, height: primary ? 62 : 50)
                .background(RoundedRectangle(cornerRadius: 10).fill(primary ? Color.wbAmber : Color.white.opacity(0.08)))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Split-flap control")
    }
}

struct FlapTextRow: View {
    let text: String
    let maxCharacters: Int
    var small: Bool = false

    var body: some View {
        let chars = Array(text.uppercased().prefix(maxCharacters)).map { String($0) }
        HStack(spacing: 3) {
            ForEach(0..<maxCharacters, id: \.self) { index in
                let char = index < chars.count ? chars[index] : " "
                ZStack {
                    RoundedRectangle(cornerRadius: 4).fill(Color(red: 0.05, green: 0.05, blue: 0.06))
                    Rectangle().fill(Color.black.opacity(0.5)).frame(height: 1)
                    Text(char)
                        .font(.system(size: small ? 14 : 19, weight: .heavy, design: .monospaced))
                        .foregroundStyle(Color(red: 0.96, green: 0.94, blue: 0.88))
                }
                .frame(width: small ? 18 : 22, height: small ? 26 : 32)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

struct ModernGlassSkin: View {
    let snapshot: NowPlayingSnapshot
    let actions: PlayerActions
    @State private var isScrubbing = false
    @State private var scrubValue = 0.0

    var body: some View {
        ZStack {
            background
            VStack(spacing: 18) {
                Spacer(minLength: 56)
                SkinArtworkView(snapshot: snapshot, size: 268, cornerRadius: 28)
                    .shadow(color: .black.opacity(0.35), radius: 30, y: 12)
                VStack(spacing: 6) {
                    Text(snapshot.title)
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                    Text(snapshot.artist)
                        .font(.headline)
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(1)
                    if let loop = snapshot.loop {
                        Label("A-B Loop · \(loop.a.mmss) – \(loop.b.mmss)", systemImage: "repeat")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.wbAmber)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(.ultraThinMaterial, in: Capsule())
                    } else if let a = snapshot.pendingA {
                        Label("A set at \(a.mmss) · Tap A-B to set B", systemImage: "b.circle.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.wbWarning)
                    }
                }
                .padding(.horizontal, 24)
                VStack(spacing: 4) {
                    Slider(value: Binding(get: { isScrubbing ? scrubValue : snapshot.position }, set: { newValue in
                        scrubValue = newValue
                        isScrubbing = true
                    }), in: 0...max(snapshot.duration, 0.1), onEditingChanged: { editing in
                        if !editing {
                            actions.seek(scrubValue)
                            isScrubbing = false
                        }
                    })
                    .tint(Color.wbAmber)
                    .accessibilityLabel("Playback position")
                    HStack {
                        Text((isScrubbing ? scrubValue : snapshot.position).mmss)
                        Spacer()
                        Text(snapshot.duration.mmss)
                    }
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.white.opacity(0.72))
                }
                .padding(.horizontal, 30)
                HStack(spacing: 28) {
                    glassButton("backward.fill", actions.previous)
                    glassButton(snapshot.isPlaying ? "pause.fill" : "play.fill", actions.togglePlayPause, large: true)
                    glassButton("forward.fill", actions.next)
                }
                Spacer(minLength: 178)
            }
        }
    }

    private var background: some View {
        ZStack {
            if let artwork = snapshot.artwork {
                Image(uiImage: artwork)
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                    .blur(radius: 40)
                    .overlay(Color.black.opacity(0.55))
            } else {
                LinearGradient(colors: [Color(red: 0.12, green: 0.16, blue: 0.26), Color.wbCharcoal], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
            }
        }
        .ignoresSafeArea()
    }

    private func glassButton(_ icon: String, _ action: @escaping () -> Void, large: Bool = false) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: large ? 24 : 18, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: large ? 74 : 54, height: large ? 74 : 54)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(icon == "play.fill" || icon == "pause.fill" ? "Play or pause" : (icon.contains("backward") ? "Previous track" : "Next track"))
    }
}
