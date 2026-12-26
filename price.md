# Pricing Configuration

## Monetization Model: Subscription (IAP)

Free download with a complete, permanent free player (playback, batch import, 12 skins, A-B Loop Studio, EQ, speed/pitch, playlists, widgets, lock-screen/background audio) plus an optional WheelBeat Pro auto-renewable subscription that unlocks AI library cleanup and advanced loop workflows. No lifetime purchase, no credits, no ads, no account.

## Subscription Group
- **Group Name**: WheelBeat Pro
- **Reference Name**: WheelBeat Pro
- **Products in group**: WheelBeat Pro Monthly, WheelBeat Pro Annual

## Subscription Tiers (Auto-Renewable)

### 1. Monthly Subscription
- **Reference Name**: WheelBeat Pro Monthly
- **Product ID**: `com.zzoutuo.WheelBeat.pro.monthly`
- **Type**: Auto-renewable subscription
- **Price**: $2.99 USD per month
- **Display Name**: `WheelBeat Pro Monthly` (21 chars, ≤35 ✅)
- **Description**: `Fix messy tags with AI and unlock every Pro tool.` (49 chars, ≤55 ✅)
- **Localization**: English (US)
- **Subscription Group**: WheelBeat Pro
- **Restore Purchases**: ✅ Required

### 2. Yearly Subscription
- **Reference Name**: WheelBeat Pro Annual
- **Product ID**: `com.zzoutuo.WheelBeat.pro.annual`
- **Type**: Auto-renewable subscription
- **Price**: $14.99 USD per year (58% savings vs monthly, equivalent to $1.25/month)
- **Display Name**: `WheelBeat Pro Annual` (20 chars, ≤35 ✅)
- **Description**: `Best value: AI library repair, CD scan, all loops.` (50 chars, ≤55 ✅)
- **Localization**: English (US)
- **Subscription Group**: WheelBeat Pro (same group as monthly)
- **Restore Purchases**: ✅ Required

## Free Tier (Default)

- **Price**: Free
- **Features**:
  - Local playback (MP3, M4A/AAC, ALAC, WAV, AIFF, CAF, FLAC, M4B)
  - Batch import from Files / folders / share sheet with duplicate detection and import report
  - All 12 original retro skins (Silver Classic, Graphite Classic, Sunrise, Cassette Deck, Compact Disc, Pocket Disc, Boombox, Vinyl Table, Receiver, Neon EQ, Split-Flap, Modern Glass)
  - Full A-B Loop Studio: 2-tap A-B looping, waveform editing, 0.05s nudge, Snap to Pause, loop count, rehearsal gap, 0.5–2.0x speed, up to 3 saved loop regions per track
  - Playlists, favorites, queue, shuffle, repeat, sleep timer
  - 6-band EQ with presets, pitch shift ±12 semitones
  - Search, alphabetical/index browsing, recently added, folders view
  - Home-screen Widget, lock-screen Now Playing controls, remote/headphone controls, background audio
  - On-device AI quick fixes: up to 15 tracks/day, smart playlists: up to 3/day (when Apple Intelligence is available; deterministic local cleanup is unlimited)
  - Basic manual tag editing
- **Conversion hooks**:
  - `Fix my whole library with AI` — batch repair of hundreds of messy tracks in one go
  - `Scan a CD back cover` — rebuild a tracklist from a photo
  - `Unlimited saved loops + Loop Trainer + Loop chain` — for language learners and musicians
  - `Bring your own AI key` — use GLM, OpenAI, Claude, Gemini, DeepSeek, or any compatible model

## Pro Features Unlocked (All Paid Tiers)

| Feature | Free | Pro (All Paid Tiers) |
|---------|:----:|:--------------------:|
| Local playback, import, 12 skins, EQ, speed/pitch, playlists | ✅ | ✅ |
| A-B Loop Studio (2-tap, waveform, Snap, count, gap, speed) | ✅ | ✅ |
| Saved A-B loop regions per track | 3 per track | Unlimited |
| Loop Trainer (auto speed-up per loop) and Loop chain | ❌ | ✅ |
| On-device AI quick fixes | 15 tracks/day | Unlimited (device permitting) |
| AI Smart Playlist | 3/day | Unlimited |
| Cloud AI Library Doctor (batch 20 tracks per request via GLM-5.3-Flash) | ❌ | ✅ |
| CD Back Cover Scanner (local OCR + cloud vision when needed) | Local OCR preview only | ✅ Full cloud vision and matching |
| Duplicate Detective AI explanation for ambiguous groups | ❌ | ✅ |
| Bring Your Own Key multi-model AI (GLM, OpenAI, Claude, Gemini, DeepSeek, custom) | ❌ | ✅ |
| Ads / account / credits / tracking | None | None |
| Widgets, Live Activities, lock-screen controls, background audio | ✅ | ✅ |

## Free Trial
- **Duration**: 7 days
- **Type**: Free trial (auto-converts to paid subscription)
- **Available for**: Both Monthly and Annual tiers (new subscribers only; eligibility determined by StoreKit)

## Policy Pages Required
- Support Page: ✅ (must include subscription management + cancellation instructions)
- Privacy Policy: ✅
- Terms of Use (EULA): ✅ (REQUIRED — subscription apps must have Terms)
- **Total policy pages**: 3

## Apple IAP Compliance Checklist
- [x] Auto-renewal terms will be included in Terms of Use
- [x] Cancellation instructions will be included in Support Page
- [x] Pricing clearly stated in PaywallView (StoreKit displayPrice with clear period and trial disclosure)
- [x] Free trial terms included (7 days, then $14.99/year or $2.99/month, cancel anytime)
- [x] Restore purchases functionality implemented (StoreKit 2 `Transaction.currentEntitlements` + `AppStore.sync()`)
- [x] No external payment links (Guideline 3.1.1)
- [x] No price references to outside-App-Store options
- [x] All IAP descriptions ≤ 55 characters
- [x] All IAP display names ≤ 35 characters
- [x] No lifetime / weekly / credit products
