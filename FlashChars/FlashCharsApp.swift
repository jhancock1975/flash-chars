import SwiftUI

#if os(macOS)
import AppKit

/// True when the Mac app was launched only to host unit tests. XCUITest launches
/// always pass -uiTest* arguments and the app they launch does not see the unit-test
/// configuration, but exclude them explicitly so a UI run is never made invisible.
enum TestHost {
    static let isUnitTestHost: Bool = {
        let env = ProcessInfo.processInfo.environment
        guard env["XCTestConfigurationFilePath"] != nil else { return false }
        return !CommandLine.arguments.contains { $0.hasPrefix("-uiTest") }
    }()
}

/// A unit-test host must not take focus from whatever the user is doing: no Dock icon,
/// no activation, no windows.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        if TestHost.isUnitTestHost { NSApplication.shared.setActivationPolicy(.prohibited) }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard TestHost.isUnitTestHost else { return }
        NSApplication.shared.setActivationPolicy(.prohibited)
        NSApplication.shared.windows.forEach { $0.orderOut(nil) }
    }
}
#endif

@main
struct FlashCharsApp: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    #endif

    init() {
        #if os(macOS)
        if TestHost.isUnitTestHost { NSApplication.shared.setActivationPolicy(.prohibited) }
        #endif
        // UI tests pass -uiTestResetSettings YES to start from a fresh install's settings.
        if UserDefaults.standard.bool(forKey: "uiTestResetSettings"),
           let id = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: id)
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                #if os(macOS)
                if TestHost.isUnitTestHost { Color.clear } else { ContentView() }
                #else
                ContentView()
                #endif
            }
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
