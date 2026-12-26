# App Review Information — WheelBeat

## Demo Account for Apple Review
WheelBeat does not use an account system. No login is required; reviewers can use every free feature immediately after launch.

### Testing the core player (free, no purchase)
1. Launch WheelBeat. Tap **Try a Demo** to generate three original demo tracks (no import needed) — or tap **Add Music** to import your own audio files from Files.
2. Tap a track to open Now Playing. Use the 12 skins via the skin name at the top; press the **A-B Loop** capsule once to set A, again to set B; open **Loop Studio** for waveform editing, Snap to Pause, repeat counts, rehearsal gaps, speed, saved loops, and Loop Trainer.
3. Test the lock screen controls and background playback by locking the device while a track or A-B loop is playing.

### Testing AI features
- **On-device**: On supported devices (Apple Intelligence enabled, iOS 26+), AI Lab → Fix My Library runs a local deterministic pass first, then offers on-device AI for remaining tracks. The deterministic local pass always works offline on any device.
- **Cloud AI (Pro)**: No API key is required. The app uses the included cloud AI (GLM-5.3-Flash via our Cloudflare Worker) for Pro subscribers after the user consents. If you need to test cloud AI without purchasing, the free trial (7 days) on the Pro sheet provides full access, or configure a test key via Settings → AI Engine → Bring Your Own Key (supports GLM, OpenAI, Claude, Gemini, DeepSeek, and custom OpenAI-compatible endpoints).
- **Consent**: AI features require explicit consent via the "Fix your library with AI?" sheet, with "Use On-Device Only" and "Allow Cloud AI (Pro)" options. Nothing is applied without review and 12-second Undo is always available.
- **Privacy**: Audio is never uploaded. Only track tags, file/folder names, and user-selected cover photos are sent.

### Subscription testing
- Products: `com.zzoutuo.WheelBeat.pro.monthly` ($2.99/month, 7-day free trial) and `com.zzoutuo.WheelBeat.pro.annual` ($14.99/year, 7-day free trial), both auto-renewable in the **WheelBeat Pro** subscription group.
- StoreKit Testing configuration `WheelBeat.storekit` is included in the project for local testing.
- Restore Purchases is available on the Pro sheet and in Settings. Privacy Policy and Terms of Use links are on the Pro sheet and in Settings.

### HealthKit / WeatherKit
Not used.

### China App Store compliance
The app's AI is an included cloud AI (GLM) with an optional Bring Your Own Key mode. No specific AI provider is required or promoted in a way that violates local rules; user-facing strings do not require ChatGPT/OpenAI. Core playback, A-B looping, import, and skins work fully offline without any AI service.

## Required Links (In-App)
- Privacy Policy: https://asunnyboy861.github.io/WheelBeat/privacy.html
- Terms of Use (EULA): https://asunnyboy861.github.io/WheelBeat/terms.html
- Support: https://asunnyboy861.github.io/WheelBeat/support.html

Accessible from:
1. Settings → Support & Legal
2. Paywall (Pro sheet) below the trial button

## Review Notes

### What WheelBeat is
WheelBeat is a local-first classic MP3 player. No account or login is required. Free features: importing the user's own audio files (Files app / folders / share sheet), playback, 12 original retro-inspired skins, A-B looping, EQ, speed/pitch, playlists, widgets, Live Activities, and background audio. These remain free forever.

WheelBeat Pro is an auto-renewable subscription ($2.99/month or $14.99/year, both with a 7-day free trial) that unlocks AI library cleanup, CD cover scanning, unlimited saved loops, Loop Trainer, and Bring Your Own Key. The paywall is only shown when a user taps a Pro feature; playback and A-B loop never require a purchase. Restore Purchases is available on the paywall and in Settings.

### AI notes
- On-device Apple Foundation Models are used first when available on the device.
- With explicit user consent, track tags and user-selected cover photos (NOT audio) may be sent via our Cloudflare proxy to Zhipu GLM-5.3-Flash for metadata suggestions.
- Users can switch to their own API key (BYO) or keep everything on-device.
- AI suggestions are shown as a diff and require user confirmation; all can be undone.

### Demo audio
Three original demo tracks are synthesized on-device by the app (no third-party copyrighted music).

### Background audio
`UIBackgroundModes = audio` is used for playback and A-B looping. No location, tracking, analytics, or ad SDKs are used.

### Originality
All 12 skins, the icon, and the demo tracks are original creations. No Apple, Sony, or Winamp logos, fonts, silhouettes, or audio samples are used. The app name and metadata do not contain Apple trademarks.
