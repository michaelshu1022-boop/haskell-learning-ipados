import SwiftUI

@main
struct SmartHomeApp: App {
    @State private var store = HomeStore()

    var body: some Scene {
        WindowGroup("栖居") {
            HomeShellView()
                .environment(store)
                .preferredColorScheme(.dark)
        }
    }
}
