import SwiftUI

struct SettingsView: View {
    @AppStorage(Settings.timerEnabledKey) private var timerEnabled = false
    @AppStorage(Settings.timerSecondsKey) private var timerSeconds = Settings.defaultTimerSeconds

    @AppStorage(Settings.picturesTimerEnabledKey) private var picturesTimerEnabled = false
    @AppStorage(Settings.picturesTimerSecondsKey) private var picturesTimerSeconds = Settings.defaultTimerSeconds

    @Environment(Store.self) private var store

    var body: some View {
        NavigationStack {
            Form {
                trialSection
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
                    Toggle("Timed mode", isOn: $picturesTimerEnabled)
                        .accessibilityIdentifier("settings-pictures-timer-toggle")
                    Stepper(value: $picturesTimerSeconds, in: Settings.timerRange) {
                        LabeledContent("Seconds per picture", value: "\(picturesTimerSeconds)")
                    }
                    .accessibilityIdentifier("settings-pictures-timer-seconds")
                } header: {
                    Text("Pictures")
                } footer: {
                    Text("A separate clock for the picture drill: name the radical before it runs out.")
                }
                Section {
                    Text("First tone takes no mark: enter ㄕㄢ for 山, or tap ˉ if you like. The neutral-tone dot ˙ can go before or after.")
                        .font(.callout)
                    #if os(macOS)
                    Text("On a Mac keyboard, type in the standard zhuyin layout: 1 ㄅ, q ㄆ, a ㄇ, z ㄈ, and so on across the keys. Space is the first tone, 6 ˊ, 3 ˇ, 4 ˋ, 7 ˙.")
                        .font(.callout)
                    #endif
                } header: {
                    Text("Entering zhuyin")
                }
                Section {
                    Link("Privacy Policy", destination: Settings.privacyPolicyURL)
                        .accessibilityIdentifier("settings-privacy")
                    Link("Source code", destination: URL(string: "https://github.com/jhancock1975/flash-chars")!)
                    Text("Character readings: Unicode Unihan database. Decompositions: CJK Decomposition Data (Apache 2.0). Camera labels: DETR segmentation (Meta; Core ML conversion by Apple; Apache 2.0), run on the device. Pictures: made for this app with Z-Image-Turbo (Tongyi-MAI, Apache 2.0).")
                        .font(.footnote).foregroundStyle(.secondary)
                } header: {
                    Text("About")
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Settings")
        }
    }

    @ViewBuilder private var trialSection: some View {
        switch store.entitlement {
        case .unlocked?:
            Section {
                Label("Unlocked \u{2014} thank you", systemImage: "checkmark.seal")
                    .accessibilityIdentifier("settings-trial-status")
            }
        case .trial(let end)?:
            Section {
                Text("Free trial: \(Entitlement.timeLeft(until: end, now: store.now))")
                    .accessibilityIdentifier("settings-trial-status")
                Button(store.displayPrice.map { "Unlock for \($0)" } ?? "Unlock") {
                    Task { await store.buyUnlock() }
                }
                .disabled(store.unlock == nil || store.isWorking)
                .accessibilityIdentifier("settings-unlock")
                Button("Restore Purchases") { Task { await store.restore() } }
                    .disabled(store.isWorking)
                    .accessibilityIdentifier("settings-restore")
                if let message = store.message {
                    Text(message).font(.footnote).foregroundStyle(.red)
                }
            } header: {
                Text("Flash Chars")
            } footer: {
                Text("When the trial ends the app locks until you unlock it. One payment, no subscription.")
            }
        default:
            EmptyView()
        }
    }
}
