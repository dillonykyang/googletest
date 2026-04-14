import Foundation
import SwiftData

@Model
final class User {
    var id: UUID
    var username: String
    var displayName: String
    var bio: String
    var profileImageData: Data?
    var followersCount: Int
    var followingCount: Int
    var postsCount: Int
    var isInfluencer: Bool
    var locationCity: String?
    var locationState: String?
    var isCurrentUser: Bool

    // Stored as JSON arrays
    var specialtiesData: Data?    // [String]
    var followingIdsData: Data?   // [UUID]

    init(
        id: UUID = UUID(),
        username: String,
        displayName: String,
        bio: String = "",
        profileImageData: Data? = nil,
        followersCount: Int = 0,
        followingCount: Int = 0,
        postsCount: Int = 0,
        isInfluencer: Bool = false,
        locationCity: String? = nil,
        locationState: String? = nil,
        isCurrentUser: Bool = false
    ) {
        self.id = id
        self.username = username
        self.displayName = displayName
        self.bio = bio
        self.profileImageData = profileImageData
        self.followersCount = followersCount
        self.followingCount = followingCount
        self.postsCount = postsCount
        self.isInfluencer = isInfluencer
        self.locationCity = locationCity
        self.locationState = locationState
        self.isCurrentUser = isCurrentUser
    }

    var specialties: [String] {
        get {
            guard let data = specialtiesData else { return [] }
            return (try? JSONDecoder().decode([String].self, from: data)) ?? []
        }
        set {
            specialtiesData = try? JSONEncoder().encode(newValue)
        }
    }

    var followingIds: [UUID] {
        get {
            guard let data = followingIdsData else { return [] }
            return (try? JSONDecoder().decode([UUID].self, from: data)) ?? []
        }
        set {
            followingIdsData = try? JSONEncoder().encode(newValue)
        }
    }

    var locationDisplay: String? {
        [locationCity, locationState].compactMap { $0 }.joined(separator: ", ").nilIfEmpty
    }

    var handle: String { "@\(username)" }
}

extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
