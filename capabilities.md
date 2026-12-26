# Capabilities Configuration

## Analysis
Based on operation guide + us.md analysis:
- Background audio playback (`UIBackgroundModes: audio`) — guide §4.7/§8.5/§8.11, lock-screen and background A-B looping.
- File sharing / document types (`UIFileSharingEnabled`, `LSSupportsOpeningDocumentsInPlace`, `CFBundleDocumentTypes`) — user audio files via Files app / share sheet.
- Photo Library + Camera usage strings (`NSPhotoLibraryUsageDescription`, `NSCameraUsageDescription`) — CD back cover scanning.
- In-App Purchase (StoreKit 2 auto-renewable subscription) — configured in PHASE 3 (pricing) and PHASE 4+5 (StoreKit code; capability needs no entitlement key).
- Live Activities + Widget extension (`NSSupportsLiveActivities`, WidgetKit extension target `WheelBeatWidgets`, App Group `group.com.zzoutuo.WheelBeat`).
- Privacy manifest (`PrivacyInfo.xcprivacy`) in both App and Widget extension targets.
- No iCloud/CloudKit, no Apple Watch, no Push Notifications, no HealthKit, no Location for v1.

## Auto-Configured Capabilities
| Capability | Status | Method |
|------------|--------|--------|
| Background audio | ✅ Configured | Info.plist `UIBackgroundModes: [audio]` via xcodegen `info.properties` |
| File sharing & document types | ✅ Configured | Info.plist `UIFileSharingEnabled`, `LSSupportsOpeningDocumentsInPlace`, `CFBundleDocumentTypes` |
| Photo Library & Camera usage strings | ✅ Configured | Info.plist `NSPhotoLibraryUsageDescription`, `NSCameraUsageDescription` |
| Export compliance | ✅ Configured | Info.plist `ITSAppUsesNonExemptEncryption: false` |
| Live Activities | ✅ Configured | Info.plist `NSSupportsLiveActivities: true`, `NSSupportsLiveActivitiesFrequentUpdates: true` |
| WidgetKit extension target | ✅ Configured | xcodegen target `WheelBeatWidgets` (app-extension, NSExtensionPointIdentifier `com.apple.widgetkit-extension`), embedded in app |
| App Group (app + widget) | ✅ Configured (code/entitlements) | `com.apple.security.application-groups = group.com.zzoutuo.WheelBeat` in both target entitlements |
| Privacy manifest | ✅ Configured | `WheelBeat/Resources/PrivacyInfo.xcprivacy` (UserDefaults CA92.1, FileTimestamp C617.1, DiskSpace E174.1; no tracking) + `WheelBeatWidgets/PrivacyInfo.xcprivacy` (UserDefaults CA92.1) |
| Signing team | ✅ Configured | Project-level `DEVELOPMENT_TEAM = JP4TN5PTS3`, CODE_SIGN_STYLE Automatic |

## Manual Configuration Required
| Capability | Status | Steps |
|------------|--------|-------|
| App Group portal registration / device signing | ⏳ Deferred | Xcode device build currently reports provisioning profile lacks `App Groups` capability for the new App Group. After generating, sign into Xcode with the Apple ID and run once: `xcodebuild -project WheelBeat.xcodeproj -scheme WheelBeat -destination 'generic/platform=iOS' -allowProvisioningUpdates build` — Xcode auto-registers the App Group on the developer portal and regenerates profiles. Simulator builds and all app functionality are unaffected (App Group used only by Widget/Live Activity sharing with graceful fallback). |
| StoreKit products in App Store Connect | ⏳ Pending | Create auto-renewable subscriptions `com.zzoutuo.WheelBeat.pro.monthly` ($2.99/mo, 7-day trial) and `com.zzoutuo.WheelBeat.pro.annual` ($14.99/yr, 7-day trial) in App Store Connect (see price.md). Local testing uses the bundled StoreKit configuration. |
| GLM Worker appId registration | ⏳ Pending | Handled automatically in PHASE 4+5 via `glm-api-config` skill (appId `wheelbeat`, bundle ID `com.zzoutuo.WheelBeat`). |
| Feedback backend | ✅ Ready | Uses `${FEEDBACK_BACKEND_URL}` = `https://msg.calcs.top` from skill `.env` (custom domain, reachable in CN). |

## No Configuration Needed
- iCloud / CloudKit (not in v1 scope; guide marks iCloud sync as optional future Pro enhancement)
- Apple Watch
- Push Notifications
- HealthKit
- Location Services
- Siri
- Private Cloud Compute managed entitlement (requires Apple approval; code uses runtime availability checks and falls back to GLM/BYO/local)

## Verification
- Build succeeded after configuration: ✅ (`xcodebuild ... -destination 'platform=iOS Simulator,id=197C3FE9-9D72-487D-B117-D0CCB73DEAF4' build` → `** BUILD SUCCEEDED **`, EXIT=0)
- All entitlements correct: ✅ (project-level team; App Group in `WheelBeat/WheelBeat.entitlements` and `WheelBeatWidgets/WheelBeatWidgets.entitlements`)
- Signing verification (generic/platform=iOS): ⏳ DEFERRED — provisioning profile does not yet include the new App Group capability; not a code issue. User logs into Xcode and runs `xcodebuild -project WheelBeat.xcodeproj -scheme WheelBeat -destination 'generic/platform=iOS' -allowProvisioningUpdates build` once to auto-register.
- DEVELOPMENT_TEAM: `JP4TN5PTS3` baked at project level (inherited by WheelBeat and WheelBeatWidgets)
- PrivacyInfo.xcprivacy: App (`WheelBeat/Resources/PrivacyInfo.xcprivacy`) + Widgets (`WheelBeatWidgets/PrivacyInfo.xcprivacy`)
- Xcodegen: `project.yml` is the single source of truth; `xcodegen generate` used, project generated at `/Volumes/ORICO-APFS/app/APP/IOS-APP/2026/202612/WheelBeat/WheelBeat.xcodeproj`
