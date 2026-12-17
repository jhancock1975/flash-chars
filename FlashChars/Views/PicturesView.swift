import SwiftUI

/// Picture drill: a picture of what a radical stands for; name the radical. (Placeholder.)
struct PicturesView: View {
    var isOnScreen = true

    var body: some View {
        NavigationStack {
            ContentUnavailableView("Pictures", systemImage: "photo.on.rectangle.angled")
                .navigationTitle("Pictures")
        }
    }
}
