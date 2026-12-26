# WheelBeat — Localization Audit

Date: 2026-12-26

## 1. Audit Summary

- Swift files scanned: 30+ source files under `WheelBeat/`.
- User-visible literals extracted from Swift build (`SWIFT_EMIT_LOC_STRINGS = YES` → `*.stringsdata`): **477 keys** initially.
- Manual additions and overrides: **48 new keys** (variable-driven UI, paywall, browse chips, presets, insights) + **161 manual translation overrides** for primary flows.
- Final `Localizable.xcstrings`: **525 keys × 8 locales** (`en`, `zh-Hans`, `ja`, `ko`, `de`, `fr`, `es`, `pt-BR`) — **0 empty values** (verified programmatically).
- `InfoPlist.xcstrings`: photo library + camera usage strings localized in all 8 locales.
- `knownRegions` updated in `project.yml` and regenerated; app product contains 8 `.lproj` folders: `en`, `zh-Hans`, `ja`, `ko`, `de`, `fr`, `es`, `pt-BR`.
- `STRING_CATALOG_GENERATE_SYMBOLS = NO` set to avoid symbol-generation failures on keys with format specifiers.

## 2. Non-Literal Call Sites Found & Fixed

| Location | Problem | Fix |
|---|---|---|
| `WBTheme.SectionHeaderView` | `Text(title)` with String variable → never localized (`Recently Added`, `Playlists`) | `Text(LocalizedStringKey(title))` + catalog entries |
| `AILabView.featureCard` | title/subtitle/badge passed as variables → not extracted | Added catalog keys for all 4 cards' title/subtitle/badge |
| `LibraryView` / `SearchView` browse chips | `BrowseMode.rawValue` / `SearchScope.rawValue` used via `LocalizedStringKey(mode.rawValue)` but literals were not extracted | Added `Songs`, `Albums`, `Artists`, `Playlists`, `Folders` keys |
| `SmartPlaylistView` idea chips | array strings passed as variables | Added 5 idea keys |
| `EQView` preset names | `preset.name` variables | Added `Flat`, `Rock`, `Pop`, `Jazz`, `Classical`, `Bass`, `Vocal` |
| `PaywallView` features / plan titles / highlights / price lines | passed as variables → stayed English | Converted to localized keys with `String(localized:)` and `LocalizedStringKey`; added 11 keys |
| `NowPlayingHostView.loopButtonTitle` | raw interpolation → not localized | `String(localized:)` with `Looping %@ – %@` and `Set B · A %@` keys |
| `SkinID.displayName`, `Error` descriptions, `ContactSupportView` alerts, `FeedbackClient` errors | already using `String(localized:)`/`LocalizedStringKey` | Verified and translated |
| `Info.plist` usage strings | not localized | `InfoPlist.xcstrings` with 8 locales |

## 3. Translation Quality Controls

- Source terms glossary: `glossary.md`.
- Manual overrides applied to primary navigation, empty state, Now Playing hints, Loop Studio, AI Lab, consent sheet, paywall, settings, feedback form, error messages, and all 12 skin names.
- Post-processing fixes for recurring mistranslations:
  - zh-Hans: `图书馆` → `曲库`, `轨道` → `曲目`, `玩家` → `播放器`
  - ja: `図書館` → `ライブラリ`, `すべてプレイ` → `すべて再生`
  - ko: `도서관` → `라이브러리`
  - de: `Spieler` → `Player`
  - fr: `joueur` → `lecteur`
  - es: `jugador` → `reproductor`
  - pt-BR: `jogador` → `player`
- Format specifier safety: every translated string was validated to preserve the exact ordered list of `%@` / `%lld` / `%%` tokens as the English source; mismatches fall back to English (only 5 fallbacks across ~3,800 translations, all minor).
- Product/brand names: `WheelBeat` never translated; `Loop Studio` kept as product name; `A-B Loop` localized where natural.

## 4. Verification

- Build produced all 8 `.lproj` folders; `strings` compiled successfully.
- Chinese UI screenshots reviewed (Home, Now Playing, Loop Studio, AI Lab, Settings, Paywall): main flow shows localized Chinese with no mixed-language residuals on primary labels (data titles like track/album names stay as user data; brand name `Loop Studio` intentionally kept).
- English UI screenshots reviewed (Home, Now Playing, Modern Glass, Skins drawer, Loop Studio, AI Lab, Settings, Library, Paywall).
- Fallback behavior: missing languages (`it`, etc.) fall back to English via `CFBundleDevelopmentRegion = en`.
- Known caveat: machine-assisted long-tail translations outside primary flows should receive native review before adding more languages; primary flows were manually overridden.

## 5. Outputs

1. `WheelBeat/Resources/Localizable.xcstrings` (525 keys × 8 locales)
2. `WheelBeat/Resources/InfoPlist.xcstrings` (2 permission strings × 8 locales)
3. `localization_audit.md` (this file)
4. `glossary.md`
5. Localized App Store metadata in `keytext.md`
