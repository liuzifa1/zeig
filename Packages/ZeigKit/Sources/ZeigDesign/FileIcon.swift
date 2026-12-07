import SwiftUI
import ZeigCore

/// The SF Symbol for a kind of file: the sidebar's Kinds, and the glyph drawn on a plain file's
/// page in `FileIcon`.
public enum FileSymbol {
    public static func name(isDirectory: Bool, format: ArchiveFormat?, fileName: String) -> String {
        if isDirectory { return "folder.fill" }
        if let format {
            switch format {
            case .iso, .dmg, .vhd, .vmdk, .squashfs: return "opticaldiscdrive"
            case .deb, .rpm, .msi, .xar: return "shippingbox"
            default: return "doc.zipper"
            }
        }
        switch (fileName as NSString).pathExtension.lowercased() {
        case "jpg", "jpeg", "png", "heic", "gif", "webp", "tiff": return "photo"
        case "mov", "mp4", "m4v": return "film"
        case "mp3", "m4a", "wav", "flac", "aac": return "music.note"
        case "pdf": return "doc.richtext"
        case "txt", "md", "rtf", "log", "csv": return "doc.text"
        case "swift", "c", "h", "cpp", "rs", "py", "js", "json", "html", "css", "sh": return "chevron.left.forwardslash.chevron.right"
        default: return "doc"
        }
    }
}

/// A file's icon, drawn rather than tinted: kinds differ by shape, not by color, so a long list
/// stays calm. All of it is gray and the primary color, in light and dark mode alike.
///
/// - **Folder:** a solid gray folder, wide.
/// - **Archive:** a page with a zipper down its top and a dark label with the extension ("ZIP").
/// - **Disk image or package:** a page with a disc or a box and the same dark label.
/// - **Any other file:** a page with its kind's glyph and the extension, in gray.
///
/// It fills a square of `size`: the page the full height, the folder the full width, so the
/// icons fill a list row's height (`rowSize`) and line up in the icon view.
public struct FileIcon: View {
    /// The size in list rows: tall enough to fill a row with a name and a detail line.
    public static let rowSize: CGFloat = 46

    private enum Kind {
        case folder
        case archive(label: String)
        case image(symbol: String, label: String)
        case file(symbol: String?, label: String)
    }

    private let kind: Kind
    private let size: CGFloat

    public init(isDirectory: Bool, format: ArchiveFormat?, fileName: String, size: CGFloat = FileIcon.rowSize) {
        self.size = size
        let label = Self.label(fileName: fileName, format: format)
        if isDirectory {
            kind = .folder
        } else if let format {
            let symbol = FileSymbol.name(isDirectory: false, format: format, fileName: fileName)
            kind = symbol == "doc.zipper" ? .archive(label: label) : .image(symbol: symbol, label: label)
        } else {
            let symbol = FileSymbol.name(isDirectory: false, format: nil, fileName: fileName)
            kind = .file(symbol: symbol == "doc" ? nil : symbol, label: label)
        }
    }

    /// The last extension, short enough for the label: "archive.tar.gz" shows "GZ".
    private static func label(fileName: String, format: ArchiveFormat?) -> String {
        let ext = (fileName as NSString).pathExtension
        let text = ext.isEmpty ? (format?.rawValue.split(separator: ".").last.map(String.init) ?? "") : ext
        return String(text.uppercased().prefix(4))
    }

    public var body: some View {
        Group {
            switch kind {
            case .folder:
                FolderGlyph(size: size)
            case .archive(let label):
                Page(size: size) {
                    Zipper(size: size)
                } label: {
                    FormatLabel(text: label, size: size)
                }
            case .image(let symbol, let label):
                Page(size: size) {
                    Image(systemName: symbol)
                        .font(.system(size: size * 0.3, weight: .medium))
                        .foregroundStyle(.primary)
                        .padding(.top, size * 0.2)
                } label: {
                    FormatLabel(text: label, size: size)
                }
            case .file(let symbol, let label):
                Page(size: size) {
                    if let symbol {
                        Image(systemName: symbol)
                            .font(.system(size: size * 0.28, weight: .regular))
                            .foregroundStyle(.secondary)
                            .padding(.top, size * 0.22)
                    } else {
                        TextLines(size: size)
                    }
                } label: {
                    if !label.isEmpty {
                        Text(label)
                            .font(.system(size: size * 0.17, weight: .bold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                    }
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: Parts

/// The gray every icon is drawn in: one color for all kinds, mixed lighter and darker for depth.
private enum IconGray {
    static let base = Color.gray
    static let back = base.mix(with: .black, by: 0.18)
    static let front = LinearGradient(colors: [base.mix(with: .white, by: 0.22), base], startPoint: .top, endPoint: .bottom)
}

/// A folder: the back with its tab, and a lighter front panel over it.
private struct FolderGlyph: View {
    let size: CGFloat

    var body: some View {
        let width = size
        let height = size * 0.8
        ZStack(alignment: .bottom) {
            FolderBack()
                .fill(IconGray.back)
            RoundedRectangle(cornerRadius: size * 0.08, style: .continuous)
                .fill(IconGray.front)
                .frame(height: height * 0.76)
        }
        .frame(width: width, height: height)
    }
}

/// The folder's back: a body with a tab on its top left.
private struct FolderBack: Shape {
    func path(in rect: CGRect) -> Path {
        let radius = rect.width * 0.08
        let tabHeight = rect.height * 0.16
        var path = Path()
        path.addRoundedRect(
            in: CGRect(x: rect.minX, y: rect.minY, width: rect.width * 0.42, height: tabHeight * 2),
            cornerSize: CGSize(width: radius, height: radius), style: .continuous
        )
        path.addRoundedRect(
            in: CGRect(x: rect.minX, y: rect.minY + tabHeight, width: rect.width, height: rect.height - tabHeight),
            cornerSize: CGSize(width: radius, height: radius), style: .continuous
        )
        return path
    }
}

/// A page with a folded corner, as tall as the icon. `content` sits at the top, `label` at
/// the bottom.
private struct Page<Content: View, Label: View>: View {
    let size: CGFloat
    @ViewBuilder let content: Content
    @ViewBuilder let label: Label

    var body: some View {
        let width = size * 0.78
        let line = max(1, size / 40)
        ZStack {
            PageShape().fill(.background)
            PageShape().fill(IconGray.base.opacity(0.1))
            PageShape().stroke(IconGray.base, style: StrokeStyle(lineWidth: line, lineJoin: .round))
            PageFold().fill(IconGray.base.opacity(0.5))
            PageFold().stroke(IconGray.base, style: StrokeStyle(lineWidth: line, lineJoin: .round))
            VStack(spacing: 0) {
                content
                Spacer(minLength: 0)
                label
                    .padding(.bottom, size * 0.1)
            }
            .frame(width: width - line * 4)
        }
        .frame(width: width, height: size - line)
    }
}

/// The page's outline: its top right corner cut off by the fold.
private struct PageShape: Shape {
    func path(in rect: CGRect) -> Path {
        let fold = rect.width * PageFold.fraction
        let radius = rect.width * 0.12
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + radius, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - fold, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + fold))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - radius, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + radius, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - radius), control: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addQuadCurve(to: CGPoint(x: rect.minX + radius, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

/// The folded corner itself.
private struct PageFold: Shape {
    static let fraction: CGFloat = 0.3

    func path(in rect: CGRect) -> Path {
        let fold = rect.width * Self.fraction
        let radius = fold * 0.25
        var path = Path()
        path.move(to: CGPoint(x: rect.maxX - fold, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - fold, y: rect.minY + fold - radius))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - fold + radius, y: rect.minY + fold), control: CGPoint(x: rect.maxX - fold, y: rect.minY + fold))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + fold))
        path.closeSubpath()
        return path
    }
}

/// A zipper down the middle of the page's top: alternating teeth and a pull.
private struct Zipper: View {
    let size: CGFloat

    var body: some View {
        let tooth = size * 0.055
        VStack(spacing: 0) {
            ForEach(0..<5) { index in
                RoundedRectangle(cornerRadius: tooth * 0.3)
                    .frame(width: tooth * 1.8, height: tooth)
                    .offset(x: index.isMultiple(of: 2) ? -tooth * 0.6 : tooth * 0.6)
            }
            RoundedRectangle(cornerRadius: tooth * 0.6, style: .continuous)
                .frame(width: tooth * 2.4, height: tooth * 3.2)
                .overlay {
                    Capsule()
                        .fill(.background)
                        .frame(width: tooth * 0.8, height: tooth * 1.4)
                        .offset(y: tooth * 0.4)
                }
                .padding(.top, tooth * 0.3)
        }
        .foregroundStyle(.primary)
    }
}

/// The dark extension label at the bottom of archives, disk images and packages.
private struct FormatLabel: View {
    let text: String
    let size: CGFloat

    var body: some View {
        if !text.isEmpty {
            Text(text)
                .font(.system(size: size * 0.17, weight: .heavy, design: .rounded))
                .foregroundStyle(.background)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.horizontal, size * 0.05)
                .padding(.vertical, size * 0.015)
                .background(.primary, in: RoundedRectangle(cornerRadius: size * 0.05, style: .continuous))
        }
    }
}

/// Lines of text, for a file with no glyph of its own.
private struct TextLines: View {
    let size: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: size * 0.06) {
            ForEach(0..<4) { index in
                Capsule()
                    .fill(IconGray.base.opacity(0.7))
                    .frame(width: size * (index == 3 ? 0.26 : 0.44), height: max(1, size * 0.03))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, size * 0.08)
        .padding(.top, size * 0.3)
    }
}

#Preview {
    let files: [(Bool, ArchiveFormat?, String)] = [
        (true, nil, "Folder"), (false, .zip, "a.zip"), (false, .sevenZip, "a.7z"), (false, .tarGzip, "a.tar.gz"),
        (false, .dmg, "a.dmg"), (false, .deb, "a.deb"), (false, nil, "a.jpg"), (false, nil, "a.pdf"),
        (false, nil, "notes.txt"), (false, nil, "README"),
    ]
    VStack(spacing: 20) {
        ForEach([FileIcon.rowSize, 72], id: \.self) { size in
            HStack(spacing: 12) {
                ForEach(files.indices, id: \.self) { index in
                    FileIcon(isDirectory: files[index].0, format: files[index].1, fileName: files[index].2, size: size)
                }
            }
        }
    }
    .padding()
}
