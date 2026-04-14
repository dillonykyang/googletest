import Foundation

// MARK: - Natural language search input

struct SearchQuery {
    var rawText: String              // e.g. "best spicy fried chicken in Seattle"
    var parsedFoodType: String?      // "fried chicken"
    var parsedFlavors: [String]      // ["spicy"]
    var parsedLocation: String?      // "Seattle"
    var parsedState: String?         // "WA" / "Texas"
    var parsedPerson: String?        // influencer username if mentioned
    var searchScope: SearchScope
    var sortBy: SearchSortOrder

    enum SearchScope: String, CaseIterable {
        case everyone       = "Everyone"
        case following      = "Following"
        case myself         = "My Posts"
        case nearMe         = "Near Me"
    }

    enum SearchSortOrder: String, CaseIterable {
        case relevance  = "Most Relevant"
        case recent     = "Most Recent"
        case popular    = "Most Liked"
    }

    init(rawText: String = "", scope: SearchScope = .everyone) {
        self.rawText = rawText
        self.parsedFoodType = nil
        self.parsedFlavors = []
        self.parsedLocation = nil
        self.parsedState = nil
        self.parsedPerson = nil
        self.searchScope = scope
        self.sortBy = .relevance
    }
}

// MARK: - LLM parsed intent (returned by Claude)

struct ParsedSearchIntent: Codable {
    var foodType: String?          // "fried chicken"
    var dishName: String?          // "Nashville hot chicken"
    var flavors: [String]          // ["spicy", "crispy"]
    var location: String?          // "Seattle"
    var state: String?             // "Texas"
    var person: String?            // "@foodie_jane"
    var isPersonalSearch: Bool     // "my posts", "I posted"
    var isSelf: Bool               // explicit "myself"
    var qualityDescriptor: String? // "best", "most popular", "hidden gem"
    var explanation: String        // human-readable summary of what was understood
}

// MARK: - Search result

struct SearchResult: Identifiable {
    var id: UUID { post.id }
    var post: Post
    var relevanceScore: Double       // 0–1, higher = better match
    var matchReasons: [String]       // ["Matches: Spicy Fried Chicken", "Location: Seattle"]
    var author: User?
}
