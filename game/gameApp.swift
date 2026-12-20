import SwiftUI

@main
struct PartyClubApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var store = AppStore()

    @State private var didStartStore = false

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(store)
                .preferredColorScheme(store.settings.appearance.colorScheme)
                .task(id: scenePhase) {
                    guard scenePhase == .active else { return }
                    if didStartStore {
                        await store.storeKit.refreshEntitlements()
                    } else {
                        didStartStore = true
                        // Keep initial product loading alive across short interruptions,
                        // and defer slightly so the first UI frame paints immediately.
                        Task {
                            try? await Task.sleep(nanoseconds: 250_000_000)
                            await store.storeKit.bootstrap()
                        }
                    }
                }
        }
    }
}
