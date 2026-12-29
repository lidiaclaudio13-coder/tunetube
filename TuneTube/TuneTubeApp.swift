import SwiftUI

@main
struct TuneTubeApp: App {
    @StateObject private var library = LibraryStore()
    @StateObject private var player = PlayerController()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(library)
                .environmentObject(player)
                .preferredColorScheme(.light)
        }
        #if os(macOS)
        .defaultSize(width: 1100, height: 720)
        #endif
    }
}
