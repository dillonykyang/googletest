import Foundation
import SwiftData
import UIKit

/// Central SwiftData container + seeding
@MainActor
final class DataStore: ObservableObject {

    static let shared = DataStore()

    let container: ModelContainer

    private init() {
        let schema = Schema([Post.self, User.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            container = try ModelContainer(for: schema, configurations: config)
            seedIfNeeded()
        } catch {
            fatalError("SwiftData container failed: \(error)")
        }
    }

    var context: ModelContext { container.mainContext }

    // MARK: - Seed demo data on first launch

    private func seedIfNeeded() {
        let userCount = (try? context.fetchCount(FetchDescriptor<User>())) ?? 0
        guard userCount == 0 else { return }
        seed()
    }

    private func seed() {
        // Create current user
        let me = User(
            username: "foodie_me",
            displayName: "My Food Journey",
            bio: "Hunting down the best bites one snap at a time 📸",
            followersCount: 142,
            followingCount: 89,
            postsCount: 0,
            isInfluencer: false,
            locationCity: "Seattle",
            locationState: "WA",
            isCurrentUser: true
        )
        me.specialties = ["Fried Chicken", "Ramen", "BBQ"]
        context.insert(me)

        // Influencers
        let alice = User(
            username: "alice_eats",
            displayName: "Alice Eats Everything",
            bio: "Pacific NW food explorer 🌲 | DMs open for collabs",
            followersCount: 48_200,
            followingCount: 312,
            postsCount: 847,
            isInfluencer: true,
            locationCity: "Seattle",
            locationState: "WA"
        )
        alice.specialties = ["Fried Chicken", "Ramen", "Seafood"]
        context.insert(alice)

        let bob = User(
            username: "texas_bbq_bob",
            displayName: "BBQ Bob",
            bio: "Texas BBQ pilgrim 🤠 | Best brisket finder in the Lone Star State",
            followersCount: 92_400,
            followingCount: 201,
            postsCount: 1203,
            isInfluencer: true,
            locationCity: "Austin",
            locationState: "TX"
        )
        bob.specialties = ["BBQ", "Fried Chicken", "Burger"]
        context.insert(bob)

        let mia = User(
            username: "mia_spice",
            displayName: "Mia's Spice Lab",
            bio: "If it ain't spicy it ain't worth it 🌶️ | Houston, TX",
            followersCount: 61_000,
            followingCount: 445,
            postsCount: 2098,
            isInfluencer: true,
            locationCity: "Houston",
            locationState: "TX"
        )
        mia.specialties = ["Spicy Food", "Fried Chicken", "Tacos"]
        context.insert(mia)

        let jay = User(
            username: "jay_burgers",
            displayName: "Jay's Burger Diaries",
            bio: "Burger rankings, reviews & road trips 🍔 | Based in LA",
            followersCount: 33_800,
            followingCount: 678,
            postsCount: 590,
            isInfluencer: true,
            locationCity: "Los Angeles",
            locationState: "CA"
        )
        jay.specialties = ["Burger", "Fried Chicken", "Sandwich"]
        context.insert(jay)

        // Set following list for "me"
        me.followingIds = [alice.id, bob.id, mia.id]

        // Seed posts
        seedPosts(me: me, alice: alice, bob: bob, mia: mia, jay: jay)

        try? context.save()
    }

    private func seedPosts(me: User, alice: User, bob: User, mia: User, jay: User) {
        // Alice - Seattle Fried Chicken
        let p1 = Post(
            authorId: alice.id,
            authorUsername: alice.username,
            authorDisplayName: alice.displayName,
            caption: "Crispy, juicy, and packed with flavour — this Nashville hot from Ezell's is UNREAL 🔥 #FriedChicken #Seattle",
            timestamp: Date().addingTimeInterval(-3600 * 2),
            likes: 1847
        )
        var p1Tags = [
            FoodTagDTO(name: "Nashville Hot Chicken", category: .friedChicken, confidence: 0.97, flavors: [.spicy, .crispy]),
            FoodTagDTO(name: "Fried Chicken", category: .friedChicken, confidence: 0.99, flavors: [.crispy, .savory])
        ]
        p1.tags = p1Tags
        p1.location = PostLocationDTO(latitude: 47.6062, longitude: -122.3321, cityName: "Seattle", stateName: "WA", countryName: "US")
        p1.restaurant = RestaurantDTO(name: "Ezell's Famous Chicken", address: "501 23rd Ave", city: "Seattle", state: "WA", cuisineTypes: ["Fried Chicken", "Soul Food"])
        context.insert(p1)

        // Alice - Seattle Ramen
        let p2 = Post(
            authorId: alice.id,
            authorUsername: alice.username,
            authorDisplayName: alice.displayName,
            caption: "Tonkotsu dreams at Ramen Danbo. Broth so rich it should be illegal 🍜",
            timestamp: Date().addingTimeInterval(-3600 * 24 * 2),
            likes: 2103
        )
        p2.tags = [FoodTagDTO(name: "Tonkotsu Ramen", category: .ramen, confidence: 0.98, flavors: [.umami, .creamy, .savory])]
        p2.location = PostLocationDTO(latitude: 47.6101, longitude: -122.3423, cityName: "Seattle", stateName: "WA")
        p2.restaurant = RestaurantDTO(name: "Ramen Danbo", city: "Seattle", state: "WA", cuisineTypes: ["Ramen", "Japanese"])
        context.insert(p2)

        // Bob - Texas BBQ
        let p3 = Post(
            authorId: bob.id,
            authorUsername: bob.username,
            authorDisplayName: bob.displayName,
            caption: "Franklin BBQ brisket. 4-hour wait. Worth every single second. 🤠🥩 #TexasBBQ #Austin",
            timestamp: Date().addingTimeInterval(-3600 * 5),
            likes: 5621
        )
        p3.tags = [
            FoodTagDTO(name: "Brisket", category: .bbq, confidence: 0.99, flavors: [.smoky, .savory, .umami]),
            FoodTagDTO(name: "BBQ", category: .bbq, confidence: 0.97, flavors: [.smoky])
        ]
        p3.location = PostLocationDTO(latitude: 30.2672, longitude: -97.7431, cityName: "Austin", stateName: "TX")
        p3.restaurant = RestaurantDTO(name: "Franklin Barbecue", city: "Austin", state: "TX", cuisineTypes: ["BBQ", "Texas BBQ"])
        context.insert(p3)

        // Bob - Texas Fried Chicken
        let p4 = Post(
            authorId: bob.id,
            authorUsername: bob.username,
            authorDisplayName: bob.displayName,
            caption: "The spiciest fried chicken in Texas?? Gus's World Famous in Dallas. Face melting level 🌶️🌶️🌶️ #SpicyFriedChicken #Texas",
            timestamp: Date().addingTimeInterval(-3600 * 24 * 5),
            likes: 3980
        )
        p4.tags = [
            FoodTagDTO(name: "Spicy Fried Chicken", category: .friedChicken, confidence: 0.98, flavors: [.spicy, .crispy, .savory]),
            FoodTagDTO(name: "Fried Chicken", category: .friedChicken, confidence: 0.99, flavors: [.crispy])
        ]
        p4.location = PostLocationDTO(latitude: 32.7767, longitude: -96.7970, cityName: "Dallas", stateName: "TX")
        p4.restaurant = RestaurantDTO(name: "Gus's World Famous Fried Chicken", city: "Dallas", state: "TX", cuisineTypes: ["Fried Chicken", "Soul Food"])
        context.insert(p4)

        // Mia - Houston Spicy Chicken
        let p5 = Post(
            authorId: mia.id,
            authorUsername: mia.username,
            authorDisplayName: mia.displayName,
            caption: "Hattie B's Hot Chicken just landed in Houston and I'm DONE 🌶️🔥 Level: Shut the Cluck Up. Do not order unless you're ready. #SpicyFriedChicken #Houston",
            timestamp: Date().addingTimeInterval(-3600 * 8),
            likes: 4412
        )
        p5.tags = [
            FoodTagDTO(name: "Hot Chicken", category: .friedChicken, confidence: 0.99, flavors: [.spicy, .crispy, .savory]),
            FoodTagDTO(name: "Nashville Style", category: .friedChicken, confidence: 0.90, flavors: [.spicy])
        ]
        p5.location = PostLocationDTO(latitude: 29.7604, longitude: -95.3698, cityName: "Houston", stateName: "TX")
        p5.restaurant = RestaurantDTO(name: "Hattie B's Hot Chicken", city: "Houston", state: "TX", cuisineTypes: ["Fried Chicken", "Hot Chicken"])
        context.insert(p5)

        // Mia - Texas Tacos
        let p6 = Post(
            authorId: mia.id,
            authorUsername: mia.username,
            authorDisplayName: mia.displayName,
            caption: "Breakfast tacos from Juan in a Million. The Don Juan is 3 eggs, cheese, potato, and all the love 😭❤️ #Tacos #Austin",
            timestamp: Date().addingTimeInterval(-3600 * 24 * 3),
            likes: 2891
        )
        p6.tags = [FoodTagDTO(name: "Breakfast Tacos", category: .tacos, confidence: 0.96, flavors: [.savory, .creamy])]
        p6.location = PostLocationDTO(latitude: 30.2500, longitude: -97.7233, cityName: "Austin", stateName: "TX")
        p6.restaurant = RestaurantDTO(name: "Juan in a Million", city: "Austin", state: "TX", cuisineTypes: ["Tacos", "Tex-Mex"])
        context.insert(p6)

        // Jay - LA Burger
        let p7 = Post(
            authorId: jay.id,
            authorUsername: jay.username,
            authorDisplayName: jay.displayName,
            caption: "Animal-style double-double from In-N-Out. A religion. Not a fast food. #Burger #LosAngeles",
            timestamp: Date().addingTimeInterval(-3600 * 12),
            likes: 8202
        )
        p7.tags = [
            FoodTagDTO(name: "Smash Burger", category: .burger, confidence: 0.95, flavors: [.savory, .umami, .creamy]),
            FoodTagDTO(name: "Cheeseburger", category: .burger, confidence: 0.99, flavors: [.savory])
        ]
        p7.location = PostLocationDTO(latitude: 34.0522, longitude: -118.2437, cityName: "Los Angeles", stateName: "CA")
        p7.restaurant = RestaurantDTO(name: "In-N-Out Burger", city: "Los Angeles", state: "CA", cuisineTypes: ["Burger", "Fast Food"])
        context.insert(p7)
    }

    // MARK: - CRUD helpers

    func currentUser() -> User? {
        let descriptor = FetchDescriptor<User>(predicate: #Predicate { $0.isCurrentUser == true })
        return try? context.fetch(descriptor).first
    }

    func fetchPosts(for userId: UUID) -> [Post] {
        let descriptor = FetchDescriptor<Post>(
            predicate: #Predicate { $0.authorId == userId },
            sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    func fetchAllPosts() -> [Post] {
        let descriptor = FetchDescriptor<Post>(sortBy: [SortDescriptor(\.timestamp, order: .reverse)])
        return (try? context.fetch(descriptor)) ?? []
    }

    func fetchUser(by id: UUID) -> User? {
        let descriptor = FetchDescriptor<User>(predicate: #Predicate { $0.id == id })
        return try? context.fetch(descriptor).first
    }

    func fetchUser(username: String) -> User? {
        let descriptor = FetchDescriptor<User>(predicate: #Predicate { $0.username == username })
        return try? context.fetch(descriptor).first
    }

    func fetchAllUsers() -> [User] {
        let descriptor = FetchDescriptor<User>(sortBy: [SortDescriptor(\.followersCount, order: .reverse)])
        return (try? context.fetch(descriptor)) ?? []
    }

    func save() {
        try? context.save()
    }
}
