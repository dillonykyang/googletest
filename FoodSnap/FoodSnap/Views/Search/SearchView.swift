import SwiftUI

struct SearchView: View {

    @StateObject private var vm = SearchViewModel()
    @FocusState private var isSearchFocused: Bool
    @State private var selectedAuthorId: UUID?
    @State private var showProfile = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchBar
                scopeSelector
                Divider()

                if vm.queryText.isEmpty {
                    discoverContent
                } else {
                    resultsContent
                }
            }
            .navigationTitle("Search")
            .navigationBarTitleDisplayMode(.inline)
        }
        .sheet(isPresented: $showProfile) {
            if let uid = selectedAuthorId { ProfileView(userId: uid) }
        }
    }

    // MARK: - Search bar

    private var searchBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField("e.g. best spicy fried chicken in Texas", text: $vm.queryText)
                    .focused($isSearchFocused)
                    .submitLabel(.search)
                    .onSubmit { Task { await vm.search() } }
                if !vm.queryText.isEmpty {
                    Button { vm.queryText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(10)
            .background(Color(.systemFill), in: RoundedRectangle(cornerRadius: 12))

            if isSearchFocused {
                Button("Cancel") {
                    vm.queryText = ""
                    isSearchFocused = false
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .animation(.easeInOut(duration: 0.2), value: isSearchFocused)
    }

    // MARK: - Scope picker

    private var scopeSelector: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(SearchQuery.SearchScope.allCases, id: \.self) { scope in
                    Button {
                        vm.scope = scope
                        if !vm.queryText.isEmpty {
                            Task { await vm.search() }
                        }
                    } label: {
                        Label(scope.rawValue, systemImage: scopeIcon(scope))
                            .font(.caption.bold())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                Capsule().fill(vm.scope == scope
                                    ? Color.accentColor
                                    : Color(.systemFill))
                            )
                            .foregroundColor(vm.scope == scope ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 8)
        }
    }

    // MARK: - Discovery (no query)

    private var discoverContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // AI search hint
                aiHintCard

                // Suggested queries
                VStack(alignment: .leading, spacing: 12) {
                    sectionHeader("Try searching for…", icon: "lightbulb.fill", color: .yellow)
                    ForEach(vm.suggestedQueries, id: \.self) { q in
                        Button { vm.applySuggestion(q) } label: {
                            HStack {
                                Image(systemName: "magnifyingglass")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Text(q)
                                    .font(.subheadline)
                                    .foregroundColor(.primary)
                                Spacer()
                                Image(systemName: "arrow.up.left")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .padding(.horizontal)
                        }
                        .buttonStyle(.plain)
                        Divider().padding(.leading)
                    }
                }

                // Trending
                VStack(alignment: .leading, spacing: 12) {
                    sectionHeader("Trending Now", icon: "flame.fill", color: .red)
                    LazyVGrid(columns: [.init(.flexible()), .init(.flexible())], spacing: 12) {
                        ForEach(vm.trendingFoods) { item in
                            Button {
                                vm.applySuggestion(item.label)
                            } label: {
                                TrendingCard(item: item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)
                }
            }
            .padding(.top, 12)
            .padding(.bottom, 100)
        }
    }

    // MARK: - Search results

    private var resultsContent: some View {
        VStack(spacing: 0) {
            // Intent banner
            if let intent = vm.parsedIntent {
                intentBanner(intent)
                Divider()
            }

            if vm.isSearching {
                searchingIndicator
            } else if vm.results.isEmpty {
                noResultsView
            } else {
                sortBar
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(vm.results) { result in
                            SearchResultRow(result: result) {
                                selectedAuthorId = result.post.authorId
                                showProfile = true
                            }
                        }
                    }
                    .padding(.bottom, 100)
                }
            }
        }
    }

    private func intentBanner(_ intent: ParsedSearchIntent) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles")
                .foregroundColor(.purple)
            Text(intent.explanation)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .lineLimit(2)
            Spacer()
            Text("\(vm.results.count) results")
                .font(.caption.bold())
                .foregroundColor(.accentColor)
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(Color(.systemFill).opacity(0.5))
    }

    private var sortBar: some View {
        HStack {
            Text("\(vm.results.count) results")
                .font(.caption)
                .foregroundColor(.secondary)
            Spacer()
            Menu {
                ForEach(SearchQuery.SearchSortOrder.allCases, id: \.self) { order in
                    Button {
                        vm.sortBy = order
                        Task { await vm.search() }
                    } label: {
                        if vm.sortBy == order {
                            Label(order.rawValue, systemImage: "checkmark")
                        } else {
                            Text(order.rawValue)
                        }
                    }
                }
            } label: {
                Label(vm.sortBy.rawValue, systemImage: "arrow.up.arrow.down")
                    .font(.caption.bold())
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 6)
    }

    private var searchingIndicator: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Searching with AI…")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.top, 60)
    }

    private var noResultsView: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "magnifyingglass.circle")
                .font(.system(size: 56))
                .foregroundColor(.secondary.opacity(0.4))
            Text("No results found")
                .font(.title3.bold())
            Text("Try a different query or broaden your scope.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
        }
    }

    private var aiHintCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "wand.and.sparkles")
                .font(.title2)
                .foregroundColor(.purple)
                .frame(width: 36)
            VStack(alignment: .leading, spacing: 3) {
                Text("AI-Powered Search")
                    .font(.subheadline.bold())
                Text("Ask naturally: \"best crispy fried chicken in Seattle\" or \"what did alice_eats post about ramen?\"")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.purple.opacity(0.08))
        )
        .padding(.horizontal)
    }

    // MARK: - Helpers

    private func sectionHeader(_ title: String, icon: String, color: Color) -> some View {
        Label(title, systemImage: icon)
            .font(.headline)
            .foregroundColor(color)
            .padding(.horizontal)
    }

    private func scopeIcon(_ scope: SearchQuery.SearchScope) -> String {
        switch scope {
        case .everyone:  return "globe"
        case .following: return "person.2.fill"
        case .myself:    return "person.fill"
        case .nearMe:    return "location.fill"
        }
    }
}

// MARK: - Trending card

struct TrendingCard: View {
    let item: SearchViewModel.TrendingItem

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(item.emoji)
                .font(.system(size: 32))
            Text(item.label)
                .font(.subheadline.bold())
                .lineLimit(1)
            Text("\(item.postCount.formattedCompact) posts")
                .font(.caption)
                .foregroundColor(.secondary)
            if let loc = item.location {
                Text(loc)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
    }
}

// MARK: - Search result row

struct SearchResultRow: View {
    let result: SearchResult
    var onAuthorTap: (() -> Void)? = nil

    var body: some View {
        PostCardView(post: result.post, onLike: nil, onAuthorTap: onAuthorTap)
            .overlay(alignment: .topTrailing) {
                if result.relevanceScore > 0.1 {
                    Text(String(format: "%.0f%%", result.relevanceScore * 100))
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.accentColor))
                        .foregroundColor(.white)
                        .padding(10)
                }
            }
    }
}

// MARK: - Number formatting

extension Int {
    var formattedCompact: String {
        if self >= 1_000_000 { return String(format: "%.1fM", Double(self) / 1_000_000) }
        if self >= 1_000     { return String(format: "%.1fK", Double(self) / 1_000) }
        return "\(self)"
    }
}
