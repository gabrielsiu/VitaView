import CoreGraphics

/// The motion of the film's peeled corner: following a finger, springing back,
/// or coming off.
///
/// `pull` is the offset of the corner tip from its stuck-down position,
/// measured inward, so the same code serves all four corners.
struct PeelSimulation: Equatable {
    enum Phase: Equatable {
        /// Idle, showing the hint curl.
        case resting
        /// Following a finger.
        case dragging
        /// Released short of the threshold; springing back.
        case returning
        /// Released past the threshold; flying off.
        case peelingAway
        /// Gone.
        case peeled
    }

    struct Parameters: Equatable {
        var corner: PeelCorner
        var hintSize: CGFloat
        var curlRadius: CGFloat
        var releaseThreshold: CGFloat
        var grabSize: CGFloat

        init(_ configuration: PeelConfiguration, corner: PeelCorner? = nil) {
            self.corner = corner ?? configuration.corner
            hintSize = configuration.hintSize
            curlRadius = configuration.curlRadius
            releaseThreshold = configuration.releaseThreshold
            grabSize = configuration.grabSize
        }
    }

    // Spring constants. A damping ratio below 1 overshoots.
    private static let returnResponse: CGFloat = 0.38
    private static let returnDamping: CGFloat = 0.64
    private static let peelResponse: CGFloat = 0.62
    private static let peelDamping: CGFloat = 1
    /// How far ahead the release velocity is projected, in seconds.
    private static let projectionTime: CGFloat = 0.15
    /// A flick faster than this (points/second) removes the film.
    private static let flickSpeed: CGFloat = 900
    /// A drag moving back toward the corner faster than this cancels the peel.
    private static let cancelSpeed: CGFloat = 300
    /// Drag distance over which the corner catches up to the finger.
    private static let catchUpDistance: CGFloat = 90

    var parameters: Parameters
    var size: CGSize = .zero
    private(set) var phase: Phase
    private(set) var pull: CGVector
    private(set) var velocity: CGVector = .zero

    private var grabOffset: CGVector = .zero
    private var grabLocation: CGPoint = .zero
    private var peelDirection = CGVector(dx: 0.7071, dy: 0.7071)

    init(parameters: Parameters, isPeeled: Bool = false) {
        self.parameters = parameters
        self.phase = isPeeled ? .peeled : .resting
        self.pull = .zero
        self.pull = restPull
    }

    /// The idle hint curl. Slightly off 45° so it looks hand-lifted.
    var restPull: CGVector {
        CGVector(dx: parameters.hintSize * 1.05, dy: parameters.hintSize * 0.95)
    }

    /// Whether the simulation needs to be advanced every frame.
    var isAnimating: Bool { phase == .returning || phase == .peelingAway }

    var geometry: PeelGeometry { geometry(pull: pull) }

    func geometry(pull: CGVector) -> PeelGeometry {
        PeelGeometry(
            size: size,
            corner: parameters.corner,
            pull: pull,
            maxRadius: parameters.curlRadius
        )
    }

    /// 0 until the film is most of the way off, then rising to 1 as it leaves.
    var exitProgress: CGFloat {
        switch phase {
        case .peeled:
            return 1
        case .peelingAway, .returning:
            let clearing = clearingLength(direction: pull)
            guard clearing > 0 else { return 0 }
            return min(max((pull.length / clearing - 0.6) / 0.4, 0), 1)
        case .resting, .dragging:
            return 0
        }
    }

    // MARK: - Gesture

    /// Whether a touch at `location` may take hold of the film: either near the
    /// original corner or near the lifted tip.
    func canGrab(at location: CGPoint) -> Bool {
        guard phase == .resting || phase == .returning else { return false }
        let corner = parameters.corner.point(in: size)
        let grab = parameters.grabSize
        if abs(location.x - corner.x) <= grab && abs(location.y - corner.y) <= grab {
            return true
        }
        let tip = geometry.tip
        return hypot(location.x - tip.x, location.y - tip.y) <= grab * 0.6
    }

    /// Starts a drag. `currentPull` is what is on screen, which may differ from
    /// `pull` while the idle hint is animating.
    @discardableResult
    mutating func beginDrag(at location: CGPoint, currentPull: CGVector? = nil) -> Bool {
        guard canGrab(at: location) else { return false }
        if phase == .resting, let currentPull { pull = currentPull }
        let finger = inward(location)
        grabOffset = CGVector(dx: pull.dx - finger.dx, dy: pull.dy - finger.dy)
        grabLocation = location
        velocity = .zero
        phase = .dragging
        return true
    }

    mutating func drag(to location: CGPoint) {
        guard phase == .dragging else { return }
        // The corner does not jump to the finger on touch down. The gap between
        // them closes as the drag progresses.
        let travel = hypot(location.x - grabLocation.x, location.y - grabLocation.y)
        let remaining = max(0, 1 - travel / Self.catchUpDistance)
        let finger = inward(location)
        pull = clamped(CGVector(
            dx: finger.dx + grabOffset.dx * remaining,
            dy: finger.dy + grabOffset.dy * remaining
        ))
    }

    /// Ends a drag with the finger's velocity in view coordinates, in points per second.
    mutating func endDrag(velocity viewVelocity: CGVector) {
        guard phase == .dragging else { return }
        // `viewVector` is its own inverse.
        let release = parameters.corner.viewVector(fromInward: viewVelocity)
        velocity = release

        if shouldPeelAway(releaseVelocity: release) {
            startPeelingAway()
        } else {
            phase = .returning
        }
    }

    func shouldPeelAway(releaseVelocity: CGVector) -> Bool {
        let along = releaseVelocity.dot(pull.normalized)
        if along < -Self.cancelSpeed { return false }
        if along > Self.flickSpeed && pull.length > restPull.length * 1.3 { return true }

        let projected = clamped(CGVector(
            dx: pull.dx + releaseVelocity.dx * Self.projectionTime,
            dy: pull.dy + releaseVelocity.dy * Self.projectionTime
        ))
        let diagonal = hypot(size.width, size.height)
        return projected.length > diagonal * parameters.releaseThreshold
    }

    // MARK: - Programmatic control

    /// Removes the film without a gesture.
    mutating func peelAway() {
        guard phase != .peelingAway, phase != .peeled else { return }
        velocity = .zero
        startPeelingAway()
    }

    /// Lays a removed (or departing) film back down.
    mutating func restore() {
        guard phase == .peeled || phase == .peelingAway else { return }
        if phase == .peeled {
            let direction = restPull.normalized
            let length = clearingLength(direction: direction)
            pull = CGVector(dx: direction.dx * length, dy: direction.dy * length)
        }
        velocity = .zero
        phase = .returning
    }

    /// Skips straight to the removed or resting state.
    mutating func jump(toPeeled isPeeled: Bool) {
        phase = isPeeled ? .peeled : .resting
        pull = restPull
        velocity = .zero
    }

    // MARK: - Physics

    mutating func advance(by elapsed: CGFloat) {
        guard isAnimating, elapsed > 0 else { return }
        // Fixed small steps keep the springs stable if a frame is dropped.
        var remaining = min(elapsed, 0.1)
        while remaining > 0, isAnimating {
            let step = min(remaining, 1.0 / 240)
            remaining -= step
            switch phase {
            case .returning: stepReturn(step)
            case .peelingAway: stepPeel(step)
            default: break
            }
        }
    }

    private mutating func stepReturn(_ dt: CGFloat) {
        let target = restPull
        spring(toward: target, response: Self.returnResponse, damping: Self.returnDamping, dt: dt)

        // The film cannot pass through the surface it is stuck to: an
        // overshoot that reaches an edge bounces off it.
        if pull.dx < 0 {
            pull.dx = 0
            velocity.dx *= -0.3
        }
        if pull.dy < 0 {
            pull.dy = 0
            velocity.dy *= -0.3
        }

        let distance = hypot(pull.dx - target.dx, pull.dy - target.dy)
        if distance < 0.4 && velocity.length < 6 {
            pull = target
            velocity = .zero
            phase = .resting
        }
    }

    private mutating func startPeelingAway() {
        // Carry on in the direction the film was heading.
        let heading = CGVector(
            dx: max(pull.dx + velocity.dx * Self.projectionTime, 1),
            dy: max(pull.dy + velocity.dy * Self.projectionTime, 1)
        )
        peelDirection = heading.normalized

        // Give a slow release enough speed to leave decisively.
        let minimumSpeed = clearingLength(direction: peelDirection) * 1.6
        let shortfall = minimumSpeed - velocity.dot(peelDirection)
        if shortfall > 0 {
            velocity.dx += peelDirection.dx * shortfall
            velocity.dy += peelDirection.dy * shortfall
        }
        phase = .peelingAway
    }

    private mutating func stepPeel(_ dt: CGFloat) {
        let clearing = clearingLength(direction: peelDirection)
        // Aim past the finish line so the film does not crawl across it.
        let target = CGVector(
            dx: peelDirection.dx * clearing * 1.3,
            dy: peelDirection.dy * clearing * 1.3
        )
        spring(toward: target, response: Self.peelResponse, damping: Self.peelDamping, dt: dt)
        pull.dx = max(pull.dx, 0)
        pull.dy = max(pull.dy, 0)

        if pull.length >= clearingLength(direction: pull) {
            velocity = .zero
            phase = .peeled
        }
    }

    /// Semi-implicit Euler step of a damped spring.
    private mutating func spring(toward target: CGVector, response: CGFloat, damping: CGFloat, dt: CGFloat) {
        let omega = 2 * .pi / response
        let stiffness = omega * omega
        let friction = 2 * damping * omega
        velocity.dx += (stiffness * (target.dx - pull.dx) - friction * velocity.dx) * dt
        velocity.dy += (stiffness * (target.dy - pull.dy) - friction * velocity.dy) * dt
        pull.dx += velocity.dx * dt
        pull.dy += velocity.dy * dt
    }

    // MARK: - Helpers

    private func clearingLength(direction: CGVector) -> CGFloat {
        PeelGeometry.clearingPullLength(
            size: size,
            direction: direction,
            maxRadius: parameters.curlRadius
        )
    }

    private func inward(_ location: CGPoint) -> CGVector {
        let corner = parameters.corner.point(in: size)
        return parameters.corner.viewVector(
            fromInward: CGVector(dx: location.x - corner.x, dy: location.y - corner.y)
        )
    }

    /// The corner can be dragged anywhere inward of itself, including well past
    /// the far edges, but not outward.
    private func clamped(_ pull: CGVector) -> CGVector {
        CGVector(
            dx: min(max(pull.dx, 0), size.width * 2.5),
            dy: min(max(pull.dy, 0), size.height * 2.5)
        )
    }
}
