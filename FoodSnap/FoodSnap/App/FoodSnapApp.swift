import SwiftUI

@main
struct FoodSnapApp: App {

    @StateObject private var dataStore = DataStore.shared

    init() {
        configureAppearance()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(dataStore)
                .modelContainer(dataStore.container)
        }
    }

    // MARK: - Global appearance

    private func configureAppearance() {
        // Navigation bar — clean white with orange tint
        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithOpaqueBackground()
        navAppearance.backgroundColor = UIColor.systemBackground
        navAppearance.shadowColor = .clear
        navAppearance.largeTitleTextAttributes = [.foregroundColor: UIColor.label]
        navAppearance.titleTextAttributes      = [.foregroundColor: UIColor.label]

        UINavigationBar.appearance().standardAppearance   = navAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navAppearance
        UINavigationBar.appearance().tintColor = UIColor.systemOrange

        // Tab bar
        let tabAppearance = UITabBarAppearance()
        tabAppearance.configureWithOpaqueBackground()
        tabAppearance.backgroundColor = UIColor.systemBackground
        UITabBar.appearance().standardAppearance   = tabAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabAppearance
        UITabBar.appearance().tintColor = UIColor.systemOrange
    }
}
