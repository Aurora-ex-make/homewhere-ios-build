import SwiftUI

@main
struct HomeWhereApp: App {
    @StateObject private var store = ItemStore()
    @StateObject private var voice = OfflineVoiceManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(voice)
        }
    }
}
