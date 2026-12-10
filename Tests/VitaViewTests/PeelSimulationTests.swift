import CoreGraphics
import Testing
@testable import VitaView

private let size = CGSize(width: 400, height: 700)

private func makeSimulation(corner: PeelCorner = .topTrailing, isPeeled: Bool = false) -> PeelSimulation {
    var simulation = PeelSimulation(
        parameters: .init(PeelConfiguration(corner: corner)),
        isPeeled: isPeeled
    )
    simulation.size = size
    return simulation
}

/// Runs the physics until it stops, returning the number of seconds taken.
@discardableResult
private func settle(_ simulation: inout PeelSimulation) -> Double {
    var time = 0.0
    while simulation.isAnimating, time < 10 {
        simulation.advance(by: 1.0 / 120)
        time += 1.0 / 120
    }
    return time
}

@Suite struct PeelSimulationTests {
    @Test func onlyTheCornerCanBeGrabbed() {
        let simulation = makeSimulation()
        #expect(simulation.canGrab(at: CGPoint(x: 390, y: 10)))
        #expect(!simulation.canGrab(at: CGPoint(x: 10, y: 10)))
        #expect(!simulation.canGrab(at: CGPoint(x: 200, y: 350)))
    }

    @Test func cornerDoesNotJumpOnTouchDownThenCatchesUpToTheFinger() {
        var simulation = makeSimulation()
        let start = CGPoint(x: 395, y: 5)
        simulation.beginDrag(at: start)
        simulation.drag(to: start)
        #expect(abs(simulation.pull.dx - simulation.restPull.dx) < 0.001)

        simulation.drag(to: CGPoint(x: 220, y: 200))
        #expect(simulation.geometry.tip == CGPoint(x: 220, y: 200))
    }

    @Test func cornerCannotBePulledOutward() {
        var simulation = makeSimulation()
        simulation.beginDrag(at: CGPoint(x: 395, y: 5))
        simulation.drag(to: CGPoint(x: 600, y: -300))
        #expect(simulation.pull == .zero)
    }

    @Test func shortSlowDragSpringsBackWithOvershoot() {
        var simulation = makeSimulation()
        simulation.beginDrag(at: CGPoint(x: 395, y: 5))
        simulation.drag(to: CGPoint(x: 260, y: 140))
        simulation.endDrag(velocity: .zero)
        #expect(simulation.phase == .returning)

        var smallest = CGFloat.infinity
        while simulation.isAnimating {
            simulation.advance(by: 1.0 / 120)
            smallest = min(smallest, simulation.pull.length)
        }
        #expect(smallest < simulation.restPull.length - 1)
        #expect(simulation.phase == .resting)
        #expect(simulation.pull == simulation.restPull)
    }

    @Test func longDragPeelsOff() {
        var simulation = makeSimulation()
        simulation.beginDrag(at: CGPoint(x: 395, y: 5))
        simulation.drag(to: CGPoint(x: 80, y: 360))
        simulation.endDrag(velocity: .zero)
        #expect(simulation.phase == .peelingAway)

        let time = settle(&simulation)
        #expect(simulation.phase == .peeled)
        #expect(time < 1)
    }

    @Test func quickFlickPeelsOff() {
        var simulation = makeSimulation()
        simulation.beginDrag(at: CGPoint(x: 395, y: 5))
        simulation.drag(to: CGPoint(x: 290, y: 110))
        // Leftward and downward: away from the top trailing corner.
        simulation.endDrag(velocity: CGVector(dx: -1200, dy: 1200))
        #expect(simulation.phase == .peelingAway)
    }

    @Test func flickingBackCancelsEvenPastTheThreshold() {
        var simulation = makeSimulation()
        simulation.beginDrag(at: CGPoint(x: 395, y: 5))
        simulation.drag(to: CGPoint(x: 80, y: 360))
        simulation.endDrag(velocity: CGVector(dx: 900, dy: -900))
        #expect(simulation.phase == .returning)
        settle(&simulation)
        #expect(simulation.phase == .resting)
    }

    @Test func returningFilmCanBeCaughtMidAir() {
        var simulation = makeSimulation()
        simulation.beginDrag(at: CGPoint(x: 395, y: 5))
        simulation.drag(to: CGPoint(x: 240, y: 160))
        simulation.endDrag(velocity: .zero)
        simulation.advance(by: 0.05)
        let caught = simulation.beginDrag(at: simulation.geometry.tip)
        #expect(caught)
        #expect(simulation.phase == .dragging)
    }

    @Test(arguments: PeelCorner.allCases)
    func everyCornerPeelsTowardTheOppositeOne(corner: PeelCorner) {
        var simulation = makeSimulation(corner: corner)
        let from = corner.point(in: size)
        let to = CGPoint(x: size.width - from.x, y: size.height - from.y)
        let grabbed = simulation.beginDrag(at: from)
        #expect(grabbed)
        simulation.drag(to: to)
        simulation.endDrag(velocity: .zero)
        settle(&simulation)
        #expect(simulation.phase == .peeled)
    }

    @Test func programmaticPeelAndRestore() {
        var simulation = makeSimulation()
        simulation.peelAway()
        settle(&simulation)
        #expect(simulation.phase == .peeled)
        #expect(simulation.exitProgress == 1)

        simulation.restore()
        settle(&simulation)
        #expect(simulation.phase == .resting)
        #expect(simulation.pull == simulation.restPull)
    }

    @Test func filmStartingPeeledCanBeLaidDown() {
        var simulation = makeSimulation(isPeeled: true)
        simulation.restore()
        settle(&simulation)
        #expect(simulation.phase == .resting)
    }

    @Test func droppedFramesDoNotDestabilizeTheSpring() {
        var simulation = makeSimulation()
        simulation.beginDrag(at: CGPoint(x: 395, y: 5))
        simulation.drag(to: CGPoint(x: 240, y: 160))
        simulation.endDrag(velocity: .zero)
        for _ in 0..<40 where simulation.isAnimating {
            simulation.advance(by: 0.5)
            #expect(simulation.pull.length < 400)
        }
        #expect(simulation.phase == .resting)
    }
}
