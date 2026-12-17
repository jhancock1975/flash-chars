import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            Tab("Practice", systemImage: "rectangle.on.rectangle.angled") {
                PracticeView()
            }
            Tab("Break Down", systemImage: "square.split.2x2") {
                DecomposeView()
            }
            Tab("Settings", systemImage: "gearshape") {
                SettingsView()
            }
        }
    }
}

#Preview { ContentView() }
