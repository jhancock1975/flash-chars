# Flash Chars

An iPhone app for learning the 214 Kangxi radicals of traditional Chinese characters.

**Practice.** A random radical appears in its traditional form; enter its reading in
zhuyin (bopomofo) on the built-in keypad and tap Check. Turn on timed mode (the
timer button, or Settings) to get *x* seconds per radical; *x* defaults to 10 and
can be set from 3 to 120.

**Break Down.** Type or paste a character, or a whole phrase, and see each
character split into its components as an expandable tree, with zhuyin, an English
gloss, and the character's dictionary radical highlighted.

Everything runs offline from bundled data. No accounts, no network, no tracking.

## Entering zhuyin

- First tone has no mark: ㄕㄢ for 山. The ˉ key is there if you want it; it is ignored.
- The neutral-tone dot ˙ may go before or after (˙ㄉㄜ or ㄉㄜ˙).
- Radicals with more than one reading accept any of them; the Taiwan radical name
  is shown first (長 ㄔㄤˊ, 广 ㄧㄢˇ, 厂 ㄏㄢˇ).

## Building

Requires Xcode 26 or later. The project is generated from `project.yml` with
[XcodeGen](https://github.com/yonaskolb/XcodeGen), and the generated project is
committed, so `open FlashChars.xcodeproj` works without it.

```bash
brew install xcodegen      # only needed if you change project.yml or add files
xcodegen generate
scripts/test.sh            # unit tests on the iPhone 17 simulator
scripts/test.sh --ui       # unit + UI tests (drives both tabs and the timer)
```

## Data

The files in `FlashChars/Resources/` are generated and committed:

| File | Contents | Source |
|---|---|---|
| `radicals.json` | the 214 radicals, accepted zhuyin readings, meaning | Unicode `CJKRadicals.txt` + Unihan |
| `chars.tsv` | zhuyin, radical/stroke index and gloss for ~45,000 characters | Unihan |
| `decomp.txt` | graphical decomposition of ~85,000 characters and intermediate shapes | [CJK Decomposition Data](https://github.com/amake/cjk-decomp) |

Unihan gives readings in pinyin; `scripts/build_data.py` converts them to zhuyin,
preferring the Taiwan (zh-Hant) reading. Each radical's first answer is its name in
the Ministry of Education's 部首字音讀表; the 18 that differ from Unihan are listed in
the script. Readings that only belong to a simplified character (厂 ㄔㄤˇ for 廠,
广 ㄍㄨㄤˇ for 廣) are not accepted. To regenerate:

```bash
scripts/fetch-data         # download sources, rebuild, run the converter tests
```

## Website

https://flashchars.com: `site/`, deployed with `scripts/deploy-site`.

## App Store

See [`docs/app-store-submission.md`](docs/app-store-submission.md) and
`scripts/package-release`.

## Licence

Apache License 2.0; see [`LICENSE`](LICENSE). Bundled data is under its own terms;
see [`NOTICE`](NOTICE).

## Camera tab

The Camera tab segments the live camera (or a photo) with Apple's Core ML build of
DETR-ResNet50 (`FlashChars/Models/`, Apache 2.0, see NOTICE) and labels each region in
Traditional Chinese. `FlashChars/Resources/camera-labels.tsv` is hand-written (English
class name, Chinese, zhuyin) and is not generated; `CameraLabelTests` checks every
character and reading against the character database. Nothing leaves the device.
For UI tests, `-uiTestCameraImage /path.jpg` labels that image instead of the camera.
