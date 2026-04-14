import Foundation
import UIKit
import CoreLocation

@MainActor
final class TaggingViewModel: ObservableObject {

    enum State {
        case idle
        case analyzing      // Vision + location running
        case generatingCaption
        case ready
        case saving
        case saved
        case error(String)
    }

    @Published var state: State = .idle
    @Published var detectedTags: [FoodTagDTO] = []
    @Published var suggestedCaption: String = ""
    @Published var editedCaption: String = ""
    @Published var location: PostLocationDTO?
    @Published var restaurant: RestaurantDTO?
    @Published var recognizedText: [String] = []
    @Published var selectedFlavors: Set<String> = []
    @Published var customTag: String = ""
    @Published var showRestaurantEditor = false

    // Image being processed
    var image: UIImage?
    var imageData: Data?

    // MARK: - Analyse photo

    func analyzePhoto(_ image: UIImage) async {
        self.image = image
        self.imageData = image.jpegData(compressionQuality: 0.85)
        state = .analyzing

        async let tagsTask     = VisionService.classify(image: image)
        async let textTask     = VisionService.recognizeText(image: image)
        async let locationTask = fetchLocation(imageData: imageData)

        let (tags, texts, loc) = await (
            (try? tagsTask) ?? VisionService_fallback,
            textTask,
            locationTask
        )

        detectedTags    = tags
        recognizedText  = texts
        location        = loc

        // Try to infer restaurant from OCR text
        restaurant = inferRestaurant(from: texts, location: loc)

        // Extract flavors from tags
        let allFlavors = tags.flatMap { $0.flavors }
        selectedFlavors = Set(allFlavors)

        // Generate caption
        state = .generatingCaption
        let caption = await CaptionService.shared.generateCaption(
            tags: tags,
            restaurantName: restaurant?.name,
            location: loc
        )
        suggestedCaption = caption
        editedCaption    = caption
        state = .ready
    }

    // MARK: - Tag editing

    func removeTag(_ tag: FoodTagDTO) {
        detectedTags.removeAll { $0.id == tag.id }
    }

    func addCustomTag() {
        guard !customTag.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let tag = FoodTagDTO(
            name: customTag.trimmingCharacters(in: .whitespaces).capitalized,
            category: .other,
            confidence: 1.0,
            flavors: Array(selectedFlavors).compactMap { FlavorProfile(rawValue: $0) }
        )
        detectedTags.append(tag)
        customTag = ""
    }

    func toggleFlavor(_ flavor: String) {
        if selectedFlavors.contains(flavor) {
            selectedFlavors.remove(flavor)
        } else {
            selectedFlavors.insert(flavor)
        }
    }

    // MARK: - Save post

    func savePost(for userId: UUID, username: String, displayName: String) async {
        state = .saving
        guard let data = imageData else {
            state = .error("No image to save")
            return
        }

        let store = DataStore.shared
        let post = Post(
            authorId: userId,
            authorUsername: username,
            authorDisplayName: displayName,
            imageData: data,
            caption: editedCaption.isEmpty ? suggestedCaption : editedCaption,
            likes: 0
        )

        // Apply selected flavors to top tag
        var finalTags = detectedTags
        if !selectedFlavors.isEmpty, var top = finalTags.first {
            top = FoodTagDTO(
                id: top.id,
                name: top.name,
                category: FoodCategory(rawValue: top.category) ?? .other,
                confidence: top.confidence,
                flavors: Array(selectedFlavors).compactMap { FlavorProfile(rawValue: $0) }
            )
            finalTags[0] = top
        }

        post.tags       = finalTags
        post.location   = location
        post.restaurant = restaurant

        store.context.insert(post)

        // Update post count on user
        let fetchDesc = FetchDescriptor<User>(predicate: #Predicate { $0.id == userId })
        if let user = try? store.context.fetch(fetchDesc).first {
            user.postsCount += 1
        }
        store.save()

        state = .saved
    }

    // MARK: - Helpers

    private func fetchLocation(imageData: Data?) async -> PostLocationDTO? {
        // 1. Try EXIF
        if let data = imageData {
            let meta = MetadataService.extract(from: data)
            if let loc = meta.location {
                let dto = await LocationService.shared.reverseGeocode(loc)
                return dto
            }
        }
        // 2. Fall back to current GPS
        do {
            let loc = try await LocationService.shared.fetchCurrentLocation()
            return await LocationService.shared.reverseGeocode(loc)
        } catch {
            return nil
        }
    }

    private func inferRestaurant(from texts: [String], location: PostLocationDTO?) -> RestaurantDTO? {
        // Heuristic: look for proper-noun-ish text near the top of OCR results
        // A real implementation would query a Places API here
        let candidates = texts.filter {
            $0.count > 3 && $0.count < 50
            && $0.first?.isUppercase == true
            && !$0.hasPrefix("http")
        }
        guard let name = candidates.first else { return nil }
        return RestaurantDTO(
            name: name,
            city: location?.cityName,
            state: location?.stateName,
            cuisineTypes: []
        )
    }
}

// Fallback used when Vision throws
private let VisionService_fallback: [FoodTagDTO] = [
    FoodTagDTO(name: "Food", category: .other, confidence: 0.5)
]
