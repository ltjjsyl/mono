import SwiftUI

@main
struct MomoApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            Group {
                if appState.isAuthenticated {
                    MainTabView()
                } else {
                    OnboardingView()
                }
            }
            .environmentObject(appState)
            .environmentObject(appState.audioPlayer)
            .preferredColorScheme(appState.visualTheme.isDarkCanvas ? .dark : .light)
            .animation(.easeInOut(duration: 0.25), value: appState.visualTheme)
        }
    }
}
