import SwiftUI

@main
struct FlashCharsApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                // Han unification: without this, devices whose first language is
                // Japanese or Simplified Chinese draw these code points in their own glyph shapes.
                .typesettingLanguage(Locale.Language(identifier: "zh-Hant-TW"))
        }
    }
}

enum Settings {
    static let timerEnabledKey = "timerEnabled"
    static let timerSecondsKey = "timerSeconds"
    static let defaultTimerSeconds = 10
    static let timerRange = 3...120
}
