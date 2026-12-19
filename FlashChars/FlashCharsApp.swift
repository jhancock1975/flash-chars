import SwiftUI

@main
struct FlashCharsApp: App {
    init() {
        // UI tests pass -uiTestResetSettings YES to start from a fresh install's settings.
        if UserDefaults.standard.bool(forKey: "uiTestResetSettings"),
           let id = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: id)
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                // Han unification: without this, devices whose first language is
                // Japanese or Simplified Chinese draw these code points in their own glyph shapes.
                .typesettingLanguage(Locale.Language(identifier: "zh-Hant-TW"))
                #if os(macOS)
                .frame(minWidth: 640, minHeight: 640)
                #endif
        }
        #if os(macOS)
        .defaultSize(width: 900, height: 700)
        #endif
    }
}

enum Settings {
    static let privacyPolicyURL = URL(string: "https://flashchars.com/privacy.html")!

    static let timerEnabledKey = "timerEnabled"
    static let timerSecondsKey = "timerSeconds"
    static let defaultTimerSeconds = 10
    static let timerRange = 3...120

    // The picture drill keeps its own timer, independent of Practice.
    static let picturesTimerEnabledKey = "picturesTimerEnabled"
    static let picturesTimerSecondsKey = "picturesTimerSeconds"
    static let picturesModeKey = "picturesMode"
}
