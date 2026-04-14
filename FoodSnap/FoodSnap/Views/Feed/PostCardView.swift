import SwiftUI

struct PostCardView: View {

    let post: Post
    var onLike: (() -> Void)? = nil
    var onAuthorTap: (() -> Void)? = nil

    @State private var showFullCaption = false
    @State private var likeAnimating   = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            photoSection
            actionsRow
            captionSection
            metaRow
        }
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.06), radius: 8, x: 0, y: 2)
        .padding(.horizontal)
        .padding(.vertical, 6)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 10) {
            // Avatar
            Button { onAuthorTap?() } label: {
                Circle()
                    .fill(avatarGradient)
                    .frame(width: 38, height: 38)
                    .overlay(
                        Text(post.authorDisplayName.prefix(1))
                            .font(.headline.bold())
                            .foregroundColor(.white)
                    )
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 1) {
                Button { onAuthorTap?() } label: {
                    Text(post.authorDisplayName)
                        .font(.subheadline.bold())
                        .foregroundColor(.primary)
                }
                .buttonStyle(.plain)

                if let loc = post.locationDisplay {
                    HStack(spacing: 3) {
                        Image(systemName: "location.fill")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        Text(loc)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            Spacer()

            // Primary food tag badge
            if let tag = post.primaryTag {
                Text("\(tag.emoji) \(tag.name)")
                    .font(.caption.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.accentColor.opacity(0.12)))
                    .foregroundColor(.accentColor)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    // MARK: - Photo

    private var photoSection: some View {
        ZStack(alignment: .bottomLeading) {
            if let data = post.imageData, let img = UIImage(data: data) {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: 280)
                    .clipped()
            } else {
                placeholderPhoto
            }

            // Flavor chips
            let flavors = post.tags.flatMap { $0.flavors }.map { $0 }.removingDuplicates()
            if !flavors.isEmpty {
                HStack(spacing: 6) {
                    ForEach(flavors.prefix(3), id: \.self) { flavor in
                        if let fp = FlavorProfile(rawValue: flavor) {
                            Text("\(fp.emoji) \(fp.rawValue)")
                                .font(.caption2.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(Color.black.opacity(0.55)))
                                .foregroundColor(.white)
                        }
                    }
                }
                .padding(10)
            }
        }
    }

    private var placeholderPhoto: some View {
        ZStack {
            LinearGradient(colors: [.orange.opacity(0.3), .pink.opacity(0.3)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: "photo.fill")
                .font(.system(size: 48))
                .foregroundColor(.white.opacity(0.5))
        }
        .frame(maxWidth: .infinity)
        .frame(height: 280)
    }

    // MARK: - Actions

    private var actionsRow: some View {
        HStack(spacing: 20) {
            // Like
            Button {
                likeAnimating = true
                onLike?()
                withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) {
                    likeAnimating = false
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: post.isLiked ? "heart.fill" : "heart")
                        .foregroundColor(post.isLiked ? .red : .secondary)
                        .scaleEffect(likeAnimating ? 1.4 : 1.0)
                    Text("\(post.likes)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            .buttonStyle(.plain)

            Spacer()

            // Timestamp
            Text(post.timestamp.relativeString)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    // MARK: - Caption

    private var captionSection: some View {
        Group {
            if !post.caption.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text(post.caption)
                        .font(.subheadline)
                        .lineLimit(showFullCaption ? nil : 2)
                    if post.caption.count > 80 {
                        Button(showFullCaption ? "less" : "more") {
                            showFullCaption.toggle()
                        }
                        .font(.caption.bold())
                        .foregroundColor(.secondary)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 8)
            }
        }
    }

    // MARK: - Meta row (restaurant)

    private var metaRow: some View {
        Group {
            if let r = post.restaurant {
                HStack(spacing: 6) {
                    Image(systemName: "fork.knife")
                        .font(.caption2)
                        .foregroundColor(.orange)
                    Text(r.name)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    if let city = r.city {
                        Text("·")
                            .foregroundColor(.secondary.opacity(0.5))
                        Text(city)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 12)
            } else {
                Spacer().frame(height: 12)
            }
        }
    }

    // MARK: - Helpers

    private var avatarGradient: LinearGradient {
        let colors: [[Color]] = [
            [.orange, .pink], [.blue, .purple], [.green, .teal],
            [.red, .orange], [.indigo, .cyan]
        ]
        let pick = abs(post.authorUsername.hashValue) % colors.count
        return LinearGradient(colors: colors[pick], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

extension Date {
    var relativeString: String {
        let diff = -timeIntervalSinceNow
        if diff < 60         { return "just now" }
        if diff < 3600       { return "\(Int(diff/60))m ago" }
        if diff < 86400      { return "\(Int(diff/3600))h ago" }
        if diff < 86400 * 7  { return "\(Int(diff/86400))d ago" }
        let f = DateFormatter(); f.dateStyle = .medium
        return f.string(from: self)
    }
}
