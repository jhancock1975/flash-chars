# Publishing Flash Chars to the App Store

A runbook adapted from pockterm's. Split into what is already done in the repo,
what only the Apple Developer account holder can do, and the build/upload steps.

Project facts:
- Bundle ID: `John-Hancock.flashchars` (same convention as `John-Hancock.pockterm`)
- Team ID: `5H22F8M69N`
- `MARKETING_VERSION = 1.0`, `CURRENT_PROJECT_VERSION = 1` (in `project.yml`)
- `IPHONEOS_DEPLOYMENT_TARGET = 18.0` (nothing here needs iOS 26 APIs, so the
  installed base is not cut down the way pockterm's 26.5 target cut it)
- `GENERATE_INFOPLIST_FILE = YES`; Info.plist keys are `INFOPLIST_KEY_*` build settings
- Device family `1,2` (iPhone and iPad, all four iPad orientations), so the
  store needs a 13" iPad screenshot set as well as the 6.9" iPhone set
- `NSCameraUsageDescription` for the Camera tab; the photo button uses the system
  picker, which needs no photo library permission
- The Xcode project is generated from `project.yml` by `xcodegen generate`.
  The generated `FlashChars.xcodeproj` is committed too, so Xcode alone can open it.

---

## 1. Repo readiness (done)

- [x] **Export compliance**: `INFOPLIST_KEY_ITSAppUsesNonExemptEncryption = NO`.
      The app has no networking and no encryption of its own, so this is the
      straightforward answer (unlike pockterm, which does SSH).
- [x] **App icon**: 1024×1024 light, dark and tinted variants, drawn by
      `scripts/make_icon.swift` (original artwork: 部 on a flash card).
- [x] **Launch screen**: generated (`INFOPLIST_KEY_UILaunchScreen_Generation`).
- [x] **Privacy manifest**: `FlashChars/PrivacyInfo.xcprivacy` declares the
      UserDefaults required-reason API (`CA92.1`, the app's own settings: timer on/off and seconds).
      No tracking, no collected data.
- [x] **Radical readings checked**: all 214 primary readings match the Ministry
      of Education 部首字音讀表 (https://dict.mini.moe.edu.tw/SearchIndex/RadicalsTable);
      the 18 that differ from Unihan are overrides in `scripts/build_data.py`, pinned by tests.
- [x] **Release build checked**: unsigned Release build for `generic/platform=iOS`
      has no `/Users/` or other absolute build paths in the binary.
- [x] **Third-party notices**: `NOTICE` covers the Unihan data (Unicode License v3,
      in `LICENSES/`) and the CJK Decomposition Data (Apache 2.0).
- [x] **No test scaffolding in Release**: the only test hook is the
      `uiTestRadical` launch argument, which does nothing unless passed.

## 2. App Review Guideline notes

- **2.1 App Completeness**: no account, no server, nothing for the reviewer to log in to.
  Both features work offline from the first launch.
- **4.2 Minimum Functionality**: the app has two real features (radical drill
  with an optional timer, character breakdown over ~85,000 characters), its own
  keypad, and settings. Mention both in the review notes.
- **5.1.1 Privacy**: answer the App Privacy questionnaire **Data Not Collected**.
  A privacy policy URL is still required for every app:
  `https://flashchars.com/privacy.html`
- **Support URL**: `https://flashchars.com/#support`
- **Age rating**: no objectionable content; answer "None" throughout → 4+.

## 3. App Store Connect setup (account holder)

1. Certificates, Identifiers & Profiles → **Identifiers → +** → App ID
   `John-Hancock.flashchars`, no capabilities.
2. **Profiles → +** → App Store distribution for that App ID, named
   **`Flash Chars App Store`** (the name `scripts/package-release` looks for).
   Download it, or let Xcode fetch it.
3. App Store Connect → **My Apps → +** → New App: platform iOS, name
   (check availability: "Flash Chars" or a fallback from `app-store-metadata.md`),
   primary language English (U.S.), bundle ID above, SKU `flashchars`.
4. **App Information**: category Education (secondary: Reference).
5. **Pricing**: free, or set a price.
6. **App Privacy**: Data Not Collected; privacy policy URL above.
7. Metadata from `docs/app-store-metadata.md`.
8. Screenshots: 6.9" iPhone (1320×2868) and 13" iPad (2064×2752), both from
   `CAMERA_IMAGE=$PWD/scripts/store-camera-street.jpg scripts/store-screenshots`.
   Upload them as the `APP_IPHONE_67` and `APP_IPAD_PRO_3GEN_129` sets.

## 4. Build, upload, submit

```bash
scripts/test.sh --ui        # everything green first
scripts/package-release     # archive, identity check, export ipa
xcrun altool --upload-app -f build/release/FlashChars.ipa -t ios \
    --apiKey <KEY_ID> --apiIssuer <ISSUER_ID>
```

Without the profile installed, `package-release` stops after the archive; open
`build/release/FlashChars.xcarchive` in **Xcode → Window → Organizer →
Distribute App → App Store Connect → Upload** instead.

Then: wait for processing, install from **TestFlight** on a real device and run
through both tabs, attach the build to the 1.0 version, write review notes
("No login required. Practice tab: type the zhuyin for the radical shown with the
on-screen bopomofo keypad. Break Down tab: type or paste any Chinese character."),
and **Submit for Review**.

Each new upload of the same version needs a higher `CURRENT_PROJECT_VERSION`.

## 5. Rejection risks

- 4.2 "too simple": keep both features prominent in screenshots and description.
- A mismatch between the privacy questionnaire and the app: the app makes no
  network requests at all, so "Data Not Collected" is accurate. Keep it that way
  or update the answers.

## 6. What was done for 1.0 (2026-12-17)

- Bundle ID `John-Hancock.flashchars` and the "Flash Chars App Store" profile created with the API key.
- App record 6848726398 created in App Store Connect: "Flash Chars: Radicals & Zhuyin", SKU `flashchars`.
- Build 1.0 (1) uploaded with `xcrun altool`; metadata, the age rating (all "none", 4+), categories,
  screenshots (`scripts/store-screenshots`), review notes and contact set through the API.
- $1.00 one-time purchase; available everywhere but mainland China.
- App Privacy: Data Not Collected (published in the web UI).
- Privacy policy and support at https://flashchars.com (`site/`, `scripts/deploy-site`).
- Submitted for review 2026-12-17, released automatically on approval.
- Paid Apps Agreement, bank account and W-9 completed 2026-12-17; price set to $1.00
  through the API (`appPriceSchedules`, US base territory).
- App Review answered 1.0 (1) with Guideline 2.1 "Information Needed": a screen recording
  on a physical device plus written answers about purpose, setup, external services,
  regional differences, licensed material and in-app purchases. The recording is made
  with `scripts/review-recording`; the answers go in the reply and in the review notes.
