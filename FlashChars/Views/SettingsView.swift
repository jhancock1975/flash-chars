import SwiftUI

struct SettingsView: View {
    @AppStorage(Settings.timerEnabledKey) private var timerEnabled = false
    @AppStorage(Settings.timerSecondsKey) private var timerSeconds = Settings.defaultTimerSeconds

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Timed mode", isOn: $timerEnabled)
                        .accessibilityIdentifier("settings-timer-toggle")
                    Stepper(value: $timerSeconds, in: Settings.timerRange) {
                        LabeledContent("Seconds per radical", value: "\(timerSeconds)")
                    }
                    .accessibilityIdentifier("settings-timer-seconds")
                } header: {
                    Text("Practice")
                } footer: {
                    Text("In timed mode you have this many seconds to enter the zhuyin before the answer is shown.")
                }
                Section {
                    Text("First tone takes no mark: enter ㄕㄢ for 山, or tap ˉ if you like. The neutral-tone dot ˙ can go before or after.")
                        .font(.callout)
                } header: {
                    Text("Entering zhuyin")
                }
                Section {
                    Link("Source code", destination: URL(string: "https://github.com/jhancock1975/flash-chars")!)
                    Text("Character readings: Unicode Unihan database. Decompositions: CJK Decomposition Data (Apache 2.0).")
                        .font(.footnote).foregroundStyle(.secondary)
                } header: {
                    Text("About")
                }
            }
            .navigationTitle("Settings")
        }
    }
}
