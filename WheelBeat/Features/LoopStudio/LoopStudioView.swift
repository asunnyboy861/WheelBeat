import SwiftUI

struct LoopStudioView: View {
    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var player: PlayerController
    @Environment(\.dismiss) private var dismiss
    @StateObject private var purchase = PurchaseManager.shared

    @State private var peaks: [Float] = []
    @State private var isLoadingWaveform = false
    @State private var aValue: Double = 0
    @State private var bValue: Double = 5
    @State private var step: Double = 0.05
    @State private var loopCount: Int = 0
    @State private var gap: Double = 0
    @State private var studioRate: Double = 1.0
    @State private var savedLoops: [LoopRegionRecord] = []
    @State private var newLabel: String = ""
    @State private var segments: [(start: Double, end: Double)] = []
    @State private var showDeleteConfirm = false
    @State private var pendingDelete: LoopRegionRecord?
    @State private var hint: String?
    @State private var hintTask: Task<Void, Never>?
    @State private var trainerEnabled = false
    @State private var trainerTarget: Double = 1.0
    @State private var trainerEvery: Int = 2
    @State private var didLoad = false

    private var duration: Double {
        max(player.duration, 0.2)
    }

    private var track: Track? { player.currentTrack }

    private var minLoopLength: Double { 0.2 }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    waveformSection
                    nudgeSection
                    settingsSection
                    saveSection
                    savedLoopsSection
                    segmentSection
                    trainerSection
                }
                .padding(20)
                .padding(.bottom, 30)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Loop Studio")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .confirmationDialog("Delete this saved loop?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                if let pendingDelete {
                    Button("Delete", role: .destructive) {
                        app.db.deleteLoopRegion(id: pendingDelete.id)
                        reloadSaved()
                        showHint(String(localized: "Loop deleted"))
                    }
                }
                Button("Cancel", role: .cancel) {}
            }
            .task {
                guard !didLoad else { return }
                didLoad = true
                loadInitialState()
                await loadWaveform()
                reloadSaved()
            }
            .onDisappear {
                hintTask?.cancel()
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(track?.title ?? String(localized: "Nothing playing"))
                .font(.system(.title3, design: .rounded, weight: .bold))
                .lineLimit(1)
            Text(track?.artistDisplay ?? "")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            HStack(spacing: 10) {
                Text("A \(aValue.mmssPrecise)")
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundStyle(Color.wbAmber)
                Text("B \(bValue.mmssPrecise)")
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundStyle(Color.wbSuccess)
                Spacer()
                if player.isLooping {
                    Label("Looping", systemImage: "repeat")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.wbAmber)
                }
                if let hint {
                    Text(hint)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.top, 2)
        }
    }

    private var waveformSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if isLoadingWaveform && peaks.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Reading waveform...")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 140)
                .wbCard()
            } else {
                WaveformEditorView(peaks: peaks, duration: duration, a: aValue, b: bValue, onDragChanged: { newA, newB in
                    aValue = newA
                    bValue = newB
                }, onDragEnded: {
                    commitLoop()
                })
                .frame(height: 150)
                .padding(12)
                .wbCard()
                .accessibilityLabel("Waveform editor. A at \(aValue.mmssPrecise), B at \(bValue.mmssPrecise).")
                Text("Drag the A and B markers to trim your loop. Tap outside to preview.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var nudgeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Fine tune")
                    .font(.headline)
                Spacer()
                Picker("Step", selection: $step) {
                    Text("0.05s").tag(0.05)
                    Text("0.1s").tag(0.1)
                    Text("0.5s").tag(0.5)
                }
                .pickerStyle(.segmented)
                .frame(width: 190)
            }
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Point A")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        nudgeButton("−") { adjustA(by: -step) }
                        Text(aValue.mmssPrecise)
                            .font(.subheadline.monospacedDigit().weight(.semibold))
                            .frame(minWidth: 76)
                        nudgeButton("+") { adjustA(by: step) }
                    }
                }
                Spacer(minLength: 4)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Point B")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        nudgeButton("−") { adjustB(by: -step) }
                        Text(bValue.mmssPrecise)
                            .font(.subheadline.monospacedDigit().weight(.semibold))
                            .frame(minWidth: 76)
                        nudgeButton("+") { adjustB(by: step) }
                    }
                }
            }
            HStack(spacing: 10) {
                Button {
                    snapA()
                } label: {
                    Label("Snap A to Pause", systemImage: "scissors")
                        .font(.footnote.weight(.semibold))
                }
                .buttonStyle(WBSecondaryButtonStyle())
                Button {
                    snapB()
                } label: {
                    Label("Snap B to Pause", systemImage: "scissors")
                        .font(.footnote.weight(.semibold))
                }
                .buttonStyle(WBSecondaryButtonStyle())
            }
        }
        .wbCard()
    }

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Loop behavior")
                .font(.headline)
            HStack {
                Text("Repeat count")
                    .font(.subheadline)
                Spacer()
                HStack(spacing: 8) {
                    countChip(0, label: "∞")
                    countChip(3, label: "3")
                    countChip(5, label: "5")
                    countChip(10, label: "10")
                }
            }
            Stepper(value: $loopCount, in: 0...99) {
                Text(loopCount == 0 ? String(localized: "Infinite loops") : String(localized: "Loops: \(loopCount)"))
                    .font(.subheadline)
            }
            .onChange(of: loopCount) { _, newValue in
                player.setLoopSettings(count: newValue, gap: gap)
            }
            HStack {
                Text("Rehearsal gap")
                    .font(.subheadline)
                Spacer()
                Picker("Gap", selection: $gap) {
                    Text("Off").tag(0.0)
                    Text("0.5s").tag(0.5)
                    Text("1s").tag(1.0)
                    Text("2s").tag(2.0)
                    Text("3s").tag(3.0)
                    Text("5s").tag(5.0)
                }
                .pickerStyle(.menu)
                .onChange(of: gap) { _, newValue in
                    player.setLoopSettings(count: loopCount, gap: newValue)
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Speed")
                        .font(.subheadline)
                    Spacer()
                    Text(String(format: "%.2fx", studioRate))
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(Color.wbAmber)
                }
                Slider(value: $studioRate, in: 0.5...2.0, step: 0.05)
                    .tint(Color.wbAmber)
                    .onChange(of: studioRate) { _, newValue in
                        player.setRateFromStudio(Float(newValue))
                    }
                Text("Pitch stays natural. Speed changes apply to normal playback too.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .wbCard()
    }

    private var saveSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Save this loop")
                    .font(.headline)
                Spacer()
                Text(purchase.isPro ? String(localized: "Unlimited") : String(localized: "\(savedLoops.count) of 3 free"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 10) {
                TextField("Label, e.g. Chorus or Sentence 3", text: $newLabel)
                    .textFieldStyle(.roundedBorder)
                Button {
                    saveCurrentLoop()
                } label: {
                    Text("Save Loop")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.wbAmber)
            }
            HStack(spacing: 10) {
                Button {
                    commitLoop()
                    showHint(String(localized: "Loop applied"))
                } label: {
                    Label("Apply Loop", systemImage: "repeat")
                }
                .buttonStyle(WBPrimaryButtonStyle())
                Button(role: .destructive) {
                    player.clearLoop()
                    showHint(String(localized: "Loop cleared"))
                } label: {
                    Label("Clear", systemImage: "xmark")
                }
                .buttonStyle(WBSecondaryButtonStyle())
            }
        }
        .wbCard()
    }

    private var savedLoopsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Saved loops")
                .font(.headline)
            if savedLoops.isEmpty {
                Text("No saved loops yet for this track.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(savedLoops) { region in
                    HStack(spacing: 10) {
                        Button {
                            loadLoop(region)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "repeat.circle.fill")
                                    .font(.title3)
                                    .foregroundStyle(Color.wbAmber)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(region.label.isEmpty ? String(localized: "Saved loop") : region.label)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Text("\(region.startSec.mmssPrecise) – \(region.endSec.mmssPrecise) · \(region.loopCount == 0 ? "∞" : "\(region.loopCount)x") · \(String(format: "%.2fx", region.rate))")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "play.fill")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        Button {
                            pendingDelete = region
                            showDeleteConfirm = true
                        } label: {
                            Image(systemName: "trash")
                                .font(.subheadline)
                                .foregroundStyle(Color.wbError)
                                .frame(width: 36, height: 40)
                        }
                        .accessibilityLabel("Delete saved loop")
                    }
                    .padding(.vertical, 6)
                    Divider()
                }
            }
        }
        .wbCard()
    }

    private var segmentSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Find phrases")
                    .font(.headline)
                Spacer()
                Button {
                    findSegments()
                } label: {
                    Label("Scan for pauses", systemImage: "waveform.badge.magnifyingglass")
                        .font(.footnote.weight(.semibold))
                }
                .disabled(peaks.isEmpty)
            }
            if segments.isEmpty {
                Text("Scan for quiet gaps to split the track into sentences you can loop.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], spacing: 8) {
                    ForEach(Array(segments.enumerated()), id: \.offset) { index, seg in
                        Button {
                            aValue = seg.start
                            bValue = min(duration, max(seg.start + minLoopLength, seg.end))
                            commitLoop()
                            showHint(String(localized: "Phrase \(index + 1) loaded"))
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Phrase \(index + 1)")
                                    .font(.caption.weight(.bold))
                                Text("\(seg.start.mmss) – \(seg.end.mmss)")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                            .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .wbCard()
    }

    private var trainerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Loop Trainer", systemImage: "figure.run")
                    .font(.headline)
                if !purchase.isPro {
                    Text("PRO")
                        .font(.caption2.weight(.black))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.wbAmber, in: Capsule())
                }
                Spacer()
                Toggle("", isOn: Binding(get: { trainerEnabled && purchase.isPro }, set: { newValue in
                    if !purchase.isPro {
                        app.requestPro(reason: String(localized: "Loop Trainer is a Pro feature"))
                        return
                    }
                    trainerEnabled = newValue
                    player.setTrainer(enabled: newValue, target: Float(trainerTarget), every: trainerEvery)
                }))
                .labelsHidden()
                .tint(Color.wbAmber)
                .accessibilityLabel("Loop Trainer")
            }
            if purchase.isPro {
                HStack {
                    Text("Speed up by 0.05x every")
                        .font(.subheadline)
                    Spacer()
                    Stepper("\(trainerEvery) loops", value: $trainerEvery, in: 1...10)
                        .font(.subheadline)
                        .onChange(of: trainerEvery) { _, newValue in
                            player.setTrainer(enabled: trainerEnabled, target: Float(trainerTarget), every: newValue)
                        }
                }
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Target speed")
                            .font(.subheadline)
                        Spacer()
                        Text(String(format: "%.2fx", trainerTarget))
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(Color.wbAmber)
                    }
                    Slider(value: $trainerTarget, in: 0.75...1.5, step: 0.05)
                        .tint(Color.wbAmber)
                        .onChange(of: trainerTarget) { _, newValue in
                            player.setTrainer(enabled: trainerEnabled, target: Float(newValue), every: trainerEvery)
                        }
                }
                Text("Each stage of loops nudges the speed up until you reach your target.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("Start slow and speed up automatically on each loop. Included with WheelBeat Pro.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .wbCard()
    }

    private func nudgeButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.headline.weight(.bold))
                .frame(width: 36, height: 36)
                .background(Color(.tertiarySystemBackground), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title == "−" ? "Decrease" : "Increase")
    }

    private func countChip(_ value: Int, label: String) -> some View {
        Button {
            loopCount = value
            player.setLoopSettings(count: value, gap: gap)
        } label: {
            Text(label)
                .font(.caption.weight(.bold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .foregroundStyle(loopCount == value ? Color.white : Color.primary)
                .background(loopCount == value ? Color.wbAmber : Color(.tertiarySystemBackground), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(label) repeats")
    }

    private func loadInitialState() {
        let region = player.currentLoopRegion
        let start = region?.a ?? player.pendingATime ?? min(player.position, max(0, duration - minLoopLength))
        let end = region?.b ?? min(duration, start + 5)
        aValue = min(max(0, start), max(0, duration - minLoopLength))
        bValue = min(max(aValue + minLoopLength, end), duration)
        let settings = player.loopSettings()
        loopCount = settings.count
        gap = settings.gap
        studioRate = Double(player.rate)
        trainerEnabled = player.trainerEnabled
        trainerTarget = Double(player.trainerTargetRate)
        trainerEvery = player.trainerEveryLoops
    }

    private func loadWaveform() async {
        guard let track else { return }
        if let cached = app.fileStore.loadWaveform(hash: track.contentHash), !cached.isEmpty {
            peaks = cached
            return
        }
        isLoadingWaveform = true
        let url = app.fileStore.mediaURL(for: track)
        let hash = track.contentHash
        let computed = await Task.detached(priority: .userInitiated) { WaveformAnalyzer.computePeaks(url: url, bucketCount: 512) }.value
        isLoadingWaveform = false
        peaks = computed
        if !computed.isEmpty, let name = app.fileStore.saveWaveform(peaks: computed, hash: hash) {
            if var fresh = app.db.track(id: track.id) {
                fresh.waveformFileName = name
                try? app.db.updateTrack(fresh)
            }
        }
    }

    private func reloadSaved() {
        guard let track else { return }
        savedLoops = app.db.fetchLoopRegions(trackID: track.id)
    }

    private func commitLoop() {
        guard bValue - aValue >= minLoopLength else {
            showHint(String(localized: "B needs to be after A"))
            WBHaptics.warning()
            return
        }
        if player.updateLoop(a: aValue, b: bValue) {
            player.setLoopSettings(count: loopCount, gap: gap)
            showHint(String(localized: "Loop applied"))
        } else {
            showHint(String(localized: "B needs to be after A"))
        }
    }

    private func adjustA(by delta: Double) {
        aValue = min(max(0, aValue + delta), bValue - minLoopLength)
        commitLoop()
    }

    private func adjustB(by delta: Double) {
        bValue = min(max(aValue + minLoopLength, bValue + delta), duration)
        commitLoop()
    }

    private func snapA() {
        guard !peaks.isEmpty else { return }
        let snapped = WaveformAnalyzer.snapToPause(peaks: peaks, near: aValue, duration: duration, forward: true)
        aValue = min(max(0, snapped), bValue - minLoopLength)
        commitLoop()
        WBHaptics.selection()
    }

    private func snapB() {
        guard !peaks.isEmpty else { return }
        let snapped = WaveformAnalyzer.snapToPause(peaks: peaks, near: bValue, duration: duration, forward: false)
        bValue = min(max(aValue + minLoopLength, snapped), duration)
        commitLoop()
        WBHaptics.selection()
    }

    private func saveCurrentLoop() {
        guard let track else { return }
        guard bValue - aValue >= minLoopLength else {
            showHint(String(localized: "B needs to be after A"))
            return
        }
        if !purchase.isPro && savedLoops.count >= 3 {
            app.requestPro(reason: String(localized: "Save unlimited loops with WheelBeat Pro"))
            return
        }
        let label = newLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalLabel = label.isEmpty ? String(localized: "Loop \(savedLoops.count + 1)") : label
        let record = LoopRegionRecord(trackID: track.id, label: finalLabel, startSec: aValue, endSec: bValue, loopCount: loopCount, gapSec: gap, rate: Double(player.rate), colorHex: "#FF6A1A", sortOrder: savedLoops.count)
        try? app.db.insertLoopRegion(record)
        newLabel = ""
        reloadSaved()
        WBHaptics.success()
        showHint(String(localized: "Loop saved"))
    }

    private func loadLoop(_ region: LoopRegionRecord) {
        aValue = region.startSec
        bValue = region.endSec
        loopCount = region.loopCount
        gap = region.gapSec
        studioRate = region.rate
        player.setRateFromStudio(Float(region.rate))
        player.updateLoop(a: region.startSec, b: region.endSec)
        player.setLoopSettings(count: region.loopCount, gap: region.gapSec)
        showHint(String(localized: "Loaded \(region.label.isEmpty ? "saved loop" : region.label)"))
    }

    private func findSegments() {
        guard !peaks.isEmpty else { return }
        segments = WaveformAnalyzer.autoSegments(peaks: peaks, duration: duration)
        if segments.isEmpty {
            showHint(String(localized: "No clear pauses found"))
        } else {
            WBHaptics.selection()
        }
    }

    private func showHint(_ text: String) {
        hintTask?.cancel()
        hint = text
        hintTask = Task {
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run { self.hint = nil }
        }
    }
}

struct WaveformEditorView: View {
    let peaks: [Float]
    let duration: Double
    let a: Double
    let b: Double
    var onDragChanged: (Double, Double) -> Void
    var onDragEnded: () -> Void

    @State private var activeHandle: Int? = nil
    @State private var dragStartA: Double = 0
    @State private var dragStartB: Double = 0

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height
            ZStack(alignment: .leading) {
                Canvas { context, size in
                    let count = max(peaks.count, 1)
                    let barWidth = max(1.5, size.width / CGFloat(count) * 0.7)
                    let stepX = size.width / CGFloat(count)
                    let midY = size.height / 2
                    for (index, peak) in peaks.enumerated() {
                        let x = CGFloat(index) * stepX
                        let value = CGFloat(max(0.04, peak))
                        let barHeight = max(2, value * (size.height - 8))
                        let rect = CGRect(x: x, y: midY - barHeight / 2, width: barWidth, height: barHeight)
                        let time = Double(index) / Double(count) * duration
                        let inRegion = time >= a && time <= b
                        let color = inRegion ? Color.wbAmber : Color(.secondaryLabel).opacity(0.45)
                        context.fill(Path(roundedRect: rect, cornerRadius: 1.5), with: .color(color))
                    }
                    if peaks.isEmpty {
                        let rect = CGRect(x: 0, y: midY - 1, width: size.width, height: 2)
                        context.fill(Path(rect), with: .color(Color(.separator)))
                    }
                }
                let ax = xPosition(for: a, width: width)
                let bx = xPosition(for: b, width: width)
                if duration > 0 {
                    Rectangle()
                        .fill(Color.wbAmber.opacity(0.12))
                        .frame(width: max(0, bx - ax), height: height)
                        .offset(x: ax)
                }
                handleMark(color: Color.wbAmber, label: "A", x: ax, width: width, height: height)
                handleMark(color: Color.wbSuccess, label: "B", x: bx, width: width, height: height)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard duration > 0 else { return }
                        if activeHandle == nil {
                            let ax = xPosition(for: a, width: width)
                            let bx = xPosition(for: b, width: width)
                            activeHandle = abs(value.startLocation.x - ax) <= abs(value.startLocation.x - bx) ? 0 : 1
                            dragStartA = a
                            dragStartB = b
                        }
                        let time = max(0, min(duration, Double(value.location.x / max(width, 1)) * duration))
                        if activeHandle == 0 {
                            let newA = min(max(0, time), b - 0.2)
                            onDragChanged(newA, b)
                        } else {
                            let newB = min(max(a + 0.2, time), duration)
                            onDragChanged(a, newB)
                        }
                    }
                    .onEnded { _ in
                        activeHandle = nil
                        onDragEnded()
                    }
            )
        }
    }

    private func xPosition(for time: Double, width: CGFloat) -> CGFloat {
        guard duration > 0 else { return 0 }
        return CGFloat(min(max(time / duration, 0), 1)) * width
    }

    private func handleMark(color: Color, label: String, x: CGFloat, width: CGFloat, height: CGFloat) -> some View {
        ZStack(alignment: .top) {
            Rectangle()
                .fill(color)
                .frame(width: 2.5, height: height)
            Text(label)
                .font(.caption2.weight(.black))
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(color, in: Circle())
                .offset(y: -6)
        }
        .frame(height: height + 10, alignment: .top)
        .offset(x: min(max(x - 10, -10), width - 10))
    }
}
