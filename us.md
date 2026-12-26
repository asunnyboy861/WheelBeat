# WheelBeat — iOS Development Guide

## Executive Summary

WheelBeat is a local-first classic MP3 player for the US App Store. It turns an iPhone into a beloved early-2000s portable music player — with a real click-wheel feel, the user's own audio files, and a studio-grade A-B Loop Studio — while layered with a modern, AI-assisted library repair workflow ("AI Library Doctor") that fixes messy music libraries.

- **Tagline**: Own your music. Feel the wheel.
- **App Store Name**: `WheelBeat`
- **Subtitle**: `Classic MP3 Player & A-B Loop`
- **Bundle ID**: `com.zzoutuo.WheelBeat` (skill preset `${BUNDLE_PREFIX}WheelBeat` overrides the guide placeholder `com.<TEAM>.wheelbeat`)
- **Minimum iOS**: `17.0` deployment target; iOS 26+ APIs (Apple Intelligence / Foundation Models) are progressively enabled with `#available`
- **Category**: Music (primary) / Utilities
- **Target Market**: United States, English-first, localized into major languages (String Catalog)
- **Monetization**: Free download + Pro auto-renewable subscription ($2.99/month, $14.99/year, 7-day free trial). No lifetime purchase, no credits, no ads, no account.
- **Differentiators**:
  1. Free forever core: playback, batch import, 12 original retro skins, full A-B Loop Studio, EQ, speed/pitch, playlists, widgets, lock screen/background audio, no ads, no account.
  2. A-B Loop Studio as a first-class citizen of a classic player (seamless engine-level looping, waveform editing, 0.05s nudge, Snap to Pause, loop counts, rehearsal gap, Loop Trainer, loop chains, Live Activity).
  3. AI Library Doctor: deterministic local cleanup first, then hybrid AI (Apple on-device → Apple PCC → GLM-5.3-Flash via Cloudflare Worker → BYO multi-model) for batch metadata repair, CD back cover scanning, duplicate detective, smart playlists. AI only suggests; every change is previewed, confirmed, and undoable. Audio is never uploaded.
  4. Honest pricing: Pro only sells ongoing AI value and advanced workflows; basic playback is never held hostage.

## Competitive Analysis

| App | Strengths | Weaknesses | Our Advantage |
|-----|-----------|------------|---------------|
| PodTunes (4.89/304, free + ~$9.99 one-time) | 5 classic player skins, Cover Flow, widgets, strong details | No EQ/gapless/speed; weak local playlist import; no A-B; no AI | Free core includes 12 skins + A-B + EQ + speed; Pro adds AI repair |
| SepiaPod (4.72/216, free) | Free, no ads, great touch feel, TikTok traction | No playlists for local folders, no search/EQ, auto-next/lock-screen bugs, no A-B, no AI | Reliable queue/background playback, search/index, EQ, A-B, AI Library Doctor |
| UltraPod (4.80/120, free + one-time) | 3 sources, retro OS UIs, polished animations | Offline mode previously broken, occasional jank, no A-B, no AI | Local-first reliability; A-B Loop Studio; AI repair |
| Offline Music Player (4.57/62k, free + ads + ~$20) | Mature local player, many formats | Ads/full-screen popups, one-file-at-a-time add, lost artwork, title `.mp3` suffix, poor playlists | Batch import with dedupe/report, no ads, deterministic cleanup, A-B, classic skins |
| AudioRepeater / AudioLooper / Listen Repeat | A-B repeat tools with waveform | Ads/credits, clicks at loop boundary, lock-screen/background bugs, hard import | Seamless AVAudioEngine loop scheduling, background/lock-screen support, classic player + library |
| RetroPod / iRetro | Early demand validation | Bugsgy wheels, crashes, subscription-only, incomplete playback | Working wheel gesture, deterministic playback engine, generous free tier |

## Apple Design Guidelines Compliance

- **HIG — Controls & Feedback**: Large tap targets (≥44pt), A-B capsule ≥56pt, give visual + haptic + optional click sound feedback; all gestures have button equivalents.
- **HIG — Navigation**: Tab bar (Library / Search / AI / Settings), now-playing presented full screen with a consistent top bar; content adapts to iPhone, iPad, landscape, Dynamic Type.
- **HIG — Generative AI**: AI features clearly label their backend (`On-device` / `Private Cloud` / `GLM-5.3-Flash` / `Your key`), require explicit consent before cloud use, are transparent about what is sent, and are always reversible.
- **App Review 4.1 / 5.2 (Copycats / IP)**: All 12 skins are original designs; no Apple/Sony/Winamp logos, fonts, silhouettes, or audio samples; no Apple trademark terms in metadata.
- **App Review 3.1.1 / 3.1.2 (Subscriptions)**: Paywall shows price, period, trial length, auto-renewal disclosure, Restore Purchases, Terms, and Privacy links. No external purchase links. No lifetime purchase. No credits.
- **App Review 5.1.1 / 5.1.2 (Privacy)**: Audio never leaves the device. AI requests contain only tag text / user-selected cover photos (max 1024px, EXIF stripped). PrivacyInfo.xcprivacy declares no tracking and only actually-used Required Reason APIs.
- **App Review 2.1 (Completeness)**: Free core works offline with zero config; AI features degrade gracefully and never show dead-end buttons.

## ⚠️ Feature Inventory (MANDATORY — Every Feature Must Be Listed)

### Primary Features

| # | Feature | User Operation Flow | Data Input | Processing | Data Output | Persistence | Acceptance Criteria |
|---|---------|--------------------|------------|------------|-------------|-------------|---------------------|
| 1 | Onboarding / Empty Library Home | Open app → Empty state "Your pocket is empty." → tap `Add Music` or `Try a Demo` | Tap | Show empty state, primary CTA `Add Music`, secondary `Try a Demo` | Home view / demo playback start | None | No login/tutorial/paywall on first launch; demo plays within 5s |
| 2 | Demo Tracks | Tap `Try a Demo` on empty state | Built-in demo audio (3 original generated tracks bundled at runtime in Resources) | Load bundled audio into media store and play | Now Playing with demo track | Bundled resources / imported as demo tracks | 3 demo tracks play, can A-B loop, appear in library |
| 3 | Batch Import (files/folders/share) | Tap `Add Music` → system file importer (multi-select files or folders) → import progress card → report | Audio URLs (mp3, m4a, aac, alac, flac, wav, aif, aiff, caf, m4b, ogg, opus) | Expand folders (depth ≤8), security-scoped access, iCloud placeholder check, stream copy + SHA-256, dedupe, validate playability/DRM/duration, move to `Media/{hash}.{ext}`, extract metadata/artwork, deterministic cleanup, waveform peaks async, DB transaction | Progress `Adding X of Y`, report `N songs ready`, duplicates skipped, skipped reasons (`Unsupported format`, `DRM protected`, `Corrupt file`, `Not enough space`) | Application Support/WheelBeat/Library.sqlite; Media dir; Artwork dir; Waveforms dir | 100 mixed files import correctly; duplicates skipped; DRM/unsupported/corrupt reported; original files untouched |
| 4 | Deterministic Metadata Cleanup | Automatic during import; also `Instant Local Pass` in AI Library Doctor | File name, embedded tags | Pure-function regex cleaner: strip `.mp3` suffixes, extract track number prefix, split `Artist - Title`, fallback title to filename stem, flag `needsReview` when artist/album missing | `display_title/artist/album/trackNo` written to track record | `track` table (file_* snapshot + display_*) | 20+ messy filenames produce expected output; uncertain fields flagged for review |
| 5 | Library Browsing (Songs/Albums/Artists/Playlists/Folders) | Home tabs/segments → view lists → tap item to play | DB queries | Sort/group by display fields, search, count | Lists, artwork thumbnails, counts | `track`, `playlist`, `playlist_item` | All views populate from DB; empty states clear; 10k tracks scroll at 60fps |
| 6 | Search | Search tab → type query → results across songs/albums/artists/playlists | Search text | SQL LIKE/FTS over display fields | Ranked results; empty hint | DB | Results ≤150ms; empty state `Search your library` |
| 7 | Queue & Playback Engine | Tap any track → Now Playing → play/pause/prev/next/seek/volume | Track ID + media URL | AVAudioEngine + AVAudioPlayerNode + AVAudioUnitTimePitch + 6-band AVAudioUnitEQ; scheduleSegment; queue state machine auto-advance; preload next; resume state | Sound, progress, Now Playing info, lock-screen controls | `playback_state` table; `play_count`,`last_played_at` | Play → sound in ≤300ms; auto-next works; pause/resume/seek/prev/next work; background/lock-screen controls work |
| 8 | Classic Now Playing Skins (12) | Open track → Now Playing → swipe horizontal or open skin drawer → pick skin | `NowPlayingSnapshot`, `PlayerActions` | View-only skins consume snapshot; no own timers/audio state; switching skin does not restart audio | 12 original skins: Silver Classic, Graphite Classic, Sunrise, Cassette Deck, Compact Disc, Pocket Disc, Boombox, Vinyl Table, Receiver, Neon EQ, Split-Flap, Modern Glass | `@AppStorage` selected skin / `UserDefaults` | All 12 skins render, play/pause/prev/next/A-B/Loop Studio/back work in each; switching skin keeps audio position |
| 9 | Click Wheel Gesture | On wheel skins: drag around outer wheel → per-detent scroll; tap center/buttons | Touch angle delta | Angle-based detents (14° × sensitivity), haptic per detent; buttons for menu/prev/play/next/select; accessible alternative | Scrolling menu / volume / track selection | `UserDefaults` wheel sensitivity | Wheel scrolls with haptic detents; sensitivity adjustable 0.6–1.6; VoiceOver adjustable action works |
| 10 | A-B Loop (quick 2-tap) | Now Playing → tap A-B capsule → sets A (button becomes `Set B`) → tap again → sets B, immediately loops A→B seamlessly; tap again or Clear to exit | Current playback time | Frame-accurate A/B from `position`; B-A ≥ 0.2s; `activateLoop` with two pre-queued `scheduleSegment` segments; `.dataConsumed` refills; generation guard; haptic double-click; invalid B warning | Timeline A/B markers, `Looping 0:12.4 – 0:18.9`, seamless audio loop, Live Activity update | In-memory `PlaybackEngine` + `playback_state` loop_json | 2 taps to loop; invalid B rejected with warning; clear resumes from current position; no clicks/gaps |
| 11 | A-B Loop Studio | Tap capsule/waveform icon → Loop Studio → drag A/B cursors, nudge ±0.05s, Snap to Pause, set loop count 1–99/∞, rehearsal gap 0–5s, rate 0.5–2.0x, save region, auto-segment list | Waveform peaks, loop region | Waveform Canvas rendering; nudge with step 0.05/0.1/0.5; local silence detection for Snap to Pause; auto-segment via silence threshold; save loop_region; rebuild loop on A/B change; Loop Trainer (+0.05x per N loops, Pro); Loop chain (Pro) | Waveform editor, saved segments list, loop settings | `loop_region` table | Loop Studio edits rebuild loop seamlessly; saved regions persist across restart; Snap aligns to pauses; 0.5x/1.0x/1.5x/2.0x positions correct |
| 12 | Presets & Playback Modes | Now Playing/Library → shuffle, repeat (off/all/one), speed/pitch sheet, 6-band EQ presets | Taps / slider values | QueueStateMachine shuffle/repeat; `AVAudioUnitTimePitch` rate/pitch; EQ band gains -12…+12 dB; presets (Flat, Rock, Pop, Jazz, Classical, Bass, Vocal) | Active modes reflected in UI | `UserDefaults` + `playback_state` | Shuffle/repeat work; speed 0.5–2.0 keeps pitch; pitch ±12 semitones; EQ applies audibly |
| 13 | Playlists & Favorites | Library → Playlists → New playlist → add tracks; favorite toggle on track rows | Name, track selection | CRUD `playlist`, `playlist_item`; smart playlist kind | Playlist list and detail; favorites list | `playlist` / `playlist_item` | Create, rename, delete, add/remove tracks persist |
| 14 | Sleep Timer | Menu → Sleep Timer → choose 15/30/45/60 min | Duration | Timer pauses playback at expiry | Countdown indicator, auto pause | None (in-memory) | Playback pauses at chosen time |
| 15 | Lock Screen / Now Playing Info / Remote Commands | Play → lock screen / Control Center / headphones | Audio state | `MPNowPlayingInfoCenter` with title/artist/album/duration/elapsed/artwork; `MPRemoteCommandCenter` play/pause/toggle/next/prev/changePosition | Lock-screen controls and metadata | Info.plist `UIBackgroundModes: audio` | Lock-screen shows correct metadata & artwork; controls work; interruption resumes; headphone unplug pauses |
| 16 | AI Consent Sheet | Tap any AI feature (e.g., `Fix with AI`) → consent sheet with transparency | User choice: On-Device Only / Allow Cloud AI (Pro) / Cancel | Present explanation; store consent preference | Proceeds to AI flow or cancels | `UserDefaults` consent flag | Clear explanation: on-device first, only tags/photos, never audio; buttons work |
| 17 | AI Library Doctor (Local + Cloud) | AI Lab → `Fix My Library` → local instant pass → remaining tracks sent by route → preview diffs (Before → After, confidence, source badge) → Apply High Confidence / Review / Cancel → 12s Undo | Track tag inputs (id, fileName, folder, title, artist, album, trackNo, duration, ocr) | Local deterministic pass first; AIRouter selects BYO > Apple on-device > Apple PCC > GLM (Pro) > local; GLM via Worker (appId `wheelbeat`, userId, JWS) with `glm-5.3-flash`, thinking.level, max_tokens 8192, json_object; validate ids/lengths/ranges/confidence; write `ai_suggestion`; apply high confidence (≥0.9, !needsReview) in transaction; undo restores before | Diff list, `Fixed X of Y`, source badge, undo snackbar | `ai_suggestion` table, track display_* updates | 12 messy tracks: deterministic fixes shown instantly; cloud AI returns validated suggestions; apply and undo work; failures never corrupt DB |
| 18 | AI Smart Playlist | AI Lab → `Make a Playlist` → natural-language prompt → candidates from local SQL prefilter → AI selects ids | Prompt text, candidate list (≤50) | Route via AIRouter; validate returned ids subset of candidates; empty result honest | Named playlist created from selected tracks + reason | `playlist` (kind `smart`), return plan | Created playlist contains only valid candidate ids; empty result explained |
| 19 | AI Duplicate Detective | AI Lab → `Duplicate Detective` → scan → groups of duplicates | Content hashes, metadata similarity | Deterministic exact-hash + metadata/duration similarity groups; optional Pro AI explanation of ambiguous groups; delete requires confirmation | Duplicate groups with keep recommendation | No deletion without confirm; removed tracks recoverable | Exact duplicates grouped; ambiguous groups need review; no auto delete |
| 20 | CD Back Cover Scanner | AI Lab → `Scan CD Cover` → pick photo → local OCR → optional GLM vision (Pro) → preview tracklist → match to imported tracks | User photo (compressed ≤1024px, EXIF stripped) | Vision OCR locally; if complex and Pro → GLM vision via Worker; parse album/artist/tracks; match tracks by order/duration; preview | Editable tracklist and match preview | Optional apply to display_* | Picking image works; OCR/vision result presented for confirmation; nothing applied without confirm |
| 21 | Pro Paywall & Subscriptions | User taps a Pro-gated action → Pro Sheet → choose Annual/Monthly → StoreKit 2 purchase → entitlement updates; Restore Purchases | Product choice | StoreKit 2 products `com.zzoutuo.WheelBeat.pro.monthly` / `.annual`; verified transactions; listen `Transaction.updates`; `isPro`, `entitlementJWS` (jwsRepresentation); restore with `AppStore.sync()` | Paywall UI with price/trial/disclosure/Terms/Privacy/Restore/Not now | StoreKit + Keychain/UserDefaults cache | Paywall only on Pro action or exhausted AI prompt; Restore visible; Terms/Privacy links present; free features never gated |
| 22 | AI Engine & BYO Settings | Settings → AI Engine → choose Included AI or Bring Your Own Key → pick provider (GLM/OpenAI/Claude/Gemini/DeepSeek/Custom) → base URL/model/API key → Test Connection / Clear Key | Provider, base URL, model, API key | Save key to Keychain (`AfterFirstUnlockThisDeviceOnly`); test minimal request; BYO direct calls to provider (OpenAI-compatible, Anthropic, Gemini adapters) | Connection test status, privacy note | Keychain (BYO key); `UserDefaults` (non-secret config) | Key never stored in UserDefaults/logs; test connection gives readable success/error; BYO bypasses Worker |
| 23 | Settings & Preferences | Settings tab → Sections: Subscription, AI Engine, BYO, Playback, Appearance (skin, wheel sensitivity, haptics, click sound), Privacy, Licenses, About | Toggles/sliders | Persist preferences; clear AI history/cache; show version from Bundle info | Updated behavior | `UserDefaults` + DB | All toggles persist and take effect; version dynamic; licenses listed |
| 24 | Contact Support / Feedback | Settings → Help & Feedback → choose subject tile → name/email/message → Send | Subject, email, message | POST to `FEEDBACK_BACKEND_URL` (`https://msg.calcs.top` from .env; backup if configured); validate required fields; loading/success/error feedback | Success confirmation or friendly error | Backend | All required feedback fields validated; POST reaches backend; success/error states visible |
| 25 | Privacy Policy / Terms / Support Links | Settings → About / Paywall → open URLs | Tap | Open GitHub Pages deployed URLs in SafariView | Policy pages open | Pages deployed in PHASE 7 | Links load; paywall includes Terms & Privacy |
| 26 | Data Persistence & Recovery | Kill and relaunch app | Existing DB/media | Load library, restore last queue/playback state/loop, clean orphan temp files >24h | Library state restored | SQLite + files | Relaunch restores library and queue state; no data loss |
| 27 | Delete & Recently Deleted | Long-press/swipe track → Delete → confirm → Undo | Track ID | Move media to Recently Deleted (30 days), remove DB record; undo restores | Confirmation toast with Undo | FileStore + DB | Delete requires confirmation; undo restores; files not permanently destroyed immediately |
| 28 | Share Card / Export | Now Playing → share → style card | Track metadata/artwork | Render share card image | Share sheet | None | Share sheet shows generated card with track info |
| 29 | Appearance & Accessibility | Settings/Now Playing → Dynamic Type, Reduce Motion, VoiceOver support | System settings | Respect `accessibilityReduceMotion`, Dynamic Type, labels/hints, adjustable actions | Accessible UI | System | VoiceOver reaches main flows; Reduce Motion disables animations; XXXL readable |

### Sub-Features & Detail Interactions

| # | Parent Feature | Sub-Feature | Detail Description | Interaction Pattern |
|---|---------------|-------------|-------------------|---------------------|
| 10.1 | A-B Loop | Set A | Tap capsule at position A; shows `Set A` → `Set B`, timeline A marker; light haptic | Tap |
| 10.2 | A-B Loop | Invalid B | If B−A < 0.2s: warning haptic + `B needs to be after A. Tap once more.` keep A | Tap |
| 10.3 | A-B Loop | Clear/Exit | Tap capsule when looping, long-press 0.8s, or Clear in Loop Studio; resumes from current position | Tap / Long press |
| 10.4 | A-B Loop | Live Activity | Show `A-B Loop · 0:12.4 – 0:18.9` with Exit Loop / A −0.05 / B +0.05 intents | Lock-screen buttons |
| 11.1 | Loop Studio | Waveform | Draggable A/B cursors with magnifier time readout | Drag |
| 11.2 | Loop Studio | Nudge | −/+ 0.05s (step 0.05/0.1/0.5) long-press repeat | Tap / Long press |
| 11.3 | Loop Studio | Snap to Pause | Local energy/silence analysis snaps A/B to nearest pause | Tap |
| 11.4 | Loop Studio | Auto Segment | Silence threshold splits audio into sentence list; tap any to create A-B | Tap |
| 11.5 | Loop Studio | Loop Trainer (Pro) | Every N loops rate +0.05x to target; progress visualization | Toggle/slider |
| 11.6 | Loop Studio | Loop Chain (Pro) | Queue multiple segments/tracks to practice continuously | List edit |
| 17.1 | AI Library Doctor | Instant local pass | Deterministic cleanup runs within 0.5s and shows results before AI | Automatic |
| 17.2 | AI Library Doctor | Per-field diff | Before (strikethrough) → After (green), confidence dot, source badge | List |
| 17.3 | AI Library Doctor | Undo | 12s snackbar Undo; history allows manual undo | Tap |
| 17.4 | AI Library Doctor | Free quota | 15 quick fixes/day + 3 smart playlists/day local counter; friendly message on exhaustion | Auto |
| 17.5 | AI Library Doctor | Offline / cooldown | `AI is cooling down...` / `No connection. On-device fixes still work.` | Auto |
| 6.1 | Search | Scope chips | Filter by Songs/Albums/Artists/Playlists/Folders | Tap |
| 7.1 | Playback | Preload next | QueueStateMachine prefetches next track | Automatic |
| 7.2 | Playback | Interruption/route | Phone call pause/resume; headphone unplug pauses; route change handled | System |
| 8.1 | Skins | Skin drawer | 12-grid with live preview, swipe to switch | Horizontal swipe / grid tap |
| 14.1 | Sleep Timer | Countdown | Remaining time shown; cancel option | Tap |
| 4.1 | Import | Folder recursion | Recursively enumerate subfolders depth ≤8; preserve folder hints | Automatic |
| 4.2 | Import | Resume after kill | Orphan tmp cleanup on launch; report resume | Automatic |
| 23.1 | Settings | Clear AI history | Removes ai_suggestion + cache | Tap |
| 24.1 | Feedback | Subject tiles | Preset subject tiles with icons (Bug, Feature, Question, Other) | Tap |
| 24.2 | Feedback | Validation | Name/email/message required; email format validated; send button disabled until valid | Inline |

### Cross-Feature Dependencies

| Dependency | Source Feature | Target Feature | Data Passed | Trigger Condition |
|------------|---------------|----------------|-------------|-------------------|
| Import → Library | Batch Import | Library Browsing | Track records + artwork | After each added track |
| Import → AI Doctor | Batch Import | AI Library Doctor | `needsReview` count | Import complete with needsAICount > 0 |
| Library → Playback | Library Browsing | Playback Engine | Track ID + queue | Tap track |
| Playback → A-B Loop | Playback Engine | A-B Loop | Current position, duration | Tap A-B capsule |
| Playback → Lock Screen | Playback Engine | Lock Screen Info | Title/metadata/position/state | Any playback state change |
| Playback → Loop Studio | Playback Engine | Loop Studio | Waveform peaks, loop region | Open Loop Studio |
| AI Doctor → Track DB | AI Library Doctor | Library Browsing | Updated display_* fields | Apply High Confidence |
| Pro Gate → AI Backend | Paywall | AI Library Doctor / GLM | `isPro`, entitlementJWS | AI Pro feature invoked without entitlement |
| BYO Settings → AIRouter | AI Engine Settings | AI Library Doctor | Provider config + key (Keychain) | BYO enabled |
| Skin selection → Now Playing | Skin Drawer | Now Playing Host | SkinID | Skin picked |
| Queue → Persistence | Playback Engine | Data Persistence | queue_json, loop_json, position | State change/app background |
| Settings → Feedback | Contact Support | Backend | subject/name/email/message | Send tapped |

## ⚠️ App Store Compliance — AI Features

### Apple Intelligence (Default Free AI Backend when available)
- On iOS 26+ devices with Apple Intelligence available, the app prefers on-device Foundation Models for quick single-track fixes and simple smart playlists; when unavailable, it falls back to GLM (Pro) or BYO or local deterministic rules.
- On iOS < 26 or non-Apple-Intelligence devices, AI features still work via GLM (Pro, requires network + subscription) or BYO, or degrade to local deterministic cleanup. UI never shows dead buttons: it explains why cloud AI is unavailable.
- Simulator: Apple Intelligence is unavailable; use BYO or GLM (when configured) for testing; local deterministic cleanup always works.

### BYO API Key (Pro option)
- Users may configure their own API key in Settings → AI Engine → Bring Your Own Key.
- Key stored only in Keychain; requests go directly to the user's provider; never via WheelBeat servers.
- Supported providers: GLM (Z.ai/BigModel), OpenAI, Anthropic Claude, Google Gemini, DeepSeek, custom OpenAI-compatible endpoint; model name editable.

### Guideline 2.1(a) — App Completeness
1. `app_review_info.md` documents AI behavior and how reviewers can test (free features need no key; Pro AI can be tested with trial).
2. No dead AI buttons: each shows a clear state or next step when a backend is unavailable.
3. No free-generation counter dead code; Free daily AI quotas are for on-device quick fixes only (15/day + 3 playlists/day), surfaced only when reached.

## ⚠️ App Store Compliance — Subscriptions

### Guideline 3.1.2(c) — Subscription Information
Paywall MUST show:
- Subscription title, length, price (from StoreKit `displayPrice`; fallback copy if unavailable)
- 7-day free trial disclosure and auto-renewal disclosure: `Payment charged to your Apple Account after the 7-day free trial. Cancel anytime in Settings > Apple Account > Subscriptions.`
- Functional links to Privacy Policy and Terms of Use (EULA)
- `Restore Purchases` always visible
- `Not now` dismiss option, no dark patterns

### Product IDs (must match Worker plan.js: monthly/annual suffix)
- `com.zzoutuo.WheelBeat.pro.monthly` — Auto-Renewable, $2.99/month, 7-day trial
- `com.zzoutuo.WheelBeat.pro.annual` — Auto-Renewable, $14.99/year, 7-day trial (default highlighted)
- No lifetime, no weekly, no credits.

## Technical Architecture

- **Language**: Swift 6 (strict concurrency), SwiftUI + Observation
- **Audio**: AVFoundation — `AVAudioEngine`, `AVAudioPlayerNode`, `AVAudioUnitTimePitch`, `AVAudioUnitEQ`, `AVAudioSession`, `AVAudioFile`
- **Media**: MediaPlayer (`MPNowPlayingInfoCenter`, `MPRemoteCommandCenter`)
- **Persistence**: SQLite via GRDB (or native sqlite3 fallback if SPM fetch is unavailable — decided in PHASE 4); file storage in Application Support
- **Networking**: URLSession (GLM Worker, BYO providers, feedback backend); no third-party networking
- **Security**: Keychain (BYO key, userId, cached JWS), CryptoKit SHA-256
- **AI**: local deterministic rules → Apple Foundation Models (iOS 26+, `#available`) → GLM-5.3-Flash via Cloudflare Worker (`https://cramjam-api.calcs.top`, backup `https://cramjam-proxy.iocompile67692.workers.dev`, appId `wheelbeat`) → BYO multi-model
- **Widget / Live Activity**: WidgetKit + ActivityKit (optional extension target in PHASE 2 if allowed; otherwise in-app Live Activity manager with graceful fallback)
- **Vision**: Vision framework OCR for CD cover scanning
- **StoreKit**: StoreKit 2 with StoreKit Configuration for local testing
- **Project structure**: xcodegen `project.yml` as single source of truth

## Module Structure

```
WheelBeat/
├── App/
│   ├── WheelBeatApp.swift
│   ├── AppModel.swift
│   └── RootView.swift
├── DesignSystem/
│   ├── WBTheme.swift
│   ├── WBHaptics.swift
│   └── Components/
├── Features/
│   ├── Library/          (Home, Songs, Albums, Artists, Playlists, Folders, Search)
│   ├── Import/           (ImportFlowView, ImportProgress, ImportReportView)
│   ├── NowPlaying/       (NowPlayingHostView, Skins/, ClickWheelView)
│   ├── LoopStudio/       (LoopStudioView, WaveformView, LoopTrainerView, LoopChainView)
│   ├── AILab/            (AILabView, LibraryDoctorView, CoverScannerView, SmartPlaylistView, DuplicateDetectiveView)
│   ├── Paywall/          (ProSheetView)
│   ├── Settings/         (SettingsView, BYOSettingsView, FeedbackView, LicensesView)
│   └── Feedback/         (FeedbackView, FeedbackViewModel)
├── Domain/
│   ├── Models/           (Track, Playlist, LoopRegion, AISuggestion DTOs)
│   ├── Playback/         (PlaybackEngine, QueueStateMachine, LoopController, SleepTimer)
│   ├── Import/           (ImportCoordinator, MetadataExtractor, DeterministicCleaner, WaveformAnalyzer)
│   └── AI/               (AIRouter, ResponseValidator, PromptBuilder, FreeQuotaStore)
├── Services/
│   ├── AI/               (AppleAIService, GLMProxyClient, BYOProviderClient, AIService)
│   ├── Storage/          (AppDatabase, TrackStore, FileStore, ArtworkCache)
│   ├── Security/         (KeychainStore)
│   ├── System/           (NowPlayingCenter, LiveActivityManager, FeedbackClient)
│   └── Feedback/
├── Resources/
│   ├── Assets.xcassets
│   ├── DemoAudio/        (generated original demo audio)
│   ├── PrivacyInfo.xcprivacy
│   └── Localizable.xcstrings
└── WheelBeatTests/
```

## ⚠️ Data Flow Diagram (MANDATORY — Every Feature's Data Lifecycle)

```
Feature: Batch Import
┌───────────────────────────────────────────────────────────┐
│  User Input: fileImporter (files/folders/share) → [URL]   │
│       │                                                   │
│  ViewModel: ImportViewModel → ImportCoordinator (actor)   │
│  └── expand folders → security scope → copy+hash → dedupe │
│      → AVAsset validate → move to Media/{hash}.{ext}     │
│      → MetadataExtractor + DeterministicCleaner           │
│      → WaveformAnalyzer (async)                           │
│       │                                                   │
│  Persistence: GRDB track + import_job transaction         │
│       │                                                   │
│  Display Output: progress card → report view; library     │
│  refreshed from DB queries                                │
│       │                                                   │
│  Cross-Feature: needsAICount → AI Lab badge               │
└───────────────────────────────────────────────────────────┘

Feature: Playback + A-B Loop
┌───────────────────────────────────────────────────────────┐
│  User Input: tap track / play / seek / A-B capsule        │
│       │                                                   │
│  ViewModel: AppModel/PlayerController → PlaybackEngine    │
│  └── AVAudioFile load → scheduleSegment(normal) or        │
│      activateLoop(two pre-queued segments + refill)       │
│      → position from playerTime; generation guard         │
│       │                                                   │
│  Persistence: playback_state (track, position, queue,     │
│  loop_json) saved on changes/background; track play stats │
│       │                                                   │
│  Display Output: NowPlayingSnapshot drives all 12 skins;  │
│  MPNowPlayingInfoCenter / remote commands / Live Activity │
│       │                                                   │
│  Cross-Feature: LoopStudio edits call updateLoop(a:b:)    │
└───────────────────────────────────────────────────────────┘

Feature: AI Library Doctor
┌───────────────────────────────────────────────────────────┐
│  User Input: tap Fix My Library → consent → review/apply  │
│       │                                                   │
│  ViewModel: LibraryDoctorViewModel → DeterministicCleaner │
│  (instant local pass) → AIRouter.backend(for:)            │
│  → BYO / Apple on-device / Apple PCC / GLMProxyClient     │
│  → ResponseValidator (ids, lengths, ranges, confidence)   │
│       │                                                   │
│  Persistence: ai_suggestion(before_json, suggestion_json, │
│  state, source, cache_key); apply writes display_* in tx  │
│       │                                                   │
│  Display Output: diff list with source badge + confidence │
│  dots + Apply High Confidence + 12s Undo                  │
│       │                                                   │
│  Cross-Feature: Library lists refresh via DB observation; │
│  GLM requests require isPro + entitlementJWS              │
└───────────────────────────────────────────────────────────┘

Feature: Pro Subscription + AI Backend Gating
┌───────────────────────────────────────────────────────────┐
│  User Input: tap Pro-gated action → pick product → buy    │
│       │                                                   │
│  ViewModel: EntitlementStore (StoreKit 2) → verify JWS    │
│  → isPro + entitlementJWS; Transaction.updates listener   │
│       │                                                   │
│  Persistence: StoreKit (Apple-managed) + local cache      │
│       │                                                   │
│  Display Output: Paywall states, Pro badges unlock        │
│       │                                                   │
│  Cross-Feature: GLMProxyClient sends appTransaction(JWS); │
│  AIRouter switches Pro/Free quotas; 401 checks local state│
└───────────────────────────────────────────────────────────┘

Feature: Feedback / Contact Support
┌───────────────────────────────────────────────────────────┐
│  User Input: subject tile + name + email + message → Send │
│       │                                                   │
│  ViewModel: FeedbackViewModel validation → FeedbackClient │
│  → POST FEEDBACK_BACKEND_URL/api/feedback (JSON)          │
│       │                                                   │
│  Persistence: none (server-side)                          │
│       │                                                   │
│  Display Output: loading → success confirmation / error   │
└───────────────────────────────────────────────────────────┘
```

## Implementation Flow

1. PHASE 1 (this document): extract product requirements.
2. PHASE 2: xcodegen project, icon, capabilities (`UIBackgroundModes: audio`, file sharing, photo/camera usage, PrivacyInfo).
3. PHASE 3: pricing (monthly/annual Pro subscription; 7-day trial; Terms/Privacy pages).
4. PHASE 4+5: full codebase — models, DB, import, playback engine, A-B loop, skins, Loop Studio, AI router/providers, StoreKit, paywall, settings, feedback, localization keys.
5. Integrate GLM Worker via glm-api-config skill (appId `wheelbeat`, real bundle ID registered).
6. PHASE 6: build & test on simulator, push to GitHub.
7. PHASE 7: deploy policy/landing pages to GitHub Pages.
8. PHASE 8 / 8.5 / 8.8: ASO keytext, launch checklist, final audit.
9. Localization (ios-multilanguage-localization) to major languages; verify data flows and customer journeys on simulator.

## UI/UX Design Specifications

- **Direction**: "Retro hardware, modern clarity." Skins are the 2000s portable music device canvas; system layer (lists, search, settings, paywall) follows 2026 iOS clarity with generous spacing and native materials.
- **Colors**: Amber `#FF6A1A` (actions/highlight), Charcoal `#101113` (background), Cream `#F6F1E7` (cards/inverse text), LCD Green `#B7D36B` (classic screen), Warning `#FFB020`, Error `#E5484D`, Success `#30A46C`.
- **Typography**: SF Pro / SF Pro Rounded; body 17pt; buttons ≥17pt semibold; A-B capsule ≥20pt bold.
- **Radii / Spacing**: cards 20pt, buttons 14pt, 8pt grid, touch targets ≥44pt (wheel center ≥72pt), A-B capsule height ≥56pt.
- **Motion**: wheel detent haptic; skin switch crossfade 0.2s; A-B lock pulse 0.3s; AI results slide-in 0.18s; respect Reduce Motion.
- **Haptics**: per-detent selection; soft impact center key; light impact set A; success notification + double-click set B; warning notification invalid B; success on purchase.
- **Copy tone**: warm, concise, direct. Examples: `Your pocket is empty.`, `Tap again to set B`, `B needs to be after A. Tap once more.`, `Looping 0:12.4 – 0:18.9`, `Fix your library with AI?`, `Keep the player free. Add AI when you need it.`

## Code Generation Rules

- Swift 6 strict concurrency; `@MainActor` on UI and `PlaybackEngine`; actors/background tasks for import/hash/waveform; Sendable models.
- AI calls go only through `AIRouter`; Views never hold keys or URLSession; validate every model output; low confidence never auto-applied; AI never touches A-B math, progress, volume, EQ, deletion, purchases.
- File safety: store by content hash; never trust original filenames as paths; pair start/stop security-scoped access; tag writes use new file + atomic replace; deletes go to Recently Deleted.
- Secrets: no keys in source/Info.plist/UserDefaults/logs; BYO key only in Keychain; Worker GLM key only in Cloudflare Secret; no devKey in production build.
- Reversibility: import/AI apply/batch tags/delete all undoable; DB transactions; snapshot before values.
- Errors: user-facing plain language + next step; OSLog with `privacy: .private`.
- StoreKit: only trust `.verified`; listen to `Transaction.updates`; finish transactions; restore via `AppStore.sync()`; never mislead on 401.
- Accessibility: labels/identifiers on all buttons; VoiceOver alternatives for wheel/waveform; Dynamic Type/Reduce Motion/high contrast.
- Localization: all UI strings through String Catalog / LocalizedStringKey; no hard-coded user-visible text; US English source; dates/numbers via FormatStyle; prices via StoreKit.
- No comments unless non-obvious.

## Build & Deployment Checklist

- [ ] xcodegen generates `WheelBeat.xcodeproj` with bundle id `com.zzoutuo.WheelBeat`, deployment target 17.0, team JP4TN5PTS3.
- [ ] Build succeeds on iPhone simulator (Debug) with zero errors.
- [ ] App launches, empty state shows `Add Music` / `Try a Demo`; demo tracks play; A-B loop works.
- [ ] Import from Files works with multi-select; report shows added/duplicates/skipped.
- [ ] All 12 skins render and switch without restarting audio.
- [ ] Loop Studio edits/loop saving/snap work.
- [ ] AI Library Doctor: local pass works offline; consent sheet shown; cloud route gated by Pro; GLM Worker registered (appId `wheelbeat`) and callable; BYO config/test connection works.
- [ ] StoreKit configuration file loaded; products display; paywall shows legal links and Restore.
- [ ] Feedback posts to `https://msg.calcs.top` (FEEDBACK_BACKEND_URL); success/error states.
- [ ] PrivacyInfo.xcprivacy present; no tracking.
- [ ] Localization String Catalog covers all UI strings; multiple languages.
- [ ] GitHub repo pushed; policy pages deployed; keytext and audit complete.
