import Foundation
import Combine

@MainActor
final class SearchViewModel: ObservableObject {

    @Published var queryText: String = ""
    @Published var results: [SearchResult] = []
    @Published var scope: SearchQuery.SearchScope = .everyone
    @Published var sortBy: SearchQuery.SearchSortOrder = .relevance
    @Published var isSearching = false
    @Published var parsedIntent: ParsedSearchIntent?
    @Published var errorMessage: String?
    @Published var trendingFoods: [TrendingItem] = []
    @Published var suggestedQueries: [String] = []

    private var searchTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()

    struct TrendingItem: Identifiable {
        var id = UUID()
        var emoji: String
        var label: String
        var postCount: Int
        var location: String?
    }

    // MARK: - Init

    init() {
        loadTrending()

        // Debounce live search
        $queryText
            .debounce(for: .milliseconds(600), scheduler: RunLoop.main)
            .removeDuplicates()
            .sink { [weak self] text in
                guard let self, !text.isEmpty else { return }
                searchTask?.cancel()
                searchTask = Task { await self.search(query: text) }
            }
            .store(in: &cancellables)
    }

    // MARK: - Search

    func search(query: String? = nil) async {
        let q = query ?? queryText
        guard !q.trimmingCharacters(in: .whitespaces).isEmpty else {
            results = []
            parsedIntent = nil
            return
        }

        isSearching = true
        errorMessage = nil

        // 1. Parse with LLM (or local fallback)
        let intent = await LLMSearchService.shared.parseIntent(from: q)
        parsedIntent = intent

        // 2. Score all local posts
        let allPosts = DataStore.shared.fetchAllPosts()
        let allUsers = DataStore.shared.fetchAllUsers()
        let userMap  = Dictionary(uniqueKeysWithValues: allUsers.map { ($0.id, $0) })
        let currentUser = DataStore.shared.currentUser()

        var scored: [(post: Post, score: Double, reasons: [String])] = []

        for post in allPosts {
            // Scope filter
            if scope == .myself || intent.isSelf {
                guard post.authorId == currentUser?.id else { continue }
            } else if scope == .following {
                let followingIds = currentUser?.followingIds ?? []
                guard followingIds.contains(post.authorId) else { continue }
            }

            // Person filter
            if let person = intent.person, !person.isEmpty {
                guard post.authorUsername.lowercased().contains(person.lowercased()) else { continue }
            }

            var score = 0.0
            var reasons: [String] = []

            // Food type match
            if let food = intent.foodType {
                let tagMatch = post.tags.first(where: {
                    $0.name.lowercased().contains(food.lowercased())
                    || $0.category.lowercased().contains(food.lowercased())
                })
                if let match = tagMatch {
                    score += match.confidence * 3.0
                    reasons.append("Matches: \(match.name)")
                }
            }

            // Dish name match
            if let dish = intent.dishName {
                let match = post.tags.first(where: { $0.name.lowercased().contains(dish.lowercased()) })
                if match != nil {
                    score += 2.0
                    reasons.append("Dish: \(dish)")
                }
            }

            // Flavor match
            for flavor in intent.flavors {
                let postFlavors = post.tags.flatMap { $0.flavors }.map { $0.lowercased() }
                if postFlavors.contains(flavor.lowercased()) {
                    score += 1.0
                    reasons.append("Flavor: \(flavor)")
                }
            }

            // Location match (city)
            if let city = intent.location {
                if post.location?.cityName?.lowercased().contains(city.lowercased()) == true {
                    score += 2.5
                    reasons.append("Location: \(city)")
                }
            }

            // State match
            if let state = intent.state {
                let postState = post.location?.stateName?.uppercased() ?? ""
                if postState == state.uppercased() || postState.contains(state.uppercased()) {
                    score += 1.5
                    reasons.append("State: \(state)")
                }
            }

            // Quality boost — popular posts
            if intent.qualityDescriptor?.lowercased().contains("best") == true {
                score += Double(post.likes) / 10_000.0  // normalise likes
            }

            // Sort boosts
            if sortBy == .popular { score += Double(post.likes) / 5000.0 }
            if sortBy == .recent  { score += max(0, 1.0 - Date().timeIntervalSince(post.timestamp) / 86400.0) }

            if score > 0 || reasons.isEmpty == false {
                scored.append((post: post, score: score, reasons: reasons))
            }
        }

        // Fallback: if no intent match, show all posts in scope
        if scored.isEmpty && !q.isEmpty {
            for post in allPosts.prefix(20) {
                if scope == .myself { guard post.authorId == currentUser?.id else { continue } }
                scored.append((post: post, score: 0.1, reasons: ["Showing all posts"]))
            }
        }

        // Sort
        let sorted = scored.sorted { $0.score > $1.score }

        results = sorted.map {
            SearchResult(
                post: $0.post,
                relevanceScore: min($0.score, 1.0),
                matchReasons: $0.reasons,
                author: userMap[$0.post.authorId]
            )
        }

        isSearching = false
    }

    // MARK: - Trending

    private func loadTrending() {
        // In a real app, aggregate from DataStore.fetchAllPosts()
        trendingFoods = [
            TrendingItem(emoji: "🍗", label: "Fried Chicken",   postCount: 2841, location: "Seattle, WA"),
            TrendingItem(emoji: "🥩", label: "Texas BBQ",       postCount: 4102, location: "Austin, TX"),
            TrendingItem(emoji: "🌶️", label: "Spicy Hot Chicken", postCount: 1933, location: "Houston, TX"),
            TrendingItem(emoji: "🍜", label: "Ramen",           postCount: 3290, location: nil),
            TrendingItem(emoji: "🍔", label: "Smash Burger",    postCount: 2201, location: "Los Angeles, CA"),
            TrendingItem(emoji: "🌮", label: "Breakfast Tacos", postCount: 1700, location: "Austin, TX"),
        ]
        suggestedQueries = [
            "best spicy fried chicken in Texas",
            "best ramen in Seattle",
            "top BBQ in Austin",
            "hidden gem burgers Los Angeles",
            "my posts",
            "who I follow + fried chicken",
        ]
    }

    func applySuggestion(_ suggestion: String) {
        queryText = suggestion
    }
}
