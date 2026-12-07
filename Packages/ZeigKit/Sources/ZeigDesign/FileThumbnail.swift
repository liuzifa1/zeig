import QuickLookThumbnailing
import SwiftUI
import UniformTypeIdentifiers
import ZeigCore

/// A file's icon in lists: a Quick Look thumbnail for photos, videos and PDFs, where the picture
/// says more than an icon, and the drawn `FileIcon` for everything else. Text and code get the
/// icon too: their thumbnails are bright, nearly blank pages that clash with the gray icons.
///
/// Thumbnails are made in the background and kept in memory (`ThumbnailCache`), keyed by path
/// and modification date, so scrolling back doesn't redraw them.
public struct FileThumbnail: View {
    private let url: URL
    private let isDirectory: Bool
    private let format: ArchiveFormat?
    private let modified: Date
    private let size: CGFloat
    @State private var image: CGImage?
    @Environment(\.displayScale) private var displayScale

    /// The size in list rows, the same as `FileIcon`'s.
    public static let rowSize: CGFloat = FileIcon.rowSize

    /// `size`: `rowSize` in list rows, larger in the icon view.
    public init(url: URL, isDirectory: Bool, format: ArchiveFormat?, modified: Date, size: CGFloat = FileThumbnail.rowSize) {
        self.url = url
        self.isDirectory = isDirectory
        self.format = format
        self.modified = modified
        self.size = size
    }

    /// Only pictures: folders' and archives' thumbnails are generic, text's nearly blank.
    private var wantsThumbnail: Bool {
        guard !isDirectory, format == nil, let type = UTType(filenameExtension: url.pathExtension) else { return false }
        return type.conforms(to: .image) || type.conforms(to: .audiovisualContent) || type.conforms(to: .pdf)
    }

    public var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: displayScale)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: size / 6, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: size / 6, style: .continuous).stroke(.primary.opacity(0.1), lineWidth: 0.5))
            } else {
                FileIcon(isDirectory: isDirectory, format: format, fileName: url.lastPathComponent, size: size)
            }
        }
        .frame(width: size, height: size)
        .task(id: "\(url.path)|\(modified.timeIntervalSince1970)|\(size)") {
            guard wantsThumbnail else { return }
            image = await ThumbnailCache.shared.thumbnail(for: url, modified: modified, size: size, scale: displayScale)
        }
    }
}

/// Generated thumbnails, in memory only.
@MainActor
final class ThumbnailCache {
    static let shared = ThumbnailCache()

    private var images: [String: CGImage] = [:]
    /// Files Quick Look had no thumbnail for, so they aren't asked again.
    private var misses: Set<String> = []

    func thumbnail(for url: URL, modified: Date, size: CGFloat, scale: CGFloat) async -> CGImage? {
        let key = "\(url.path)|\(modified.timeIntervalSince1970)|\(size)"
        if let image = images[key] { return image }
        if misses.contains(key) { return nil }
        let request = QLThumbnailGenerator.Request(
            fileAt: url,
            size: CGSize(width: size, height: size),
            scale: scale,
            representationTypes: .thumbnail
        )
        let image = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).cgImage
        if let image {
            if images.count > 400 { images.removeAll() }
            images[key] = image
        } else {
            misses.insert(key)
        }
        return image
    }
}
