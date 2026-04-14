import SwiftUI

struct FeedView: View {

    @StateObject private var vm = FeedViewModel()
    @State private var selectedAuthorId: UUID?
    @State private var showProfile = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                filterBar
                feedContent
            }
            .navigationTitle("FoodSnap")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    logoView
                }
            }
            .sheet(isPresented: $showProfile) {
                if let uid = selectedAuthorId {
                    ProfileView(userId: uid)
                }
            }
        }
        .task { vm.load() }
    }

    // MARK: - Filter bar

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(FeedViewModel.FeedFilter.allCases, id: \.self) { f in
                    Button {
                        vm.setFilter(f)
                    } label: {
                        Text(f.rawValue)
                            .font(.subheadline.bold())
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(
                                Capsule().fill(vm.filter == f ? Color.accentColor : Color(.systemFill))
                            )
                            .foregroundColor(vm.filter == f ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
        }
        .background(Color(.systemBackground))
        Divider()
    }

    // MARK: - Feed content

    @ViewBuilder
    private var feedContent: some View {
        if vm.isLoading {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if vm.posts.isEmpty {
            emptyState
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(vm.posts) { post in
                        PostCardView(post: post) {
                            vm.toggleLike(post: post)
                        } onAuthorTap: {
                            selectedAuthorId = post.authorId
                            showProfile = true
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            if post.authorId == vm.currentUser?.id {
                                Button(role: .destructive) {
                                    vm.deletePost(post)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 100)
            }
            .refreshable { vm.refresh() }
        }
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "fork.knife.circle")
                .font(.system(size: 72))
                .foregroundColor(.secondary.opacity(0.4))
            Text("Nothing here yet")
                .font(.title3.bold())
            Text(emptyStateMessage)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            Spacer()
        }
    }

    private var emptyStateMessage: String {
        switch vm.filter {
        case .forYou:    return "Snap your first food photo to get started."
        case .following: return "Follow some foodies to see their posts here."
        case .nearby:    return "No posts found near your current location."
        case .trending:  return "No posts have enough likes yet."
        }
    }

    private var logoView: some View {
        HStack(spacing: 4) {
            Image(systemName: "camera.macro.circle.fill")
                .foregroundColor(.accentColor)
                .font(.title3)
            Text("FoodSnap")
                .font(.headline.bold())
        }
    }
}
