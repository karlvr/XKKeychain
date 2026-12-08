import SwiftUI

/// The app that hosts the XKKeychain tests.
///
/// The keychain is available only to code that runs in an app, so the test bundle needs a host app.
@main
struct TestHostApp: App {

    var body: some Scene {
        WindowGroup {
            Text("XKKeychain tests")
        }
    }
}
