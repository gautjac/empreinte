import SwiftUI

@main
struct EmpreinteApp: App {
    @StateObject private var loc = LocManager.shared
    @StateObject private var store = SpaceStore()
    @AppStorage("hasOnboarded") private var hasOnboarded = false
    @AppStorage("preferImperial") private var preferImperial = false

    var body: some Scene {
        WindowGroup {
            ZStack {
                if hasOnboarded {
                    SpacesListView()
                } else {
                    OnboardingView(done: { hasOnboarded = true })
                        .transition(.opacity)
                }
            }
            .environmentObject(loc)
            .environmentObject(store)
            .preferredColorScheme(.dark)
            .tint(Theme.cyan)
            .animation(.easeInOut(duration: 0.3), value: hasOnboarded)
        }
    }
}
