import Foundation

/// Sends a natural language search query to Claude (Anthropic API) and returns
/// a ParsedSearchIntent — which the local DataStore then uses to filter Posts.
///
/// The API key is read from the environment or Info.plist key `ANTHROPIC_API_KEY`.
/// All post data stays on-device; only the query string is sent to the API.
final class LLMSearchService {

    static let shared = LLMSearchService()
    private init() {}

    // MARK: - Configuration

    private var apiKey: String {
        // 1. App Info.plist (set via Xcode build settings / xcconfig)
        if let key = Bundle.main.object(forInfoDictionaryKey: "ANTHROPIC_API_KEY") as? String,
           !key.isEmpty, key != "$(ANTHROPIC_API_KEY)" {
            return key
        }
        // 2. Environment variable (useful for development)
        if let key = ProcessInfo.processInfo.environment["ANTHROPIC_API_KEY"], !key.isEmpty {
            return key
        }
        return ""
    }

    private let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    private let model    = "claude-opus-4-6"  // most capable for nuanced food queries

    // MARK: - Parse intent from natural language query

    /// Returns a ParsedSearchIntent describing the food, location, person, etc.
    /// Falls back to a basic keyword-split if no API key is configured.
    func parseIntent(from query: String) async -> ParsedSearchIntent {
        guard !apiKey.isEmpty else {
            return localFallbackParse(query: query)
        }
        do {
            return try await callClaude(query: query)
        } catch {
            print("[LLMSearchService] Claude call failed: \(error). Falling back to local parse.")
            return localFallbackParse(query: query)
        }
    }

    // MARK: - Claude API call

    private func callClaude(query: String) async throws -> ParsedSearchIntent {
        let systemPrompt = """
        You are a food search query parser for a social media app called FoodSnap.
        Given a user's natural language search query, extract structured information.

        Respond with ONLY a valid JSON object (no markdown, no explanation) with these fields:
        {
          "foodType": string or null,       // e.g. "fried chicken", "ramen", "burger"
          "dishName": string or null,       // specific dish e.g. "Nashville hot chicken"
          "flavors": [string],              // e.g. ["spicy", "crispy", "smoky"]
          "location": string or null,       // city name e.g. "Seattle"
          "state": string or null,          // state e.g. "Texas", "WA"
          "person": string or null,         // @username if mentioned
          "isPersonalSearch": boolean,      // true if "my posts", "I posted", "mine"
          "isSelf": boolean,                // true if "myself", "my own"
          "qualityDescriptor": string or null, // "best", "most popular", "hidden gem"
          "explanation": string             // 1-sentence human summary of what was understood
        }

        Examples:
        "best spicy fried chicken in Texas" →
          { "foodType": "fried chicken", "flavors": ["spicy"], "state": "Texas",
            "qualityDescriptor": "best", "isPersonalSearch": false, "isSelf": false,
            "explanation": "Looking for the best spicy fried chicken posts from Texas" }

        "show me what alice_eats posted about ramen in Seattle" →
          { "foodType": "ramen", "location": "Seattle", "person": "alice_eats",
            "isPersonalSearch": false, "isSelf": false,
            "explanation": "Posts by alice_eats featuring ramen in Seattle" }

        "my BBQ posts" →
          { "foodType": "BBQ", "isPersonalSearch": true, "isSelf": true,
            "explanation": "Your own BBQ posts" }
        """

        let requestBody: [String: Any] = [
            "model": model,
            "max_tokens": 512,
            "system": systemPrompt,
            "messages": [
                ["role": "user", "content": query]
            ]
        ]

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
        request.timeoutInterval = 15

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw LLMError.badResponse((response as? HTTPURLResponse)?.statusCode ?? -1)
        }

        // Parse Claude response envelope
        let envelope = try JSONDecoder().decode(AnthropicResponse.self, from: data)
        guard let text = envelope.content.first?.text else {
            throw LLMError.emptyContent
        }

        // Decode the inner JSON intent
        guard let jsonData = text.data(using: .utf8) else {
            throw LLMError.parseError(text)
        }
        return try JSONDecoder().decode(ParsedSearchIntent.self, from: jsonData)
    }

    // MARK: - Local fallback (no API key required)

    func localFallbackParse(query: String) -> ParsedSearchIntent {
        let lower = query.lowercased()

        var foodType: String? = nil
        var flavors: [String] = []
        var location: String? = nil
        var state: String? = nil
        var person: String? = nil
        var isPersonal = false
        var qualityDescriptor: String? = nil

        // Food types
        let foodKeywords: [(keyword: String, type: String)] = [
            ("fried chicken", "fried chicken"), ("hot chicken", "fried chicken"),
            ("nashville", "fried chicken"), ("ramen", "ramen"), ("burger", "burger"),
            ("pizza", "pizza"), ("sushi", "sushi"), ("taco", "tacos"),
            ("bbq", "bbq"), ("brisket", "bbq"), ("ribs", "bbq"),
            ("pasta", "pasta"), ("seafood", "seafood"), ("salad", "salad"),
            ("sandwich", "sandwich"), ("dim sum", "dim sum"), ("dumpling", "dim sum")
        ]
        for item in foodKeywords {
            if lower.contains(item.keyword) { foodType = item.type; break }
        }

        // Flavors
        if lower.contains("spicy") || lower.contains("hot")  { flavors.append("spicy") }
        if lower.contains("sweet")                            { flavors.append("sweet") }
        if lower.contains("smoky") || lower.contains("smoke") { flavors.append("smoky") }
        if lower.contains("crispy") || lower.contains("crunchy") { flavors.append("crispy") }
        if lower.contains("creamy")                           { flavors.append("creamy") }

        // Quality descriptors
        for q in ["best", "most popular", "top", "hidden gem", "underrated"] {
            if lower.contains(q) { qualityDescriptor = q; break }
        }

        // States
        let stateMap: [String: String] = [
            "texas": "TX", "tx": "TX", "washington": "WA", "wa": "WA",
            "california": "CA", "ca": "CA", "new york": "NY", "ny": "NY",
            "florida": "FL", "fl": "FL", "illinois": "IL", "il": "IL"
        ]
        for (key, abbr) in stateMap {
            if lower.contains(key) { state = abbr; break }
        }

        // Cities
        let cities = ["seattle", "austin", "dallas", "houston", "los angeles", "new york",
                      "chicago", "miami", "denver", "portland", "nashville", "atlanta"]
        for city in cities {
            if lower.contains(city) { location = city.capitalized; break }
        }

        // Person (@username)
        if let range = query.range(of: "@\\w+", options: .regularExpression) {
            person = String(query[range]).replacingOccurrences(of: "@", with: "")
        }

        // Personal search
        if lower.contains("my posts") || lower.contains("i posted") || lower.contains("mine")
            || lower.contains("myself") {
            isPersonal = true
        }

        let explanation: String = {
            var parts: [String] = []
            if let q = qualityDescriptor { parts.append(q.capitalized) }
            if let f = foodType { parts.append(f) }
            if !flavors.isEmpty { parts.append("(\(flavors.joined(separator: ", ")))") }
            if let l = location { parts.append("in \(l)") }
            else if let s = state { parts.append("in \(s)") }
            if let p = person { parts.append("by @\(p)") }
            return parts.isEmpty ? "Searching: \(query)" : parts.joined(separator: " ")
        }()

        return ParsedSearchIntent(
            foodType: foodType,
            dishName: nil,
            flavors: flavors,
            location: location,
            state: state,
            person: person,
            isPersonalSearch: isPersonal,
            isSelf: isPersonal,
            qualityDescriptor: qualityDescriptor,
            explanation: explanation
        )
    }

    // MARK: - Errors

    enum LLMError: LocalizedError {
        case badResponse(Int)
        case emptyContent
        case parseError(String)

        var errorDescription: String? {
            switch self {
            case .badResponse(let code): return "Anthropic API returned HTTP \(code)"
            case .emptyContent:         return "No content in Claude response"
            case .parseError(let s):    return "Could not parse JSON: \(s)"
            }
        }
    }

    // MARK: - Anthropic response envelope

    private struct AnthropicResponse: Decodable {
        struct ContentBlock: Decodable {
            let type: String
            let text: String
        }
        let content: [ContentBlock]
    }
}
