import SwiftUI

struct ContentView: View {

    @State private var selectedTab = 0
    @EnvironmentObject private var dataStore: DataStore

    var body: some View {
        TabView(selection: $selectedTab) {
            FeedView()
                .tabItem {
                    Label("Feed", systemImage: selectedTab == 0 ? "house.fill" : "house")
                }
                .tag(0)

            CameraView()
                .tabItem {
                    Label("Snap", systemImage: "camera.fill")
                }
                .tag(1)

            SearchView()
                .tabItem {
                    Label("Search", systemImage: selectedTab == 2 ? "magnifyingglass.circle.fill" : "magnifyingglass")
                }
                .tag(2)

            ProfileView()
                .tabItem {
                    Label("Profile", systemImage: selectedTab == 3 ? "person.crop.circle.fill" : "person.crop.circle")
                }
                .tag(3)
        }
        .tint(.orange)
    }
}
