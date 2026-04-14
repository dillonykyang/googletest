import SwiftUI

struct ProfileView: View {

    var userId: UUID? = nil   // nil = current user
    @StateObject private var vm = ProfileViewModel()
    @Environment(\.dismiss) private var dismiss
    @State private var showEditSheet = false
    @State private var gridColumns   = 3

    private let gridItem = GridItem(.flexible(), spacing: 2)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    headerSection
                    statsRow
                    if !(vm.user?.specialties ?? []).isEmpty {
                        specialtiesSection
                    }
                    Divider().padding(.vertical, 8)
                    postGrid
                }
            }
            .navigationTitle(vm.user?.handle ?? "@profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if vm.isCurrentUser {
                        Button { showEditSheet = true } label: {
                            Image(systemName: "square.and.pencil")
                        }
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    if userId != nil {
                        Button { dismiss() } label: {
                            Image(systemName: "xmark")
                        }
                    }
                }
            }
            .sheet(isPresented: $showEditSheet) {
                EditProfileSheet(vm: vm)
            }
        }
        .task { vm.load(userId: userId) }
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(spacing: 14) {
            // Avatar
            ZStack {
                Circle()
                    .fill(avatarGradient)
                    .frame(width: 90, height: 90)
                Text(vm.user?.displayName.prefix(1) ?? "?")
                    .font(.system(size: 40, weight: .bold))
                    .foregroundColor(.white)
            }
            .padding(.top, 20)

            VStack(spacing: 4) {
                Text(vm.user?.displayName ?? "")
                    .font(.title2.bold())

                if let loc = vm.user?.locationDisplay {
                    Label(loc, systemImage: "location.fill")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                if let bio = vm.user?.bio, !bio.isEmpty {
                    Text(bio)
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
            }

            // Follow / Edit button
            if vm.isCurrentUser {
                Button { showEditSheet = true } label: {
                    Text("Edit Profile")
                        .font(.subheadline.bold())
                        .frame(minWidth: 140)
                }
                .buttonStyle(.bordered)
                .controlSize(.regular)
            } else {
                Button { vm.toggleFollow() } label: {
                    Text(vm.isFollowing ? "Following" : "Follow")
                        .font(.subheadline.bold())
                        .frame(minWidth: 120)
                }
                .buttonStyle(vm.isFollowing ? .bordered : .borderedProminent)
                .controlSize(.regular)
                .animation(.easeInOut, value: vm.isFollowing)
            }
        }
    }

    // MARK: - Stats

    private var statsRow: some View {
        HStack {
            statItem(label: "Posts",     value: vm.user?.postsCount ?? 0)
            Divider().frame(height: 28)
            statItem(label: "Followers", value: vm.user?.followersCount ?? 0)
            Divider().frame(height: 28)
            statItem(label: "Following", value: vm.user?.followingCount ?? 0)
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 30)
    }

    private func statItem(label: String, value: Int) -> some View {
        VStack(spacing: 3) {
            Text(value.formattedCompact)
                .font(.title3.bold())
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Specialties

    private var specialtiesSection: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(vm.user?.specialties ?? [], id: \.self) { specialty in
                    if let cat = FoodCategory.allCases.first(where: { $0.rawValue == specialty }) {
                        Label(specialty, systemImage: "")
                            .font(.caption.bold())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Color.accentColor.opacity(0.12)))
                            .overlay(
                                Capsule().stroke(Color.accentColor.opacity(0.3), lineWidth: 1)
                            )
                            .foregroundColor(.accentColor)
                    } else {
                        Text(specialty)
                            .font(.caption.bold())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Color.accentColor.opacity(0.12)))
                            .foregroundColor(.accentColor)
                    }
                }
            }
            .padding(.horizontal)
        }
        .padding(.bottom, 8)
    }

    // MARK: - Post grid

    private var postGrid: some View {
        Group {
            if vm.posts.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "camera.circle")
                        .font(.system(size: 56))
                        .foregroundColor(.secondary.opacity(0.3))
                    Text("No posts yet")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 40)
            } else {
                LazyVGrid(columns: Array(repeating: gridItem, count: gridColumns), spacing: 2) {
                    ForEach(vm.posts) { post in
                        GridThumbnail(post: post)
                    }
                }
                .padding(.top, 2)
            }
        }
    }

    private var avatarGradient: LinearGradient {
        let colors: [[Color]] = [
            [.orange, .pink], [.blue, .purple], [.green, .teal],
            [.red, .orange], [.indigo, .cyan]
        ]
        let pick = abs((vm.user?.username ?? "").hashValue) % colors.count
        return LinearGradient(colors: colors[pick], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

// MARK: - Grid thumbnail

struct GridThumbnail: View {
    let post: Post

    var body: some View {
        GeometryReader { geo in
            Group {
                if let data = post.imageData, let img = UIImage(data: data) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        LinearGradient(
                            colors: [.orange.opacity(0.4), .pink.opacity(0.4)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                        if let tag = post.primaryTag {
                            Text(tag.emoji).font(.title)
                        }
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.width)
            .clipped()
            .overlay(alignment: .bottomLeading) {
                if let tag = post.primaryTag {
                    Text(tag.emoji)
                        .font(.caption)
                        .padding(4)
                        .background(Color.black.opacity(0.4))
                        .cornerRadius(4)
                        .padding(4)
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

// MARK: - Edit profile sheet

struct EditProfileSheet: View {
    @ObservedObject var vm: ProfileViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var bio   = ""
    @State private var city  = ""
    @State private var state = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Bio") {
                    TextEditor(text: $bio)
                        .frame(minHeight: 80)
                }
                Section("Location") {
                    TextField("City", text: $city)
                    TextField("State (e.g. WA)", text: $state)
                }
            }
            .navigationTitle("Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        vm.updateBio(bio)
                        vm.updateLocation(city: city, state: state)
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            bio   = vm.user?.bio              ?? ""
            city  = vm.user?.locationCity     ?? ""
            state = vm.user?.locationState    ?? ""
        }
    }
}
