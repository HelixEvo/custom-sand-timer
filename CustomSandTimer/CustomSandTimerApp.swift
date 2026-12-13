import SwiftUI

@main
struct CustomSandTimerApp: App {
    init() {
        FinishAlert.configure()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
