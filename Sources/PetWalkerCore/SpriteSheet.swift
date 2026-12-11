import Foundation

/// How a still image is cut into animation frames.
/// Cells are read left to right, top to bottom. There are no gutters.
public struct FrameGrid: Equatable, Sendable {
    public var columns: Int
    public var rows: Int
    public var frameWidth: Int
    public var frameHeight: Int

    public var frameCount: Int { columns * rows }

    public init(columns: Int, rows: Int, frameWidth: Int, frameHeight: Int) {
        self.columns = columns
        self.rows = rows
        self.frameWidth = frameWidth
        self.frameHeight = frameHeight
    }
}

/// Picks a grid whose cells look like the pet (a portrait figure) and whose
/// frame count is as close to 30 as possible.
public func frameGrid(width: Int, height: Int) -> FrameGrid? {
    guard width >= 16, height >= 16 else { return nil }
    let divisions = [1, 2, 3, 5, 6, 10, 15, 30]
    let targetAspect = 84.0 / 112.0
    var best: (score: Double, columns: Int, grid: FrameGrid)?

    for columns in divisions where width.isMultiple(of: columns) {
        let frameWidth = width / columns
        guard frameWidth >= 16 else { continue }
        for rows in divisions where height.isMultiple(of: rows) {
            let count = columns * rows
            guard (8...60).contains(count) else { continue }
            let frameHeight = height / rows
            guard frameHeight >= 16 else { continue }
            let aspect = Double(frameWidth) / Double(frameHeight)
            guard (0.55...0.95).contains(aspect) else { continue }
            let score = abs(Double(count - 30)) + abs(aspect - targetAspect) * 24
            let grid = FrameGrid(
                columns: columns,
                rows: rows,
                frameWidth: frameWidth,
                frameHeight: frameHeight
            )
            if let current = best {
                let closerColumns = abs(columns - 6) < abs(current.columns - 6)
                if score < current.score || (score == current.score && closerColumns) {
                    best = (score, columns, grid)
                }
            } else {
                best = (score, columns, grid)
            }
        }
    }
    return best?.grid
}
