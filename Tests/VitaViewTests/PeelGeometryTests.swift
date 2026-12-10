import CoreGraphics
import Testing
@testable import VitaView

private let size = CGSize(width: 400, height: 700)

private func close(_ a: CGPoint, _ b: CGPoint, tolerance: CGFloat = 0.001) -> Bool {
    hypot(a.x - b.x, a.y - b.y) < tolerance
}

@Suite struct PeelGeometryTests {
    @Test(arguments: PeelCorner.allCases)
    func cornerSitsExactlyAtTheTip(corner: PeelCorner) {
        for pull in [CGVector(dx: 5, dy: 3), CGVector(dx: 60, dy: 50), CGVector(dx: 300, dy: 20),
                     CGVector(dx: 0, dy: 400), CGVector(dx: 700, dy: 900)] {
            let geometry = PeelGeometry(size: size, corner: corner, pull: pull, maxRadius: 30)
            #expect(close(geometry.screenPosition(ofFilmPoint: geometry.cornerPoint), geometry.tip))
        }
    }

    @Test func tipIsMeasuredInwardFromTheCorner() {
        let pull = CGVector(dx: 100, dy: 80)
        let geometry = PeelGeometry(size: size, corner: .topTrailing, pull: pull, maxRadius: 30)
        #expect(geometry.tip == CGPoint(x: 300, y: 80))
    }

    @Test func filmBehindTheFoldDoesNotMove() {
        let geometry = PeelGeometry(
            size: size, corner: .topTrailing, pull: CGVector(dx: 100, dy: 80), maxRadius: 30
        )
        let farCorner = CGPoint(x: 0, y: 700)
        #expect(geometry.screenPosition(ofFilmPoint: farCorner) == farCorner)
    }

    /// The curl has no jumps where the cylinder meets the flat parts.
    @Test func surfaceIsContinuous() {
        let geometry = PeelGeometry(
            size: size, corner: .topTrailing, pull: CGVector(dx: 200, dy: 150), maxRadius: 30
        )
        let fold = geometry.foldPoint
        let n = geometry.normal
        var previous: CGPoint?
        for s in stride(from: -50.0, through: 200.0, by: 0.5) {
            let film = CGPoint(x: fold.x + n.dx * s, y: fold.y + n.dy * s)
            let screen = geometry.screenPosition(ofFilmPoint: film)
            if let previous {
                #expect(hypot(screen.x - previous.x, screen.y - previous.y) <= 0.501)
            }
            previous = screen
        }
    }

    @Test func radiusShrinksForSmallPullsAndIsCapped() {
        #expect(PeelGeometry.radius(forPullLength: 0, maxRadius: 30) == 0)
        #expect(PeelGeometry.radius(forPullLength: 20, maxRadius: 30) < 6)
        #expect(PeelGeometry.radius(forPullLength: 1000, maxRadius: 30) == 30)
    }

    @Test func clearingLengthRemovesEveryPointFromTheBounds() {
        for direction in [CGVector(dx: 1, dy: 1), CGVector(dx: 1, dy: 0), CGVector(dx: 0.2, dy: 1)] {
            let unit = direction.normalized
            let length = PeelGeometry.clearingPullLength(size: size, direction: unit, maxRadius: 30)
            let geometry = PeelGeometry(
                size: size, corner: .topTrailing,
                pull: CGVector(dx: unit.dx * length, dy: unit.dy * length), maxRadius: 30
            )
            let bounds = CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1)
            for x in stride(from: 0.0, through: 400.0, by: 20) {
                for y in stride(from: 0.0, through: 700.0, by: 20) {
                    let screen = geometry.screenPosition(ofFilmPoint: CGPoint(x: x, y: y))
                    #expect(!bounds.contains(screen))
                }
            }
        }
    }
}
