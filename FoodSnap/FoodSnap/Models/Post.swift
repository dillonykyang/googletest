import Foundation
import SwiftData
import CoreLocation

@Model
final class Post {
    var id: UUID
    var authorId: UUID
    var authorUsername: String
    var authorDisplayName: String
    var imageData: Data?
    var caption: String
    var timestamp: Date
    var likes: Int
    var isLiked: Bool

    // Relationships stored as JSON-encoded data for SwiftData compatibility
    var tagsData: Data?
    var locationData: Data?
    var restaurantData: Data?

    init(
        id: UUID = UUID(),
        authorId: UUID,
        authorUsername: String,
        authorDisplayName: String,
        imageData: Data? = nil,
        caption: String = "",
        timestamp: Date = Date(),
        likes: Int = 0,
        isLiked: Bool = false
    ) {
        self.id = id
        self.authorId = authorId
        self.authorUsername = authorUsername
        self.authorDisplayName = authorDisplayName
        self.imageData = imageData
        self.caption = caption
        self.timestamp = timestamp
        self.likes = likes
        self.isLiked = isLiked
    }

    // MARK: - Computed helpers

    var tags: [FoodTagDTO] {
        get {
            guard let data = tagsData else { return [] }
            return (try? JSONDecoder().decode([FoodTagDTO].self, from: data)) ?? []
        }
        set {
            tagsData = try? JSONEncoder().encode(newValue)
        }
    }

    var location: PostLocationDTO? {
        get {
            guard let data = locationData else { return nil }
            return try? JSONDecoder().decode(PostLocationDTO.self, from: data)
        }
        set {
            locationData = try? JSONEncoder().encode(newValue)
        }
    }

    var restaurant: RestaurantDTO? {
        get {
            guard let data = restaurantData else { return nil }
            return try? JSONDecoder().decode(RestaurantDTO.self, from: data)
        }
        set {
            restaurantData = try? JSONEncoder().encode(newValue)
        }
    }

    /// Human-readable location string for feed display
    var locationDisplay: String? {
        if let r = restaurant { return r.name }
        return location?.displayName
    }

    /// Primary food tag name
    var primaryTag: FoodTagDTO? {
        tags.max(by: { $0.confidence < $1.confidence })
    }
}

// MARK: - Value-type DTOs (Codable, for JSON storage)

struct PostLocationDTO: Codable {
    var latitude: Double
    var longitude: Double
    var cityName: String?
    var stateName: String?
    var countryName: String?

    var displayName: String {
        [cityName, stateName].compactMap { $0 }.joined(separator: ", ")
    }
}

struct RestaurantDTO: Codable {
    var name: String
    var address: String?
    var city: String?
    var state: String?
    var cuisineTypes: [String]
    var latitude: Double?
    var longitude: Double?
}

struct FoodTagDTO: Codable, Identifiable, Hashable {
    var id: UUID
    var name: String
    var category: String       // FoodCategory rawValue
    var confidence: Double
    var flavors: [String]      // FlavorProfile rawValues
    var emoji: String

    init(
        id: UUID = UUID(),
        name: String,
        category: FoodCategory,
        confidence: Double,
        flavors: [FlavorProfile] = [],
        emoji: String? = nil
    ) {
        self.id = id
        self.name = name
        self.category = category.rawValue
        self.confidence = confidence
        self.flavors = flavors.map(\.rawValue)
        self.emoji = emoji ?? category.emoji
    }
}

// MARK: - Food enumerations

enum FoodCategory: String, Codable, CaseIterable {
    case friedChicken   = "Fried Chicken"
    case burger         = "Burger"
    case pizza          = "Pizza"
    case sushi          = "Sushi"
    case tacos          = "Tacos"
    case bbq            = "BBQ"
    case seafood        = "Seafood"
    case pasta          = "Pasta"
    case salad          = "Salad"
    case dessert        = "Dessert"
    case beverage       = "Beverage"
    case sandwich       = "Sandwich"
    case ramen          = "Ramen"
    case dimSum         = "Dim Sum"
    case other          = "Other"

    var emoji: String {
        switch self {
        case .friedChicken: return "🍗"
        case .burger:       return "🍔"
        case .pizza:        return "🍕"
        case .sushi:        return "🍣"
        case .tacos:        return "🌮"
        case .bbq:          return "🥩"
        case .seafood:      return "🦞"
        case .pasta:        return "🍝"
        case .salad:        return "🥗"
        case .dessert:      return "🍰"
        case .beverage:     return "🥤"
        case .sandwich:     return "🥪"
        case .ramen:        return "🍜"
        case .dimSum:       return "🥟"
        case .other:        return "🍽️"
        }
    }
}

enum FlavorProfile: String, Codable, CaseIterable {
    case spicy   = "Spicy"
    case sweet   = "Sweet"
    case savory  = "Savory"
    case sour    = "Sour"
    case salty   = "Salty"
    case umami   = "Umami"
    case bitter  = "Bitter"
    case smoky   = "Smoky"
    case creamy  = "Creamy"
    case crispy  = "Crispy"
    case tangy   = "Tangy"

    var emoji: String {
        switch self {
        case .spicy:  return "🌶️"
        case .sweet:  return "🍯"
        case .savory: return "🧂"
        case .sour:   return "🍋"
        case .salty:  return "🧂"
        case .umami:  return "✨"
        case .bitter: return "☕"
        case .smoky:  return "💨"
        case .creamy: return "🥛"
        case .crispy: return "🔥"
        case .tangy:  return "🫙"
        }
    }
}
