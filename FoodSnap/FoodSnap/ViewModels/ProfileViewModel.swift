import Foundation
import SwiftUI

@MainActor
final class ProfileViewModel: ObservableObject {

    @Published var user: User?
    @Published var posts: [Post] = []
    @Published var isCurrentUser = false
    @Published var isFollowing = false
    @Published var isLoading = false

    // MARK: - Load

    func load(userId: UUID? = nil) {
        isLoading = true
        let store = DataStore.shared

        if let uid = userId {
            user = store.fetchUser(by: uid)
            isCurrentUser = (user?.isCurrentUser ?? false)
        } else {
            user = store.currentUser()
            isCurrentUser = true
        }

        if let u = user {
            posts = store.fetchPosts(for: u.id)
            if !isCurrentUser {
                let me = store.currentUser()
                isFollowing = me?.followingIds.contains(u.id) ?? false
            }
        }
        isLoading = false
    }

    // MARK: - Follow / Unfollow

    func toggleFollow() {
        guard let target = user else { return }
        let store = DataStore.shared
        guard let me = store.currentUser() else { return }

        if isFollowing {
            me.followingIds.removeAll { $0 == target.id }
            target.followersCount = max(0, target.followersCount - 1)
            me.followingCount     = max(0, me.followingCount - 1)
            isFollowing           = false
        } else {
            me.followingIds.append(target.id)
            target.followersCount += 1
            me.followingCount     += 1
            isFollowing            = true
        }
        store.save()
    }

    // MARK: - Edit profile (current user)

    func updateBio(_ bio: String) {
        user?.bio = bio
        DataStore.shared.save()
    }

    func updateLocation(city: String, state: String) {
        user?.locationCity  = city
        user?.locationState = state
        DataStore.shared.save()
    }
}
