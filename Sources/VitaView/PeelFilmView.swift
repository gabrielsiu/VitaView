import SwiftUI

/// Draws the film, feeds it touches, and drives its physics once per frame.
struct PeelFilmView<Film: View>: View {
    @Binding var isPeeled: Bool
    let configuration: PeelConfiguration
    let size: CGSize
    let film: Film

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection

    @State private var simulation: PeelSimulation
    @State private var lastFrame: Date?
    /// Start of the current idle spell, so the hint animation always begins from rest.
    @State private var idleStart = Date()
    /// Set while a touch that missed the corner is still down.
    @State private var ignoringTouch = false
    @State private var grabCount = 0
    /// Resets automatically when a gesture ends *or is cancelled*.
    @GestureState private var isTouching = false

    init(isPeeled: Binding<Bool>, configuration: PeelConfiguration, size: CGSize, film: Film) {
        _isPeeled = isPeeled
        self.configuration = configuration
        self.size = size
        self.film = film
        _simulation = State(initialValue: PeelSimulation(
            parameters: .init(configuration),
            isPeeled: isPeeled.wrappedValue
        ))
    }

    private var parameters: PeelSimulation.Parameters {
        // Leading and trailing swap sides in right-to-left layouts.
        let corner = layoutDirection == .rightToLeft ? configuration.corner.mirrored : configuration.corner
        return .init(configuration, corner: corner)
    }

    /// Radii in shader order: top left, top right, bottom right, bottom left.
    private var shaderCornerRadii: Shader.Argument {
        let r = configuration.cornerRadii
        if layoutDirection == .rightToLeft {
            return .float4(r.topTrailing, r.topLeading, r.bottomLeading, r.bottomTrailing)
        }
        return .float4(r.topLeading, r.topTrailing, r.bottomTrailing, r.bottomLeading)
    }

    /// The simulation with this frame's size and settings applied.
    private var current: PeelSimulation {
        var copy = simulation
        copy.size = size
        copy.update(parameters: parameters)
        return copy
    }

    private var animatesHint: Bool { configuration.animatesHint && !reduceMotion }

    private var needsFrames: Bool {
        simulation.isAnimating || (simulation.phase == .resting && animatesHint)
    }

    var body: some View {
        ZStack {
            if simulation.phase != .peeled {
                TimelineView(.animation(paused: !needsFrames)) { timeline in
                    curledFilm(current, at: timeline.date)
                        .onChange(of: timeline.date) { _, date in advance(to: date) }
                }
                .contentShape(Rectangle())
                .gesture(dragGesture, including: simulation.phase == .peelingAway ? .subviews : .all)
                .accessibilityElement(children: .contain)
                .accessibilityAction(named: Text("Peel off cover")) { isPeeled = true }
            }
        }
        .frame(width: size.width, height: size.height)
        .onChange(of: isPeeled) { _, peeled in setPeeled(peeled) }
        .onChange(of: parameters) { _, parameters in
            var next = simulation
            next.update(parameters: parameters)
            guard next != simulation else { return }
            simulation = next
        }
        .onChange(of: isTouching) { _, touching in
            // `onEnded` is skipped when the system cancels a gesture.
            if !touching { finishDrag(velocity: .zero) }
        }
        .sensoryFeedback(trigger: grabCount) { _, _ in
            configuration.hapticsEnabled ? .impact(weight: .light) : nil
        }
        .sensoryFeedback(trigger: simulation.phase) { _, phase in
            configuration.hapticsEnabled && phase == .peelingAway ? .impact(weight: .heavy) : nil
        }
    }

    // MARK: - Rendering

    private func curledFilm(_ simulation: PeelSimulation, at date: Date) -> some View {
        let geometry = simulation.geometry(pull: displayedPull(simulation, at: date))
        // The shader can only draw inside the layer, so pad it to leave room
        // for the flap to hang outside the film's bounds.
        // Keep it modest: GPU textures have a maximum size.
        let margin = min(max(size.width, size.height) * 0.35, 160)
        let layerSize = CGSize(width: size.width + margin * 2, height: size.height + margin * 2)

        let shader = Shader(
            function: ShaderFunction(library: .bundle(.module), name: "vitaPeelCurl"),
            arguments: [
                .float2(margin, margin),
                .float2(size.width, size.height),
                shaderCornerRadii,
                .float2(geometry.foldPoint.x, geometry.foldPoint.y),
                .float2(geometry.normal.dx, geometry.normal.dy),
                .float(geometry.radius),
                .float(geometry.cornerArcLength),
                .color(configuration.backColor),
                .float(configuration.showThrough),
                .float(configuration.shadowOpacity),
                .float(configuration.shininess),
                .float(1 - simulation.exitProgress),
            ]
        )

        return film
            .frame(width: size.width, height: size.height)
            .clipped()
            .padding(margin)
            // Flatten first so that the shader sees a single image.
            .compositingGroup()
            // The shader only samples within the film, which is inside this
            // layer, so no extra offset is needed. A large one would make
            // SwiftUI allocate an oversized texture and draw nothing.
            .layerEffect(shader, maxSampleOffset: .zero)
            .frame(width: layerSize.width, height: layerSize.height)
            .frame(width: size.width, height: size.height)
    }

    /// The simulated pull, plus the idle "breathing" of the hint corner.
    private func displayedPull(_ simulation: PeelSimulation, at date: Date) -> CGVector {
        guard simulation.phase == .resting, animatesHint else { return simulation.pull }
        let time = max(date.timeIntervalSince(idleStart), 0)
        let lift = (1 - cos(time * 2 * .pi / 2.8)) / 2
        let scale = 1 + 0.22 * lift
        return CGVector(dx: simulation.pull.dx * scale, dy: simulation.pull.dy * scale)
    }

    // MARK: - Updates

    private func advance(to date: Date) {
        guard simulation.isAnimating else {
            lastFrame = nil
            return
        }
        // The first frame of an animation has no predecessor; assume 60 fps.
        let elapsed = lastFrame.map { date.timeIntervalSince($0) } ?? 1.0 / 60
        lastFrame = date

        var next = current
        next.advance(by: elapsed)
        simulation = next

        if !next.isAnimating {
            lastFrame = nil
            idleStart = date
            if next.phase == .peeled { isPeeled = true }
        }
    }

    private func setPeeled(_ peeled: Bool) {
        var next = current
        if reduceMotion {
            next.jump(toPeeled: peeled)
        } else if peeled {
            next.peelAway()
        } else {
            next.restore()
        }
        guard next != simulation else { return }
        lastFrame = nil
        idleStart = Date()
        simulation = next
    }

    // MARK: - Gesture

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isTouching) { _, touching, _ in touching = true }
            .onChanged { value in
                if simulation.phase != .dragging {
                    guard !ignoringTouch else { return }
                    var next = current
                    let shown = displayedPull(next, at: Date())
                    guard next.beginDrag(at: value.startLocation, currentPull: shown) else {
                        ignoringTouch = true
                        return
                    }
                    next.drag(to: value.location)
                    simulation = next
                    grabCount += 1
                } else {
                    var next = current
                    next.drag(to: value.location)
                    simulation = next
                }
            }
            .onEnded { value in
                finishDrag(velocity: CGVector(dx: value.velocity.width, dy: value.velocity.height))
            }
    }

    private func finishDrag(velocity: CGVector) {
        ignoringTouch = false
        guard simulation.phase == .dragging else { return }
        var next = current
        next.endDrag(velocity: velocity)
        lastFrame = nil
        simulation = next
    }
}
