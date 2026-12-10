import CoreGraphics

/// The shape of a curled film for one frame.
///
/// All positions are in the film's own coordinate space (origin top-left).
///
/// ## Model
///
/// The film is inextensible: it bends but never stretches. Past a straight
/// *fold line* it wraps half way around a cylinder of radius `r`, then lies
/// flat again, upside down, `2r` above itself.
///
/// Let `s` be a point's distance past the fold line measured *along the film*,
/// and `d` its distance past the fold line as seen *on screen*:
///
///     s <= 0          d = s                 flat, still stuck down
///     0 < s < πr      d = r·sin(s / r)      on the cylinder
///     s >= πr         d = πr - s            flat underside, folded back
///
/// The fold line is positioned so that the film's corner appears exactly at
/// the *tip*, which is where the user's finger is. The corner starts `L` points
/// away from the tip, and solving `corner - (2·sc - πr)·n = tip` for the arc
/// length `sc` from the fold line to the corner gives `sc = (L + πr) / 2`.
///
/// The Metal shader runs the inverse of this mapping for every pixel.
struct PeelGeometry: Equatable {
    /// The corner being peeled, in its original, stuck-down position.
    let cornerPoint: CGPoint
    /// Where that corner currently appears.
    let tip: CGPoint
    /// Unit vector perpendicular to the fold line, pointing at the peeled side.
    let normal: CGVector
    /// Radius of the curl.
    let radius: CGFloat
    /// Distance along the film from the fold line to the corner.
    let cornerArcLength: CGFloat

    /// - Parameters:
    ///   - pull: How far the corner has been dragged *into* the film. Both
    ///     components are non-negative, whichever corner is being peeled.
    init(size: CGSize, corner: PeelCorner, pull: CGVector, maxRadius: CGFloat) {
        let cornerPoint = corner.point(in: size)
        let offset = corner.viewVector(fromInward: pull)
        let length = offset.length

        self.cornerPoint = cornerPoint
        self.tip = CGPoint(x: cornerPoint.x + offset.dx, y: cornerPoint.y + offset.dy)
        self.normal = length > 0.001
            ? CGVector(dx: -offset.dx / length, dy: -offset.dy / length)
            : corner.viewVector(fromInward: CGVector(dx: -0.7071, dy: -0.7071))
        self.radius = Self.radius(forPullLength: length, maxRadius: maxRadius)
        self.cornerArcLength = (length + .pi * radius) / 2
    }

    /// A barely lifted corner can only curl tightly. This also guarantees that
    /// the corner is always past the cylindrical part (`sc >= πr`), so it can
    /// sit exactly under the finger.
    static func radius(forPullLength length: CGFloat, maxRadius: CGFloat) -> CGFloat {
        min(maxRadius, length / (.pi * 1.25))
    }

    /// A point on the fold line.
    var foldPoint: CGPoint {
        CGPoint(
            x: cornerPoint.x - normal.dx * cornerArcLength,
            y: cornerPoint.y - normal.dy * cornerArcLength
        )
    }

    /// Where a point of the stuck-down film appears on screen once curled.
    func screenPosition(ofFilmPoint point: CGPoint) -> CGPoint {
        let fold = foldPoint
        let s = (point.x - fold.x) * normal.dx + (point.y - fold.y) * normal.dy
        let d: CGFloat
        if s <= 0 {
            d = s
        } else if s < .pi * radius {
            d = radius * sin(s / radius)
        } else {
            d = .pi * radius - s
        }
        return CGPoint(x: point.x + (d - s) * normal.dx, y: point.y + (d - s) * normal.dy)
    }

    /// The pull length along `direction` at which no part of the film is left
    /// inside its original bounds.
    static func clearingPullLength(
        size: CGSize,
        direction: CGVector,
        maxRadius: CGFloat
    ) -> CGFloat {
        let unit = direction.normalized
        // Distance from the peel corner to the farthest film point, measured
        // perpendicular to the fold line.
        let extent = abs(unit.dx) * size.width + abs(unit.dy) * size.height
        // Need `sc >= extent + πr`, and `sc = (L + πr) / 2`.
        return 2 * extent + .pi * maxRadius
    }
}

extension PeelCorner {
    /// +1 or -1 on each axis, pointing from this corner into the film.
    var inwardSign: CGVector {
        switch self {
        case .topLeading: CGVector(dx: 1, dy: 1)
        case .topTrailing: CGVector(dx: -1, dy: 1)
        case .bottomLeading: CGVector(dx: 1, dy: -1)
        case .bottomTrailing: CGVector(dx: -1, dy: -1)
        }
    }

    func point(in size: CGSize) -> CGPoint {
        CGPoint(
            x: inwardSign.dx > 0 ? 0 : size.width,
            y: inwardSign.dy > 0 ? 0 : size.height
        )
    }

    /// Converts a vector measured inward from this corner to view coordinates.
    /// The conversion is its own inverse.
    func viewVector(fromInward vector: CGVector) -> CGVector {
        CGVector(dx: vector.dx * inwardSign.dx, dy: vector.dy * inwardSign.dy)
    }

    /// The same corner on screen when the layout direction is right-to-left.
    var mirrored: PeelCorner {
        switch self {
        case .topLeading: .topTrailing
        case .topTrailing: .topLeading
        case .bottomLeading: .bottomTrailing
        case .bottomTrailing: .bottomLeading
        }
    }
}

extension CGVector {
    var length: CGFloat { hypot(dx, dy) }

    var normalized: CGVector {
        let length = length
        guard length > 0.001 else { return CGVector(dx: 0.7071, dy: 0.7071) }
        return CGVector(dx: dx / length, dy: dy / length)
    }

    func dot(_ other: CGVector) -> CGFloat { dx * other.dx + dy * other.dy }
}
