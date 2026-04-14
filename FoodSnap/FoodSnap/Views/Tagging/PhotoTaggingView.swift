import SwiftUI

struct PhotoTaggingView: View {

    let image: UIImage
    @ObservedObject var tagVM: TaggingViewModel
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var dataStore: DataStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    photoSection
                    contentSection
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("New Post")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    shareButton
                }
            }
            .overlay { if case .analyzing = tagVM.state { analyzingOverlay } }
            .overlay { if case .generatingCaption = tagVM.state { generatingCaptionBanner } }
        }
        .onChange(of: tagVM.state) { _, state in
            if case .saved = state { dismiss() }
        }
    }

    // MARK: - Photo preview

    private var photoSection: some View {
        ZStack(alignment: .bottomLeading) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: 300)
                .clipped()

            // Tag pills overlaid on photo
            if !tagVM.detectedTags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(tagVM.detectedTags) { tag in
                            TagBadgeView(tag: tag) {
                                tagVM.removeTag(tag)
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                }
                .background(
                    LinearGradient(
                        colors: [Color.black.opacity(0.5), .clear],
                        startPoint: .bottom, endPoint: .top
                    )
                )
            }
        }
    }

    // MARK: - Content section

    private var contentSection: some View {
        VStack(spacing: 0) {
            captionSection
            locationSection
            restaurantSection
            flavorSection
            addTagSection
        }
        .padding(.top, 8)
    }

    private var captionSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Caption", systemImage: "pencil")
                    .font(.subheadline.bold())
                Spacer()
                if case .generatingCaption = tagVM.state {
                    ProgressView().scaleEffect(0.7)
                } else {
                    Image(systemName: "sparkles")
                        .foregroundColor(.purple)
                        .font(.caption)
                }
            }

            TextEditor(text: $tagVM.editedCaption)
                .frame(minHeight: 80)
                .padding(8)
                .background(Color(.systemBackground))
                .cornerRadius(10)

            if !tagVM.suggestedCaption.isEmpty && tagVM.editedCaption != tagVM.suggestedCaption {
                Button("Restore AI suggestion") {
                    tagVM.editedCaption = tagVM.suggestedCaption
                }
                .font(.caption)
                .foregroundColor(.accentColor)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .padding(.bottom, 8)
    }

    private var locationSection: some View {
        GroupBox {
            HStack {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tagVM.location?.displayName ?? "No location detected")
                            .font(.subheadline)
                        if let loc = tagVM.location {
                            Text(String(format: "%.4f, %.4f", loc.latitude, loc.longitude))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                } icon: {
                    Image(systemName: "location.fill")
                        .foregroundColor(.blue)
                }
                Spacer()
                if tagVM.location != nil {
                    Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
                }
            }
        } label: {
            Text("Location").font(.subheadline.bold())
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
    }

    private var restaurantSection: some View {
        GroupBox {
            HStack {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        if let r = tagVM.restaurant {
                            Text(r.name).font(.subheadline)
                            if let city = r.city, let state = r.state {
                                Text("\(city), \(state)").font(.caption2).foregroundColor(.secondary)
                            }
                        } else {
                            Text("Restaurant not detected").font(.subheadline).foregroundColor(.secondary)
                        }
                    }
                } icon: {
                    Image(systemName: "fork.knife")
                        .foregroundColor(.orange)
                }
                Spacer()
                Button(tagVM.restaurant == nil ? "Add" : "Edit") {
                    tagVM.showRestaurantEditor = true
                }
                .font(.caption.bold())
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }
        } label: {
            Text("Restaurant").font(.subheadline.bold())
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
        .sheet(isPresented: $tagVM.showRestaurantEditor) {
            RestaurantEditorSheet(tagVM: tagVM)
        }
    }

    private var flavorSection: some View {
        GroupBox {
            FlowLayout(spacing: 8) {
                ForEach(FlavorProfile.allCases, id: \.self) { flavor in
                    let selected = tagVM.selectedFlavors.contains(flavor.rawValue)
                    Button {
                        tagVM.toggleFlavor(flavor.rawValue)
                    } label: {
                        HStack(spacing: 4) {
                            Text(flavor.emoji)
                            Text(flavor.rawValue)
                                .font(.caption.bold())
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(selected ? Color.accentColor : Color(.systemFill))
                        .foregroundColor(selected ? .white : .primary)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        } label: {
            Text("Flavors").font(.subheadline.bold())
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
    }

    private var addTagSection: some View {
        GroupBox {
            HStack {
                TextField("Add custom tag…", text: $tagVM.customTag)
                    .textFieldStyle(.roundedBorder)
                Button("Add") { tagVM.addCustomTag() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(tagVM.customTag.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        } label: {
            Text("Add Tag").font(.subheadline.bold())
        }
        .padding(.horizontal)
        .padding(.bottom, 24)
    }

    // MARK: - Share button

    private var shareButton: some View {
        Group {
            if case .saving = tagVM.state {
                ProgressView()
            } else {
                Button("Share") {
                    guard let user = dataStore.currentUser() else { return }
                    Task {
                        await tagVM.savePost(
                            for: user.id,
                            username: user.username,
                            displayName: user.displayName
                        )
                    }
                }
                .font(.headline)
                .disabled(!canShare)
            }
        }
    }

    private var canShare: Bool {
        if case .ready    = tagVM.state { return true }
        if case .error(_) = tagVM.state { return true }
        return false
    }

    // MARK: - Overlays

    private var analyzingOverlay: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 16) {
                ProgressView()
                    .scaleEffect(1.4)
                    .tint(.white)
                Text("Analysing your photo…")
                    .foregroundColor(.white)
                    .font(.headline)
                Text("Detecting food, reading location & more")
                    .foregroundColor(.white.opacity(0.7))
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
            }
            .padding(32)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
        }
    }

    private var generatingCaptionBanner: some View {
        VStack {
            Spacer()
            HStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .foregroundColor(.purple)
                Text("Writing your caption with AI…")
                    .font(.subheadline)
                ProgressView().scaleEffect(0.8)
            }
            .padding()
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14))
            .padding(.bottom, 24)
        }
    }
}

// MARK: - Tag badge

struct TagBadgeView: View {
    let tag: FoodTagDTO
    var onRemove: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 4) {
            Text(tag.emoji)
            Text(tag.name)
                .font(.caption.bold())
            if let remove = onRemove {
                Button { remove() } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.8))
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Capsule().fill(Color.black.opacity(0.6)))
        .overlay(Capsule().stroke(Color.white.opacity(0.3), lineWidth: 1))
        .foregroundColor(.white)
    }
}

// MARK: - Restaurant editor sheet

struct RestaurantEditorSheet: View {
    @ObservedObject var tagVM: TaggingViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var name    = ""
    @State private var city    = ""
    @State private var state   = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Restaurant Details") {
                    TextField("Restaurant name", text: $name)
                    TextField("City", text: $city)
                    TextField("State", text: $state)
                }
            }
            .navigationTitle("Restaurant")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        tagVM.restaurant = RestaurantDTO(
                            name: name, city: city, state: state, cuisineTypes: []
                        )
                        dismiss()
                    }
                    .disabled(name.isEmpty)
                }
            }
        }
        .onAppear {
            name  = tagVM.restaurant?.name  ?? ""
            city  = tagVM.restaurant?.city  ?? ""
            state = tagVM.restaurant?.state ?? ""
        }
    }
}

// MARK: - Simple flow layout for flavor chips

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = computeRows(proposal: proposal, subviews: subviews)
        let height = rows.map(\.maxHeight).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = computeRows(proposal: proposal, subviews: subviews)
        var y = bounds.minY
        for row in rows {
            var x = bounds.minX
            for view in row.views {
                let size = view.sizeThatFits(.unspecified)
                view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.maxHeight + spacing
        }
    }

    private struct Row {
        var views: [LayoutSubview]
        var maxHeight: CGFloat
    }

    private func computeRows(proposal: ProposedViewSize, subviews: Subviews) -> [Row] {
        let maxW = proposal.width ?? .infinity
        var rows: [Row] = []
        var current: [LayoutSubview] = []
        var currentW: CGFloat = 0
        var currentH: CGFloat = 0

        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if currentW + size.width > maxW && !current.isEmpty {
                rows.append(Row(views: current, maxHeight: currentH))
                current  = []
                currentW = 0
                currentH = 0
            }
            current.append(view)
            currentW += size.width + spacing
            currentH  = max(currentH, size.height)
        }
        if !current.isEmpty { rows.append(Row(views: current, maxHeight: currentH)) }
        return rows
    }
}
