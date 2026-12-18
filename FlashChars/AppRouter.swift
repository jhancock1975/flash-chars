import Observation

/// Which tab is showing, and what Break Down is looking at, so one screen can
/// send the user to another (the camera's labels open Break Down).
@MainActor @Observable
final class AppRouter {
    enum Screen: Hashable { case practice, pictures, camera, breakDown, settings }

    var screen = Screen.practice
    var breakDownText = ""

    func showBreakDown(_ text: String) {
        breakDownText = text
        screen = .breakDown
    }
}
