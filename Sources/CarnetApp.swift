import SwiftUI

@main
struct CarnetApp: App {
    @StateObject private var store = RecipeStore()
    @StateObject private var timers = TimerManager()
    @AppStorage("appearance") private var appearance = "auto"

    private var scheme: ColorScheme? {
        if appearance == "light" { return .light }
        if appearance == "dark" { return .dark }
        return nil
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(timers)
                .preferredColorScheme(scheme)
                .tint(Theme.sage)
        }
    }
}

struct RootView: View {
    var body: some View {
        TabView {
            Tab("Recettes", systemImage: "book") {
                RecipeListView(favoritesOnly: false)
            }
            Tab("Favoris", systemImage: "star") {
                RecipeListView(favoritesOnly: true)
            }
            Tab("Réglages", systemImage: "gearshape") {
                SettingsView()
            }
        }
    }
}
