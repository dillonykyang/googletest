import Foundation

/// Uses Claude to auto-generate a social caption from photo tags + location.
/// Called after tagging is complete so the user gets a suggested caption to edit.
final class CaptionService {

    static let shared = CaptionService()
    private init() {}

    private var apiKey: String {
        if let key = Bundle.main.object(forInfoDictionaryKey: "ANTHROPIC_API_KEY") as? String,
           !key.isEmpty, key != "$(ANTHROPIC_API_KEY)" { return key }
        if let key = ProcessInfo.processInfo.environment["ANTHROPIC_API_KEY"], !key.isEmpty { return key }
        return ""
    }

    private let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    private let model    = "claude-haiku-4-5-20251001" // fast + cheap for caption generation

    // MARK: - Generate caption

    func generateCaption(
        tags: [FoodTagDTO],
        restaurantName: String?,
        location: PostLocationDTO?
    ) async -> String {
        guard !apiKey.isEmpty else {
            return localFallbackCaption(tags: tags, restaurantName: restaurantName, location: location)
        }
        do {
            return try await callClaude(tags: tags, restaurantName: restaurantName, location: location)
        } catch {
            return localFallbackCaption(tags: tags, restaurantName: restaurantName, location: location)
        }
    }

    // MARK: - Claude call

    private func callClaude(
        tags: [FoodTagDTO],
        restaurantName: String?,
        location: PostLocationDTO?
    ) async throws -> String {

        let tagNames  = tags.map(\.name).joined(separator: ", ")
        let flavors   = tags.flatMap { $0.flavors }.map { $0 }.removingDuplicates().joined(separator: ", ")
        let restaurant = restaurantName ?? "an amazing spot"
        let place      = location?.displayName ?? ""

        let prompt = """
        Write a short, punchy social media caption (max 2 sentences + 3-5 relevant hashtags).
        Be enthusiastic but authentic. Don't use cringe phrases like "foodie heaven".

        Food detected: \(tagNames)
        Flavors: \(flavors.isEmpty ? "not specified" : flavors)
        Restaurant: \(restaurant)
        Location: \(place.isEmpty ? "not specified" : place)
        """

        let body: [String: Any] = [
            "model": model,
            "max_tokens": 200,
            "messages": [["role": "user", "content": prompt]]
        ]

        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        req.timeoutInterval = 10

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else { return "" }

        struct Envelope: Decodable {
            struct Block: Decodable { let type: String; let text: String }
            let content: [Block]
        }
        let envelope = try JSONDecoder().decode(Envelope.self, from: data)
        return envelope.content.first?.text.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    // MARK: - Local fallback

    func localFallbackCaption(
        tags: [FoodTagDTO],
        restaurantName: String?,
        location: PostLocationDTO?
    ) -> String {
        guard let top = tags.max(by: { $0.confidence < $1.confidence }) else {
            return "Another great find! 🍽️"
        }
        var parts: [String] = []

        let flavorStr = top.flavors.prefix(2).map { $0 }.joined(separator: " & ")
        if !flavorStr.isEmpty {
            parts.append("\(flavorStr.capitalized) \(top.name)")
        } else {
            parts.append(top.name)
        }

        if let r = restaurantName { parts.append("from \(r)") }
        if let city = location?.cityName { parts.append("in \(city)") }

        let tagLine = tags.prefix(3).map { "#\($0.name.replacingOccurrences(of: " ", with: ""))" }.joined(separator: " ")
        return parts.joined(separator: " ") + " \(top.emoji) " + tagLine
    }
}

extension Array where Element == String {
    func removingDuplicates() -> [String] {
        var seen = Set<String>()
        return filter { seen.insert($0).inserted }
    }
}
