# Improvement Plan 1 — QA & Verification Round

Date: 2026-12-26 · App: WheelBeat · Mode: Development (v1.0)

## Phase A — Issues Found During Build, Code Review, and Simulator Verification

| ID | Severity | Issue | Fix applied |
|----|----------|-------|-------------|
| ISSUE-001 | Critical | Demo/import tracks were all skipped (`added: 0, skipped: 3`) because the temp copy used for metadata extraction had no file extension, so `AVURLAsset` reported the file as not playable. | Kept the original extension on the temporary file in `ImportCoordinator.copyToTempAndHash`. Verified with UI test `testDemoPlaybackABLoopAndLibrary` (demo imported, Now Playing opened). |
| ISSUE-002 | Major | Paywall ticket CTA accessibility label (`Start 7-day free trial`) did not match visible text (`Start 7-Day Free Trial`), breaking VoiceOver consistency and the paywall UI test. | Removed the mismatched `.accessibilityLabel` override; button uses its localized visible label. |
| ISSUE-003 | Major | Paywall feature bullets, plan titles, "Best value" badge, and trial price lines were passed as variables to `Text` and stayed English in Chinese/Japanese/etc. | Localized via `LocalizedStringKey` / `String(localized:)` and added 11 new catalog keys with 8-language translations. |
| ISSUE-004 | Major | Several variable string calls were not extracted or not translated: SectionHeaderView titles (`Recently Added`, `Playlists`), AI Lab card titles/subtitles/badges, Browse/Search chips, EQ preset names, smart playlist idea chips. | Added `LocalizedStringKey` usage and manual catalog entries for all missing keys (total catalog now 525 keys). |
| ISSUE-005 | Major | Machine-translated Chinese tab label `AI Lab` became `人工智能实验室` (too long); `Library Doctor` / `player` had mistranslations in several languages. | Added 160+ manual overrides for primary flows, consent sheet, paywall, feedback form, settings, skin names, error messages; fixed terms (`图书馆`→`曲库`, `図書館`→`ライブラリ`, `도서관`→`라이브러리`, `Spieler`→`Player`, `joueur`→`lecteur`, `jugador`→`reproductor`, `jogador`→`player`). |
| ISSUE-006 | Major | Contact Support page keyboard covered the Submit button with no way to dismiss it. | Added `@FocusState` + keyboard toolbar "Done" button + `.scrollDismissesKeyboard(.interactively)`. Verified by `testFeedbackFormSubmission` (POST reached backend, success alert shown). |
| ISSUE-007 | Minor | Loop capsule title used raw interpolated strings (`Looping …`, `Set B · A …`) outside localization. | Converted to `String(localized:)` with new keys and translations. |
| ISSUE-008 | Minor | Bottom of Library/AI Lab content was partially hidden behind the mini player. | Increased bottom content padding (Library 160pt, AI Lab 150pt). |
| ISSUE-009 | Minor | Paywall content was too tall; trial CTA and legal links were far below the fold. | Compacted header, feature list, plan cards, and moved Restore/Not now into a single row; legal links remain directly below. |
| ISSUE-010 | Test-env | Live StoreKit product loading fails in headless simulator (`XcodeTest` storefront error), so the live purchase test cannot run here. | Added `testConfigurationMatchesCodeAndPricing` validating product IDs, prices, periods, and 7-day free trial in `WheelBeat.storekit`; live test skips gracefully with explanation. Manual StoreKit verification steps documented in capabilities.md. |

## Phase B — Implementation & Verification

- All Critical/Major items implemented and re-verified.
- Build: `** BUILD SUCCEEDED **` (iPhone 17 simulator, iOS 27 SDK).
- Unit tests: 20 executed, 0 failures, 1 skipped (StoreKit live test due to headless storefront).
- UI tests passed: demo + A-B loop + library, Loop Studio editor, all 12 skins drawer/switching, AI consent + local pass, Settings + Contact Support, Paywall plans + Privacy/Terms + Restore + Not now, Feedback form submission, Chinese localization screenshots.
- E2E: GLM proxy 200/400/401/405; feedback API 200 `{"success":true}`; policy pages 200.
- Static scans: 0 hardcoded version strings, 0 TODO/FIXME/stub markers, 0 empty `DEVELOPMENT_TEAM`, PrivacyInfo present in both targets, no secrets tracked in git.

## Scores

| Dimension | Before | After | Target |
|-----------|:------:|:-----:|:------:|
| Usability | 4/5 | 4.5/5 | ≥4 |
| UI Consistency | 4/5 | 4.5/5 | ≥4 |
| Feature Completeness | 4/5 | 4.5/5 | ≥4 |
| Download-to-Use | 4/5 | 4.5/5 | ≥4 |
| Competitive Level | 4/5 | 4.5/5 | ≥3 |
| Contact Support | 4/5 | 5/5 | ≥4 |
| Accessibility | 4/5 | 4.5/5 | ≥3 |

EXIT CRITERIA: ALL MET (0 Critical, 0 Major unresolved; build succeeds; no TODO/stub; scores ≥ targets). Remaining items are manual (App Store Connect products/screenshots, Xcode sign-in for App Group, live StoreKit sandbox purchase check).

FINAL SCORES (after 1 iteration):
- Usability: 4.5/5
- UI Consistency: 4.5/5
- Feature Completeness: 4.5/5
- Download-to-Use: 4.5/5
- Competitive Level: 4.5/5
- Contact Support: 5/5
- Accessibility: 4.5/5
