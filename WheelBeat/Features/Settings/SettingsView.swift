import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var app: AppModel
    @EnvironmentObject private var player: PlayerController
    @StateObject private var purchase = PurchaseManager.shared
    @AppStorage("wb.wheelSensitivity") private var wheelSensitivity = 1.0
    @AppStorage("wb.hapticsEnabled") private var hapticsEnabled = true
    @State private var showClearHistoryConfirm = false
    @State private var showClearSuccess = false

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "Version \(version) (\(build))"
    }

    private var storageText: String {
        let bytes = app.fileStore.storageUsageBytes()
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    var body: some View {
        NavigationStack {
            List {
                subscriptionSection
                aiSection
                playbackSection
                appearanceSection
                librarySection
                supportSection
                aboutSection
            }
            .navigationTitle("Settings")
            .confirmationDialog("Clear AI history?", isPresented: $showClearHistoryConfirm, titleVisibility: .visible) {
                Button("Clear History", role: .destructive) {
                    app.clearAIHistory()
                    showClearSuccess = true
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes saved AI suggestions and their undo history. Your music is untouched.")
            }
            .alert("AI history cleared", isPresented: $showClearSuccess) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Your library is unchanged.")
            }
        }
    }

    private var subscriptionSection: some View {
        Section {
            if purchase.isPro {
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(Color.wbSuccess)
                        .font(.title3)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("WheelBeat Pro Active")
                            .font(.subheadline.weight(.semibold))
                        Text("AI Library Doctor, CD scanning, and unlimited loops.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Link(destination: WBConstants.manageSubscriptionsURL) {
                    Label("Manage Subscription", systemImage: "creditcard")
                }
                Button {
                    Task { await purchase.restore() }
                } label: {
                    Label("Restore Purchases", systemImage: "arrow.clockwise")
                }
            } else {
                Button {
                    app.requestPro(reason: String(localized: "Unlock AI Library Doctor and advanced loops"))
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "sparkles")
                            .foregroundStyle(Color.wbAmber)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Upgrade to WheelBeat Pro")
                                .font(.subheadline.weight(.semibold))
                            Text("7 days free, then $14.99/year or $2.99/month")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Button {
                    Task { await purchase.restore() }
                } label: {
                    Label("Restore Purchases", systemImage: "arrow.clockwise")
                }
                if let message = purchase.statusMessage {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Subscription")
        } footer: {
            Text("Free core features stay free forever. Pro only adds AI and advanced loop tools.")
        }
    }

    private var aiSection: some View {
        Section {
            NavigationLink {
                BYOSettingsView()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "brain.head.profile")
                        .foregroundStyle(Color.wbAmber)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("AI Engine")
                            .font(.subheadline.weight(.semibold))
                        Text(aiStatusText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            HStack {
                Image(systemName: "cpu")
                    .foregroundStyle(Color.wbAmber)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Apple Intelligence on-device")
                        .font(.subheadline.weight(.semibold))
                    Text(AppleAIService.shared.availabilityDescription)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Button(role: .destructive) {
                showClearHistoryConfirm = true
            } label: {
                Label("Clear AI History", systemImage: "trash")
            }
        } header: {
            Text("AI")
        } footer: {
            Text("Your audio never leaves your iPhone. AI only sees tags and cover photos you approve.")
        }
    }

    private var aiStatusText: String {
        if BYOStore.shared.isConfigured {
            return "Using your own key: \(BYOStore.shared.config.provider.displayName)"
        }
        if purchase.isPro {
            return "Included AI active (GLM-5.3-Flash when needed)"
        }
        return "Free on-device AI, or bring your own key"
    }

    private var playbackSection: some View {
        Section {
            Toggle(isOn: $player.shuffleEnabled) {
                Label("Shuffle", systemImage: "shuffle")
            }
            .tint(Color.wbAmber)
            Button {
                player.cycleRepeatMode()
            } label: {
                HStack {
                    Label("Repeat", systemImage: "repeat")
                    Spacer()
                    Text(repeatText)
                        .foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label("Wheel sensitivity", systemImage: "dial.high")
                    Spacer()
                    Text(String(format: "%.1f", wheelSensitivity))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Slider(value: $wheelSensitivity, in: 0.6...1.6, step: 0.1)
                    .tint(Color.wbAmber)
            }
            Toggle(isOn: $hapticsEnabled) {
                Label("Haptics", systemImage: "hand.tap")
            }
            .tint(Color.wbAmber)
        } header: {
            Text("Playback")
        } footer: {
            Text("Shuffle and repeat are also available from the Equalizer & Speed sheet.")
        }
    }

    private var repeatText: String {
        switch player.repeatMode {
        case .off: return String(localized: "Off")
        case .all: return String(localized: "All")
        case .one: return String(localized: "One")
        }
    }

    private var appearanceSection: some View {
        Section {
            Picker(selection: Binding(get: { app.selectedSkin }, set: { app.selectSkin($0) })) {
                ForEach(SkinID.allCases) { skin in
                    Text(LocalizedStringKey(skin.displayName)).tag(skin)
                }
            } label: {
                Label("Default skin", systemImage: "paintpalette")
            }
            .pickerStyle(.navigationLink)
        } header: {
            Text("Appearance")
        } footer: {
            Text("Swipe left or right on Now Playing to cycle skins, or tap the skin name at the top.")
        }
    }

    private var librarySection: some View {
        Section {
            HStack {
                Label("Library storage", systemImage: "internaldrive")
                Spacer()
                Text(storageText)
                    .foregroundStyle(.secondary)
            }
            HStack {
                Label("Tracks", systemImage: "music.note")
                Spacer()
                Text("\(app.tracks.count)")
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Library")
        } footer: {
            Text("Imported files are copied into WheelBeat and your originals are never modified. Deleting a track moves it to Recently Deleted for 30 days.")
        }
    }

    private var supportSection: some View {
        Section {
            NavigationLink {
                ContactSupportView()
            } label: {
                Label("Contact Support", systemImage: "envelope")
            }
            Link(destination: WBConstants.supportURL) {
                Label("Support Page", systemImage: "questionmark.circle")
            }
            Link(destination: WBConstants.privacyURL) {
                Label("Privacy Policy", systemImage: "hand.raised")
            }
            Link(destination: WBConstants.termsURL) {
                Label("Terms of Use", systemImage: "doc.text")
            }
            NavigationLink {
                LicensesView()
            } label: {
                Label("Licenses", systemImage: "doc.on.doc")
            }
        } header: {
            Text("Support & Legal")
        }
    }

    private var aboutSection: some View {
        Section {
            HStack {
                Label("Version", systemImage: "info.circle")
                Spacer()
                Text(appVersion)
                    .foregroundStyle(.secondary)
            }
            HStack {
                Label("Made for music lovers", systemImage: "heart")
                Spacer()
                Text("WheelBeat")
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("About")
        } footer: {
            Text("Own your music. Feel the wheel.")
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 4)
        }
    }
}

struct BYOSettingsView: View {
    @StateObject private var purchase = PurchaseManager.shared
    @AppStorage("wb.byoEnabled") private var byoEnabled = false
    @State private var provider: BYOProviderKind = BYOStore.shared.config.provider
    @State private var baseURL: String = BYOStore.shared.config.baseURL
    @State private var model: String = BYOStore.shared.config.model
    @State private var supportsJSONMode: Bool = BYOStore.shared.config.supportsJSONMode
    @State private var apiKeyInput = ""
    @State private var hasSavedKey = BYOStore.shared.apiKey != nil
    @State private var testStatus: String?
    @State private var testSucceeded = false
    @State private var isTesting = false

    var body: some View {
        Form {
            Section {
                Toggle("Use my own AI provider", isOn: $byoEnabled)
                    .tint(Color.wbAmber)
                Picker("Provider", selection: $provider) {
                    ForEach(BYOProviderKind.allCases) { kind in
                        Text(kind.displayName).tag(kind)
                    }
                }
                .onChange(of: provider) { _, newValue in
                    baseURL = newValue.defaultBaseURL
                    model = newValue.defaultModel
                    testStatus = nil
                }
                TextField("Base URL", text: $baseURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                VStack(alignment: .leading, spacing: 8) {
                    TextField("Model", text: $model)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if !provider.suggestedModels.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(provider.suggestedModels, id: \.self) { suggestion in
                                    Button(suggestion) {
                                        model = suggestion
                                    }
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Color.wbAmber.opacity(0.12), in: Capsule())
                                }
                            }
                        }
                    }
                }
                Toggle("Supports JSON mode", isOn: $supportsJSONMode)
                    .tint(Color.wbAmber)
            } header: {
                Text("Provider")
            } footer: {
                Text("Model names are editable. Presets are just suggestions.")
            }
            Section {
                SecureField(hasSavedKey ? "Key saved in Keychain (enter to replace)" : "Paste your API key", text: $apiKeyInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button {
                    saveKey()
                } label: {
                    Label(hasSavedKey ? "Update Key" : "Save Key", systemImage: "key.fill")
                }
                .disabled(apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Button {
                    testConnection()
                } label: {
                    HStack(spacing: 8) {
                        if isTesting { ProgressView() }
                        Label("Test Connection", systemImage: "antenna.radiowaves.left.and.right")
                    }
                }
                .disabled(isTesting || !hasSavedKey)
                Button(role: .destructive) {
                    BYOStore.shared.clearKey()
                    hasSavedKey = false
                    apiKeyInput = ""
                    byoEnabled = false
                    testStatus = String(localized: "Key cleared.")
                    testSucceeded = false
                } label: {
                    Label("Clear Key", systemImage: "trash")
                }
                .disabled(!hasSavedKey)
                if let testStatus {
                    Label(testStatus, systemImage: testSucceeded ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(testSucceeded ? Color.wbSuccess : Color.wbError)
                }
            } header: {
                Text("API Key")
            } footer: {
                Text("Your key is stored only in this device's Keychain. Requests go directly to your provider, never through WheelBeat servers. The key is never logged or synced.")
            }
            Section {
                Button {
                    saveConfig()
                    testStatus = String(localized: "Settings saved.")
                    testSucceeded = true
                } label: {
                    Label("Save Settings", systemImage: "checkmark.circle.fill")
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.wbAmber)
            } footer: {
                Text("Bring Your Own Key is included with WheelBeat Pro. When enabled, AI requests use your provider instead of WheelBeat's cloud AI.")
            }
        }
        .navigationTitle("AI Engine")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            byoEnabled = BYOStore.shared.config.enabled
            hasSavedKey = BYOStore.shared.apiKey != nil
        }
        .onDisappear {
            saveConfig()
        }
    }

    private func saveKey() {
        let trimmed = apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        BYOStore.shared.apiKey = trimmed
        apiKeyInput = ""
        hasSavedKey = true
        testStatus = String(localized: "Key saved in Keychain.")
        testSucceeded = true
        saveConfig()
    }

    private func saveConfig() {
        var config = BYOStore.shared.config
        config.provider = provider
        config.baseURL = (baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? provider.defaultBaseURL : baseURL.trimmingCharacters(in: .whitespacesAndNewlines))
        config.model = (model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? provider.defaultModel : model.trimmingCharacters(in: .whitespacesAndNewlines))
        config.supportsJSONMode = supportsJSONMode
        config.enabled = byoEnabled && BYOStore.shared.apiKey != nil
        BYOStore.shared.config = config
    }

    private func testConnection() {
        saveConfig()
        guard let key = BYOStore.shared.apiKey else {
            testStatus = String(localized: "Save your API key first.")
            testSucceeded = false
            return
        }
        let config = BYOStore.shared.config
        isTesting = true
        testStatus = nil
        Task { @MainActor in
            defer { isTesting = false }
            do {
                _ = try await BYOClient.testConnection(config: config, apiKey: key)
                testStatus = String(localized: "Connected! Your model replied.")
                testSucceeded = true
                WBHaptics.success()
            } catch {
                testStatus = error.localizedDescription
                testSucceeded = false
                WBHaptics.warning()
            }
        }
    }
}

struct LicensesView: View {
    var body: some View {
        List {
            Section("Built with Apple frameworks") {
                Text("AVFoundation, MediaPlayer, StoreKit 2, WidgetKit, ActivityKit, CoreHaptics, Vision, CryptoKit, SwiftUI.")
                    .font(.subheadline)
            }
            Section("Original assets") {
                Text("All 12 player skins, the WheelBeat icon, and the three demo tracks are original creations made for this app.")
                    .font(.subheadline)
                Text("No Apple, Sony, or Winamp logos, skins, fonts, or audio samples are used.")
                    .font(.subheadline)
            }
            Section("Third-party components") {
                Text("WheelBeat uses no third-party SDKs, analytics, or advertising frameworks. Your library stays on your iPhone.")
                    .font(.subheadline)
            }
        }
        .navigationTitle("Licenses")
        .navigationBarTitleDisplayMode(.inline)
    }
}
