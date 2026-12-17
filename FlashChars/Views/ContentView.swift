import SwiftUI

struct ContentView: View {
    enum Screen: Hashable { case practice, breakDown, settings }
    @State private var screen = Screen.practice

    var body: some View {
        TabView(selection: $screen) {
            Tab("Practice", systemImage: "rectangle.on.rectangle.angled", value: .practice) {
                PracticeView(isOnScreen: screen == .practice)
            }
            Tab("Break Down", systemImage: "square.split.2x2", value: .breakDown) {
                DecomposeView()
            }
            Tab("Settings", systemImage: "gearshape", value: .settings) {
                SettingsView()
            }
        }
    }
}

#Preview { ContentView() }
