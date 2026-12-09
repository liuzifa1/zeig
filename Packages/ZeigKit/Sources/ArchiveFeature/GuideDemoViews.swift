import SwiftUI
import ZeigCore
import ZeigDesign

/// A guide topic's "Try it" example, a row of `GuideTopicView`'s list (which gives it its
/// heading and card): a small interactive example on made-up sizes (no files).
/// The arithmetic lives in ZeigCore (`SplitPlan`, `RecoveryPlan`, `SolidPlan`,
/// `DictionaryPlan`), where `GuideDemoTests` checks it; these views only draw it.
struct GuideDemoView: View {
    let demo: GuideDemo

    var body: some View {
        Group {
            switch demo {
            case .volumes: SplitDemo()
            case .recoveryRecord: RecoveryDemo()
            case .solid: SolidDemo()
            case .dictionary: DictionaryDemo()
            case .encryptNames: EncryptNamesDemo()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Binary units, like the create sheet's choices (1 MB = 1,048,576 bytes).
private func size(_ bytes: UInt64) -> String {
    Int64(clamping: bytes).formatted(.byteCount(style: .memory))
}

private let mb = GuideDemo.megabyte

/// The choices of a create-sheet option, without "none"/"automatic" ones that have no size.
private func sizedChoices(_ option: FormatOption) -> [(label: String, bytes: UInt64)] {
    guard case .choice(let choices) = option.kind else { return [] }
    return choices.compactMap { choice in FormatOptions.byteCount(choice.value).map { (choice.label, $0) } }
}

/// A slider over a few round sizes, from small to large, that reads as a size.
private struct SizeSlider: View {
    let title: String
    let sizes: [UInt64]
    @Binding var value: UInt64
    @Environment(\.fontTheme) private var fonts

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            LabeledContent(title) {
                Text(size(value)).monospacedDigit()
            }
            .font(fonts.font(.guide, .subheadline))
            Slider(
                value: Binding(
                    get: { Double(sizes.firstIndex(of: value) ?? 0) },
                    set: { value = sizes[Int($0.rounded())] }
                ),
                in: 0...Double(sizes.count - 1),
                step: 1
            )
            .accessibilityLabel(title)
            .accessibilityValue(size(value))
        }
    }
}

/// Round in binary units, so the slider reads 1.5 GB, not 1.46 GB.
private let archiveSizes: [UInt64] = [20, 80, 250, 700, 1_536, 3_072, 4_608, 8_192, 20_480].map { $0 * mb }

/// A picker with its title on the left, as in a form (outside one, a menu picker shows only
/// its value).
private struct TitledPicker<Value: Hashable, Content: View>: View {
    let title: String
    @Binding var selection: Value
    @ViewBuilder let content: Content
    @Environment(\.fontTheme) private var fonts

    var body: some View {
        LabeledContent(title) {
            Picker(title, selection: $selection) { content }
                .labelsHidden()
        }
        .font(fonts.font(.guide, .subheadline))
    }
}

// MARK: Split archives

private struct SplitDemo: View {
    @State private var archiveSize: UInt64 = 1_536 * mb
    @State private var partSize: UInt64 = 700 * mb
    @Environment(\.fontTheme) private var fonts

    private var plan: SplitPlan { SplitPlan(archiveSize: archiveSize, partSize: partSize) }

    var body: some View {
        let choices = sizedChoices(FormatOptions.volumeSize)
        VStack(alignment: .leading, spacing: 12) {
            SizeSlider(title: String(localized: "Archive"), sizes: archiveSizes, value: $archiveSize)
            TitledPicker(title: String(localized: "Part size"), selection: $partSize) {
                ForEach(choices, id: \.bytes) { Text($0.label).tag($0.bytes) }
            }

            Text(plan.partCount == 1 ? String(localized: "1 part") : String(localized: "\(plan.partCount) parts"))
                .font(fonts.font(.guide, .headline, weight: .semibold))
                .contentTransition(.numericText())
            VStack(alignment: .leading, spacing: 4) {
                ForEach(shownParts, id: \.self) { number in
                    if number == 0 {
                        Text("…").foregroundStyle(.secondary)
                    } else {
                        HStack {
                            Label(plan.partName(number, stem: "Photos"), systemImage: "doc.zipper")
                            Spacer()
                            Text(size(plan.size(ofPart: number))).monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .font(fonts.font(.guide, .subheadline))
            Text("Each part also carries a small header, so a set that ends near a part boundary can need one part more.")
                .font(fonts.font(.guide, .footnote))
                .foregroundStyle(.secondary)
        }
        .animation(.snappy, value: plan)
    }

    /// The first two parts and the last, with 0 standing for "…" when parts are left out.
    private var shownParts: [UInt64] {
        let count = plan.partCount
        if count <= 4 { return Array(1...count) }
        return [1, 2, 0, count]
    }
}

// MARK: Recovery record

private struct RecoveryDemo: View {
    @State private var archiveSize: UInt64 = 700 * mb
    @State private var percent = 3
    @State private var damagePercent = 2.0
    @Environment(\.fontTheme) private var fonts

    private var plan: RecoveryPlan { RecoveryPlan(archiveSize: archiveSize, percent: percent) }
    private var damage: UInt64 { UInt64(Double(archiveSize) * damagePercent / 100) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SizeSlider(title: String(localized: "Archive"), sizes: archiveSizes, value: $archiveSize)
            TitledPicker(title: String(localized: "Recovery record"), selection: $percent) {
                if case .choice(let choices) = FormatOptions.recoveryRecord.kind {
                    ForEach(choices) { Text($0.label).tag(Int($0.value) ?? 0) }
                }
            }

            GeometryReader { proxy in
                let total = max(1, Double(plan.totalSize))
                HStack(spacing: 2) {
                    RoundedRectangle(cornerRadius: 4).fill(.gray.opacity(0.5))
                        .frame(width: proxy.size.width * Double(archiveSize) / total)
                    if plan.recordSize > 0 {
                        RoundedRectangle(cornerRadius: 4).fill(.green)
                    }
                }
            }
            .frame(height: 14)
            .accessibilityHidden(true)

            Text(plan.recordSize == 0
                 ? "No recovery record: \(size(plan.totalSize))."
                 : "Adds \(size(plan.recordSize)), for \(size(plan.totalSize)) in all.")
                .font(fonts.font(.guide, .subheadline))

            VStack(alignment: .leading, spacing: 4) {
                LabeledContent("Damage later") {
                    Text(size(damage)).monospacedDigit()
                }
                .font(fonts.font(.guide, .subheadline))
                Slider(value: $damagePercent, in: 0...12, step: 0.5)
                    .accessibilityLabel("Damage later")
                    .accessibilityValue(size(damage))
            }
            Label(
                damage == 0 ? "Nothing to repair" : plan.canRepair(damage: damage) ? "Can be repaired" : "Too much damage to repair",
                systemImage: damage == 0 ? "checkmark.circle" : plan.canRepair(damage: damage) ? "bandage" : "xmark.octagon"
            )
            .font(fonts.font(.guide, .headline, weight: .semibold))
            .foregroundStyle(damage == 0 || plan.canRepair(damage: damage) ? .green : .red)
            Text("Damage in one place, up to about the record's size, can be repaired.")
                .font(fonts.font(.guide, .footnote))
                .foregroundStyle(.secondary)
        }
        .animation(.snappy, value: plan)
    }
}

// MARK: Solid archives

private struct SolidDemo: View {
    private let files: [(name: String, size: UInt64)] = [
        ("Notes.txt", 2 * mb), ("Report.pdf", 6 * mb), ("Data.csv", 4 * mb),
        ("Photo.heic", 3 * mb), ("Slides.key", 8 * mb), ("Readme.md", 1 * mb),
    ]
    @State private var isSolid = true
    @State private var damaging = false
    @State private var chosen = 4
    @Environment(\.fontTheme) private var fonts

    private var plan: SolidPlan { SolidPlan(sizes: files.map(\.size), isSolid: isSolid) }
    private var affected: ClosedRange<Int> {
        damaging ? plan.unreadable(ifDamaged: chosen) : plan.decompressed(toOpen: chosen)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle("Solid archive", isOn: $isSolid)
                .font(fonts.font(.guide, .subheadline))
            Picker("Example", selection: $damaging) {
                Text("Open a file").tag(false)
                Text("Damage a file").tag(true)
            }
            .pickerStyle(.segmented)

            VStack(spacing: 0) {
                ForEach(files.indices, id: \.self) { index in
                    Button { chosen = index } label: {
                        HStack {
                            Image(systemName: icon(index))
                                .foregroundStyle(color(index))
                                .frame(width: 22)
                            Text(files[index].name)
                            Spacer()
                            Text(size(files[index].size)).monospacedDigit().foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(index == chosen ? .isSelected : [])
                }
            }
            .font(fonts.font(.guide, .subheadline))

            Text(summary)
                .font(fonts.font(.guide, .headline, weight: .semibold))
            Text(damaging ? "Tap a file to damage it." : "Tap a file to open it.")
                .font(fonts.font(.guide, .footnote))
                .foregroundStyle(.secondary)
        }
        .animation(.snappy, value: affected)
    }

    private func icon(_ index: Int) -> String {
        if index == chosen { return damaging ? "exclamationmark.triangle.fill" : "hand.point.right.fill" }
        if affected.contains(index) { return damaging ? "xmark.circle.fill" : "arrow.down.circle.fill" }
        return "doc"
    }

    private func color(_ index: Int) -> Color {
        affected.contains(index) ? (damaging ? .red : .accentColor) : .secondary
    }

    private var summary: String {
        let count = affected.count
        if damaging {
            return count == 1 ? String(localized: "Only this file is lost.") : String(localized: "\(count) files can't be read: this one and every one after it.")
        }
        let bytes = size(plan.bytesDecompressed(toOpen: chosen))
        return count == 1
            ? String(localized: "Opening it decompresses just this file, \(bytes).")
            : String(localized: "Opening it decompresses \(count) files, \(bytes).")
    }
}

// MARK: Dictionary

private struct DictionaryDemo: View {
    private let copySize: UInt64 = 8 * mb
    private let gaps: [UInt64] = [0, 4, 8, 24, 48, 100, 200, 400].map { $0 * mb }
    @State private var dictionary: UInt64 = 16 * mb
    @State private var gap: UInt64 = 24 * mb
    @Environment(\.fontTheme) private var fonts

    private var plan: DictionaryPlan { DictionaryPlan(dictionarySize: dictionary, copySize: copySize, gap: gap) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("The same \(size(copySize)) file, stored twice, with other files between the copies.")
                .font(fonts.font(.guide, .subheadline))
            TitledPicker(title: String(localized: "Dictionary"), selection: $dictionary) {
                ForEach(sizedChoices(FormatOptions.dictionary), id: \.bytes) { Text($0.label).tag($0.bytes) }
            }
            SizeSlider(title: String(localized: "Between the copies"), sizes: gaps, value: $gap)

            Label(
                plan.findsRepeat ? String(localized: "Repeat found") : String(localized: "Too far back"),
                systemImage: plan.findsRepeat ? "checkmark.circle.fill" : "xmark.circle"
            )
            .font(fonts.font(.guide, .headline, weight: .semibold))
            .foregroundStyle(plan.findsRepeat ? .green : .orange)
            Text(plan.findsRepeat
                 ? String(localized: "The copies start \(size(plan.distance)) apart, within the \(size(dictionary)) dictionary: the second copy is stored as a short reference to the first.")
                 : String(localized: "The copies start \(size(plan.distance)) apart, beyond the \(size(dictionary)) dictionary: the second copy is compressed all over again."))
                .font(fonts.font(.guide, .subheadline))
            Label("Opening needs about \(size(plan.memoryToOpen)) of free memory.", systemImage: "memorychip")
                .font(fonts.font(.guide, .subheadline))
                .foregroundStyle(.secondary)
        }
        .animation(.snappy, value: plan)
    }
}

// MARK: Encrypt file names

private struct EncryptNamesDemo: View {
    @State private var hasPassword = true
    @State private var encryptNames = false
    @Environment(\.fontTheme) private var fonts

    private let files: [(String, String)] = [
        (String(localized: "Taxes 2026.pdf", comment: "Example file name in the guide"), "1.2 MB"),
        (String(localized: "Passport.jpg", comment: "Example file name in the guide"), "3.4 MB"),
        (String(localized: "Letters", comment: "Example folder name in the guide"), String(localized: "Folder")),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle("Password", isOn: $hasPassword.animation(.snappy))
            Toggle("Encrypt file names", isOn: $encryptNames.animation(.snappy))
                .disabled(!hasPassword)
            Text("Someone without the password sees:")
                .font(fonts.font(.guide, .footnote))
                .foregroundStyle(.secondary)
            Group {
                if hasPassword && encryptNames {
                    Label("Enter the password to see what's inside.", systemImage: "lock.fill")
                        .padding(.vertical, 6)
                } else {
                    VStack(spacing: 6) {
                        ForEach(files, id: \.0) { name, detail in
                            HStack {
                                Image(systemName: hasPassword ? "lock" : "doc")
                                    .frame(width: 22)
                                Text(name)
                                Spacer()
                                Text(detail).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .font(fonts.font(.guide, .subheadline))
            Text(hasPassword
                 ? (encryptNames ? "Names, sizes and dates are hidden too." : "The names and sizes are visible; opening a file needs the password.")
                 : "Without a password, anyone can open everything.")
                .font(fonts.font(.guide, .subheadline))
        }
        .font(fonts.font(.guide, .subheadline))
    }
}
