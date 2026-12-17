import SwiftUI

/// Live camera with everything in view labelled in Chinese. (Placeholder.)
struct CameraView: View {
    var isOnScreen = true

    var body: some View {
        NavigationStack {
            ContentUnavailableView("Camera", systemImage: "camera.viewfinder")
                .navigationTitle("Camera")
        }
    }
}
