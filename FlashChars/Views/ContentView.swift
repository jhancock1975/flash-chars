import SwiftUI

struct ContentView: View {
    @State private var router = AppRouter()

    var body: some View {
        TabView(selection: $router.screen) {
            Tab("Practice", systemImage: "rectangle.on.rectangle.angled", value: .practice) {
                PracticeView(isOnScreen: router.screen == .practice)
            }
            Tab("Pictures", systemImage: "photo.on.rectangle.angled", value: .pictures) {
                PicturesView(isOnScreen: router.screen == .pictures)
            }
            Tab("Camera", systemImage: "camera.viewfinder", value: .camera) {
                CameraView(isOnScreen: router.screen == .camera)
            }
            Tab("Break Down", systemImage: "square.split.2x2", value: .breakDown) {
                DecomposeView()
            }
            Tab("Settings", systemImage: "gearshape", value: .settings) {
                SettingsView()
            }
        }
        .environment(router)
    }
}

#Preview { ContentView() }
