import SwiftUI
import ZeigCore
import ZeigDesign
import ZeigStore

public extension TagColor {
    /// The tag's color on screen; `nil` for a tag without one (drawn as an outline).
    var color: Color? {
        switch self {
        case .none: nil
        case .gray: .gray
        case .green: .green
        case .purple: .purple
        case .blue: .blue
        case .yellow: .yellow
        case .red: .red
        case .orange: .orange
        }
    }

    var title: String {
        switch self {
        case .none: String(localized: "No Color")
        case .gray: String(localized: "Gray", comment: "Tag color")
        case .green: String(localized: "Green", comment: "Tag color")
        case .purple: String(localized: "Purple", comment: "Tag color")
        case .blue: String(localized: "Blue", comment: "Tag color")
        case .yellow: String(localized: "Yellow", comment: "Tag color")
        case .red: String(localized: "Red", comment: "Tag color")
        case .orange: String(localized: "Orange", comment: "Tag color")
        }
    }
}

/// A tag's color as a dot, like Files: filled, or an outline for a tag without a color.
public struct TagDot: View {
    let color: TagColor
    var size: CGFloat

    public init(_ color: TagColor, size: CGFloat = 12) {
        self.color = color
        self.size = size
    }

    public var body: some View {
        Group {
            if let fill = color.color {
                Circle().fill(fill)
            } else {
                Circle().strokeBorder(.secondary, lineWidth: 1.5)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// A file's tags after its name: overlapping dots, up to three, like Files.
struct TagDots: View {
    let tags: [FileTag]

    var body: some View {
        if !tags.isEmpty {
            HStack(spacing: -3) {
                ForEach(tags.prefix(3), id: \.name) { tag in
                    TagDot(tag.color, size: 9)
                        .background(Circle().fill(.background).padding(-1.5))
                }
            }
            .accessibilityElement()
            .accessibilityLabel(String(localized: "Tags: \(tags.map(\.name).formatted(.list(type: .and)))"))
        }
    }
}

/// Tags… for one item or a selection, like Files: each tag with a circle to tick on the left
/// and its color on the right (filled when all the items have it, a dash when only some do);
/// tapping toggles it on all of them. Add New Tag… makes one and puts it on. Opens at medium
/// height and can be pulled up.
struct TagSheet: View {
    let urls: [URL]
    let done: () -> Void
    @Environment(TagStore.self) private var tagStore
    @Environment(FileLibrary.self) private var library
    /// How many of the items have each tag, by name.
    @State private var counts: [String: Int] = [:]
    @State private var errorMessage: String?
    @State private var addsTag = false
    @State private var detent = PresentationDetent.medium

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(tagStore.tags) { tag in
                        Button { toggle(tag) } label: {
                            HStack(spacing: 14) {
                                state(of: tag)
                                Text(tag.name).foregroundStyle(Color.primary)
                                Spacer()
                                TagDot(tag.color, size: 26)
                            }
                            .contentShape(Rectangle())
                        }
                        .accessibilityAddTraits(counts[tag.name] == urls.count ? .isSelected : [])
                    }
                }
                Section {
                    Button { addsTag = true } label: {
                        Label {
                            Text("Add New Tag…").foregroundStyle(Color.primary)
                        } icon: {
                            Image(systemName: "plus.circle.fill")
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, .green)
                                .font(.title3)
                        }
                    }
                }
            }
            .navigationTitle(urls.count == 1 ? String(localized: "Tags") : String(localized: "Tags for \(urls.count) Items"))
            .inlineNavigationTitle()
            .navigationDestination(isPresented: $addsTag) {
                NewTagView { tag in apply(tag, adding: true) }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark", action: done)
                        .accessibilityLabel("Close")
                }
            }
            .alert("Can't change tags", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .presentationDetents([.medium, .large], selection: $detent)
        .onAppear(perform: count)
    }

    /// The circle on the left: ticked when every item has the tag, a dash when some do.
    private func state(of tag: FileTag) -> some View {
        let count = counts[tag.name] ?? 0
        let symbol = count == 0 ? "circle" : count == urls.count ? "checkmark.circle.fill" : "minus.circle.fill"
        return Image(systemName: symbol)
            .font(.title2)
            // Gray when off: inside the row's button a plain style would take the tint.
            .foregroundStyle(count == 0 ? AnyShapeStyle(Color.secondary.opacity(0.6)) : AnyShapeStyle(.tint))
            .contentTransition(.symbolEffect(.replace))
            .accessibilityHidden(true)
    }

    /// All have it: take it off all of them. Otherwise: put it on all of them.
    private func toggle(_ tag: FileTag) {
        apply(tag, adding: (counts[tag.name] ?? 0) < urls.count)
    }

    private func apply(_ tag: FileTag, adding: Bool) {
        do {
            try library.setTag(tag, on: urls, adding: adding)
            ZeigLog.info("tags", "\(adding ? "added" : "removed") a tag on \(urls.count) item(s)")
        } catch {
            errorMessage = error.localizedDescription
        }
        count()
    }

    private func count() {
        var counts: [String: Int] = [:]
        for url in urls {
            for tag in TagAttribute.read(url) { counts[tag.name, default: 0] += 1 }
        }
        self.counts = counts
    }
}

/// New Tag: a name and a color. `add` gets the tag (an existing one if the name is taken).
struct NewTagView: View {
    let add: (FileTag) -> Void
    @Environment(TagStore.self) private var tagStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var color = TagColor.blue
    @FocusState private var nameFocused: Bool

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $name)
                    .focused($nameFocused)
                    .submitLabel(.done)
                    .onSubmit(save)
            }
            Section("Color") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 36), spacing: 12)], spacing: 12) {
                    ForEach(TagColor.allCases, id: \.self) { option in
                        Button { color = option } label: {
                            TagDot(option, size: 28)
                                .padding(3)
                                .overlay(Circle().strokeBorder(color == option ? Color.accentColor : .clear, lineWidth: 2))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(option.title)
                        .accessibilityAddTraits(color == option ? .isSelected : [])
                    }
                }
                .padding(.vertical, 6)
            }
        }
        .navigationTitle("New Tag")
        .inlineNavigationTitle()
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Add", action: save)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .onAppear { nameFocused = true }
    }

    private func save() {
        guard let tag = tagStore.add(name, color: color) else { return }
        add(tag)
        dismiss()
    }
}
