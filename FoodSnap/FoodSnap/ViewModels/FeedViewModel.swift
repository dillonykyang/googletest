import Foundation
import SwiftUI

@MainActor
final class FeedViewModel: ObservableObject {

    enum FeedFilter: String, CaseIterable {
        case forYou    = "For You"
        case following = "Following"
        case nearby    = "Nearby"
        case trending  = "Trending"
    }

    @Published var posts: [Post] = []
    @Published var filter: FeedFilter = .forYou
    @Published var isLoading = false
    @Published var currentUser: User?

    // MARK: - Load

    func load() {
        isLoading = true
        currentUser = DataStore.shared.currentUser()

        let all = DataStore.shared.fetchAllPosts()
        posts = filter(posts: all)
        isLoading = false
    }

    func refresh() {
        load()
    }

    func setFilter(_ f: FeedFilter) {
        filter = f
        load()
    }

    // MARK: - Like

    func toggleLike(post: Post) {
        if post.isLiked {
            post.isLiked = false
            post.likes   = max(0, post.likes - 1)
        } else {
            post.isLiked = true
            post.likes  += 1
        }
        DataStore.shared.save()
    }

    // MARK: - Filter logic

    private func filter(posts: [Post]) -> [Post] {
        let me = currentUser
        switch filter {
        case .forYou:
            return posts.sorted { $0.timestamp > $1.timestamp }

        case .following:
            let ids = Set(me?.followingIds ?? [])
            return posts
                .filter { ids.contains($0.authorId) }
                .sorted { $0.timestamp > $1.timestamp }

        case .nearby:
            // In real app: filter by distance from CLLocationManager
            // For now: same city as current user
            let city = me?.locationCity ?? ""
            return posts
                .filter { $0.location?.cityName == city }
                .sorted { $0.timestamp > $1.timestamp }

        case .trending:
            return posts.sorted { $0.likes > $1.likes }
        }
    }

    // MARK: - Delete own post

    func deletePost(_ post: Post) {
        DataStore.shared.context.delete(post)
        DataStore.shared.save()
        posts.removeAll { $0.id == post.id }
    }
}
