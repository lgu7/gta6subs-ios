import SwiftUI

@main
struct GTA6SubsApp: App {
    @StateObject private var store = PackStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
        }
    }
}
