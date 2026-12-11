import AppKit
import ImageIO
import PetWalkerCore

/// Bundled performances with optional per-clip overrides in Application Support.
final class AnimationLibrary {
    private(set) var frames: [AnimationClip: [CGImage]] = [:]
    private let directory: URL
    private static let extensions = ["png", "gif", "webp", "tiff", "tif"]

    static var defaultDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/PetWalker/Animations", isDirectory: true)
    }

    init(directory: URL = AnimationLibrary.defaultDirectory) {
        self.directory = directory
    }

    func reload() {
        frames.removeAll()
        let builtIn = Bundle.main.url(forResource: "Animations", withExtension: nil)
            ?? Bundle.module.url(forResource: "Animations", withExtension: nil)
        if let builtIn {
            for clip in AnimationClip.allCases {
                let url = builtIn.appendingPathComponent(clip.rawValue).appendingPathExtension("png")
                frames[clip] = Self.decode(url)
            }
        }

        guard let names = try? FileManager.default.contentsOfDirectory(atPath: directory.path) else { return }
        for name in names {
            guard let clip = AnimationClip.match(filename: name) else { continue }
            let url = directory.appendingPathComponent(name)
            if let decoded = Self.decode(url) {
                frames[clip] = decoded
            }
        }
    }

    func frames(for clip: AnimationClip) -> [CGImage] {
        frames[clip] ?? []
    }

    /// Validates the selected folder and replaces its matching slots in one operation.
    func importFolder(at folder: URL) throws -> Int {
        let files = FileManager.default
        let contents = try files.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isRegularFileKey],
                                                     options: [.skipsHiddenFiles])
        var imports: [AnimationClip: (ext: String, data: Data, frames: [CGImage])] = [:]
        for url in contents.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let ext = url.pathExtension.lowercased()
            guard Self.extensions.contains(ext),
                  let clip = AnimationClip(rawValue: url.deletingPathExtension().lastPathComponent.lowercased()),
                  try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else { continue }
            guard imports[clip] == nil else { throw ImportError.duplicate(clip) }
            let data = try Data(contentsOf: url)
            guard let decoded = Self.decode(CGImageSourceCreateWithData(data as CFData, nil)) else {
                throw ImportError.unreadable(url.lastPathComponent)
            }
            imports[clip] = (ext, data, decoded)
        }
        guard !imports.isEmpty else { throw ImportError.noSheets }

        let parent = directory.deletingLastPathComponent()
        try files.createDirectory(at: parent, withIntermediateDirectories: true)
        let staged = parent.appendingPathComponent(".Animations-\(UUID().uuidString)", isDirectory: true)
        let hasOverrides = files.fileExists(atPath: directory.path)
        defer { try? files.removeItem(at: staged) }
        if hasOverrides {
            try files.copyItem(at: directory, to: staged)
        } else {
            try files.createDirectory(at: staged, withIntermediateDirectories: false)
        }
        for name in try files.contentsOfDirectory(atPath: staged.path) {
            guard Self.extensions.contains((name as NSString).pathExtension.lowercased()),
                  let clip = AnimationClip.match(filename: name), imports[clip] != nil else { continue }
            try files.removeItem(at: staged.appendingPathComponent(name))
        }
        for (clip, asset) in imports {
            let destination = staged.appendingPathComponent(clip.rawValue).appendingPathExtension(asset.ext)
            try asset.data.write(to: destination)
        }
        if hasOverrides {
            _ = try files.replaceItemAt(directory, withItemAt: staged)
        } else {
            try files.moveItem(at: staged, to: directory)
        }
        for (clip, asset) in imports { frames[clip] = asset.frames }
        return imports.count
    }

    private static func decode(_ url: URL) -> [CGImage]? {
        decode(CGImageSourceCreateWithURL(url as CFURL, nil))
    }

    private static func decode(_ source: CGImageSource?) -> [CGImage]? {
        guard let source else { return nil }
        let count = CGImageSourceGetCount(source)
        if count > 1 {
            let frames = (0..<count).compactMap { CGImageSourceCreateImageAtIndex(source, $0, nil) }
            return frames.count == count ? frames : nil
        }
        guard let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let grid = frameGrid(width: image.width, height: image.height) else { return nil }
        var frames: [CGImage] = []
        frames.reserveCapacity(grid.frameCount)
        for row in 0..<grid.rows {
            for column in 0..<grid.columns {
                let rect = CGRect(
                    x: column * grid.frameWidth,
                    y: row * grid.frameHeight,
                    width: grid.frameWidth,
                    height: grid.frameHeight
                )
                guard let cell = image.cropping(to: rect) else { return nil }
                frames.append(cell)
            }
        }
        return frames
    }
}

enum ImportError: LocalizedError {
    case noSheets
    case duplicate(AnimationClip)
    case unreadable(String)

    var errorDescription: String? {
        switch self {
        case .noSheets:
            "Choose a folder with animation files named for their slots, such as idle-still.png or pickup.png."
        case .duplicate(let clip):
            "The folder has more than one file for \(clip.slotName). Keep one file named \(clip.rawValue) for that slot."
        case .unreadable(let filename):
            "Could not read \(filename). Use a transparent 6-by-5 PNG sheet or a supported animated image."
        }
    }
}
