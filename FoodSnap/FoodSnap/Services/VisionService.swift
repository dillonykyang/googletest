import Foundation
import Vision
import UIKit

/// Uses Apple Vision framework to classify food in a UIImage.
/// Returns FoodTagDTOs sorted by confidence.
struct VisionService {

    // Food-related Vision labels (subset of 1000-class ImageNet taxonomy)
    private static let foodLabels: Set<String> = [
        "fried chicken", "chicken", "pizza", "burger", "hamburger", "cheeseburger",
        "sushi", "sashimi", "ramen", "noodles", "pasta", "spaghetti",
        "taco", "burrito", "sandwich", "hot dog", "french fries",
        "salad", "steak", "ribs", "brisket", "barbecue", "bbq",
        "ice cream", "cake", "pie", "dessert", "donut", "cookie",
        "soup", "chowder", "dim sum", "dumpling", "spring roll",
        "seafood", "shrimp", "lobster", "crab", "fish",
        "pancakes", "waffle", "eggs", "bacon",
        "food", "dish", "meal", "cuisine", "plate"
    ]

    // MARK: - Classify image

    static func classify(image: UIImage) async throws -> [FoodTagDTO] {
        guard let cgImage = image.cgImage else {
            return fallbackTags()
        }

        return try await withCheckedThrowingContinuation { continuation in
            let request = VNClassifyImageRequest { request, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }
                let results = (request.results as? [VNClassificationObservation]) ?? []
                let tags = buildTags(from: results)
                continuation.resume(returning: tags.isEmpty ? fallbackTags() : tags)
            }

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    // MARK: - Also run text recognition (for restaurant signs, menus)

    static func recognizeText(image: UIImage) async -> [String] {
        guard let cgImage = image.cgImage else { return [] }
        return await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { request, _ in
                let observations = request.results as? [VNRecognizedTextObservation] ?? []
                let strings = observations.compactMap { $0.topCandidates(1).first?.string }
                continuation.resume(returning: strings)
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([request])
        }
    }

    // MARK: - Build FoodTagDTOs from Vision observations

    private static func buildTags(from results: [VNClassificationObservation]) -> [FoodTagDTO] {
        var tags: [FoodTagDTO] = []
        for obs in results.prefix(20) {
            let label = obs.identifier.lowercased()
            guard obs.confidence > 0.05 else { continue }

            // Check if label matches food domain
            let isFoodRelated = foodLabels.contains(where: { label.contains($0) })
            guard isFoodRelated else { continue }

            let category = mapCategory(label: label)
            let flavors  = inferFlavors(label: label)
            let tag = FoodTagDTO(
                name: obs.identifier.capitalized,
                category: category,
                confidence: Double(obs.confidence),
                flavors: flavors
            )
            tags.append(tag)
        }
        return tags.sorted { $0.confidence > $1.confidence }
    }

    private static func mapCategory(label: String) -> FoodCategory {
        switch true {
        case label.contains("chicken"), label.contains("fried chicken"):
            return .friedChicken
        case label.contains("burger"), label.contains("hamburger"):
            return .burger
        case label.contains("pizza"):
            return .pizza
        case label.contains("sushi"), label.contains("sashimi"):
            return .sushi
        case label.contains("taco"), label.contains("burrito"):
            return .tacos
        case label.contains("bbq"), label.contains("brisket"), label.contains("ribs"):
            return .bbq
        case label.contains("pasta"), label.contains("spaghetti"), label.contains("noodle"):
            return .pasta
        case label.contains("ramen"):
            return .ramen
        case label.contains("salad"):
            return .salad
        case label.contains("seafood"), label.contains("shrimp"), label.contains("lobster"):
            return .seafood
        case label.contains("cake"), label.contains("dessert"), label.contains("ice cream"):
            return .dessert
        case label.contains("sandwich"), label.contains("hot dog"):
            return .sandwich
        case label.contains("dumpling"), label.contains("dim sum"):
            return .dimSum
        case label.contains("drink"), label.contains("beverage"), label.contains("coffee"):
            return .beverage
        default:
            return .other
        }
    }

    private static func inferFlavors(label: String) -> [FlavorProfile] {
        var flavors: [FlavorProfile] = []
        let l = label.lowercased()
        if l.contains("spicy") || l.contains("hot") || l.contains("chili") || l.contains("nashville") { flavors.append(.spicy) }
        if l.contains("sweet") || l.contains("honey") || l.contains("caramel") { flavors.append(.sweet) }
        if l.contains("smoky") || l.contains("smoked") || l.contains("bbq") { flavors.append(.smoky) }
        if l.contains("crispy") || l.contains("fried") || l.contains("crunchy") { flavors.append(.crispy) }
        if l.contains("creamy") || l.contains("cream") || l.contains("butter") { flavors.append(.creamy) }
        if l.contains("savory") || l.contains("umami") { flavors.append(.savory) }
        return flavors
    }

    // Fallback when Vision returns nothing food-related
    private static func fallbackTags() -> [FoodTagDTO] {
        [FoodTagDTO(name: "Food", category: .other, confidence: 0.5, flavors: [])]
    }
}
