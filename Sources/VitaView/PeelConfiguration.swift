import SwiftUI

/// The corner of the film that is lifted and can be grabbed.
public enum PeelCorner: Sendable, CaseIterable {
    case topLeading, topTrailing, bottomLeading, bottomTrailing
}

/// Appearance and feel of a peelable film.
public struct PeelConfiguration: Equatable, Sendable {
    /// The corner the user peels from. The PS Vita uses the top trailing corner.
    public var corner: PeelCorner

    /// How much of the corner is already peeled while idle, in points along each edge.
    public var hintSize: CGFloat

    /// Whether the idle corner gently lifts and settles to draw attention.
    /// Always off when the system's Reduce Motion setting is on.
    public var animatesHint: Bool

    /// Radius of the cylinder the film wraps around. Larger values give a looser,
    /// softer curl; smaller values give a sharper crease. Tight corners of the
    /// film automatically use a smaller radius.
    public var curlRadius: CGFloat

    /// Corner radius of each corner of the film sheet.
    public var cornerRadii: RectangleCornerRadii

    /// Color of the film's underside.
    public var backColor: Color

    /// How much of the front artwork is visible through the underside, from 0 to 1.
    public var showThrough: CGFloat

    /// Strength of the shadows cast by the lifted film, from 0 to 1.
    public var shadowOpacity: CGFloat

    /// How glossy the film looks, from 0 (matte) to 1 (very shiny). Controls the
    /// highlights along the curl and on the film's edge.
    public var shininess: CGFloat

    /// How far the corner must be pulled, as a fraction of the film's diagonal,
    /// for the film to come off when released. A quick flick also removes it.
    public var releaseThreshold: CGFloat

    /// Size of the square touch target at the peel corner.
    public var grabSize: CGFloat

    /// Whether to play haptic feedback when the film is grabbed and removed.
    public var hapticsEnabled: Bool

    /// - Parameters:
    ///   - cornerRadius: Radius used for all four corners.
    ///   - cornerRadii: Individual radii. Takes precedence over `cornerRadius`.
    public init(
        corner: PeelCorner = .topTrailing,
        hintSize: CGFloat = 52,
        animatesHint: Bool = true,
        curlRadius: CGFloat = 30,
        cornerRadius: CGFloat = 18,
        cornerRadii: RectangleCornerRadii? = nil,
        backColor: Color = Color(red: 0.30, green: 0.32, blue: 0.36),
        showThrough: CGFloat = 0.12,
        shadowOpacity: CGFloat = 0.55,
        shininess: CGFloat = 0.5,
        releaseThreshold: CGFloat = 0.42,
        grabSize: CGFloat = 110,
        hapticsEnabled: Bool = true
    ) {
        self.corner = corner
        self.hintSize = hintSize
        self.animatesHint = animatesHint
        self.curlRadius = curlRadius
        self.cornerRadii = cornerRadii ?? RectangleCornerRadii(
            topLeading: cornerRadius,
            bottomLeading: cornerRadius,
            bottomTrailing: cornerRadius,
            topTrailing: cornerRadius
        )
        self.backColor = backColor
        self.showThrough = showThrough
        self.shadowOpacity = shadowOpacity
        self.shininess = shininess
        self.releaseThreshold = releaseThreshold
        self.grabSize = grabSize
        self.hapticsEnabled = hapticsEnabled
    }
}
