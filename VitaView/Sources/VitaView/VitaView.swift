import SwiftUI

struct VitaView: ViewModifier {
    @State private var dragLocation: CGPoint = .init(x: 0, y: 300)
    @State private var dragTranslation: CGSize = .zero
    
    private let coverType: CoverType
    
    init(coverType: CoverType) {
        self.coverType = coverType
    }
    
    func body(content: Content) -> some View {
        content
            .overlay {
                GeometryReader { geometry in
                    ZStack {
                        coverView
                            .mask({
                                let calculatedPoints = calculatePoints(rect: geometry.size)
                                PeelShape(
                                    point1: calculatedPoints.point1,
                                    point2: calculatedPoints.point2
                                )
                            })
                            .background(
                                Color.clear.preference(
                                    key: PeelShapePoints.self,
                                    value: calculatePoints(rect: geometry.size)
                                )
                            )
                            .gesture(
                                DragGesture()
                                    .onChanged {
                                        dragLocation = $0.location
                                        dragTranslation = $0.translation
                                    }
                                    .onEnded { _ in
                                        withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) {
                                            dragLocation = .init(x: 0, y: geometry.size.height)
                                            dragTranslation = .zero
                                        }
                                    }
                            )
                        
                        Image("colors3")
                            .resizable()
                            .mask({PeelShape2(
                                dragLocation: dragLocation,
                                dragTranslation: dragTranslation
                            )})
                            .allowsHitTesting(false)
                            .scaleEffect(x: 1.0, y: -1.0)
                            .border(.purple, width: 3)
                            .rotationEffect(.degrees(90))
                            .rotationEffect(.radians(getAngle(rect: geometry.size)))
                            .offset(x: xOffset(rect: geometry.size), y: yOffset(rect: geometry.size))
                    }

                }
            }
    }
    
    @ViewBuilder
    private var coverView: some View {
        switch coverType {
        case .color(let color):
            color
        case .image(let imageName, let contentMode):
            if let contentMode {
                Image(imageName)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                Image(imageName)
                    .resizable()
            }
        }
    }
    
    private func calculatePoints(rect: CGSize) -> PeelPoints {
        guard dragTranslation != .zero else {
            return .init(point1: CGPoint(x: 0, y: rect.height), point2: CGPoint(x: 0, y: rect.height))
        }
        
        let normalizedDragLocation = CGPoint(
            x: dragLocation.x < 0 ? 0.1 : (dragLocation.x > rect.width ? rect.width : dragLocation.x),
            y: dragLocation.y < 0 ? 0 : (dragLocation.y > rect.height ? rect.height - 0.1 : dragLocation.y)
        )
        
        let yFromBottomLeft = rect.height - abs(normalizedDragLocation.y)
        
        let w = abs(normalizedDragLocation.x)
        let h = yFromBottomLeft
        
        let tanAngle = w / h
        let h2 = w * tanAngle
        let w2 = (h + h2) / tanAngle
        
        let point1 = CGPoint(x: 0, y: rect.height - h - h2)
        let point2 = CGPoint(x: w2, y: rect.height)
        return .init(point1: point1, point2: point2)
    }
    
    private func getAngle(rect: CGSize) -> CGFloat {
        guard dragTranslation != .zero else {
            return .zero
        }
        
        let normalizedDragLocation = CGPoint(
            x: dragLocation.x < 0 ? 0 : (dragLocation.x > rect.width ? rect.width : dragLocation.x),
            y: dragLocation.y < 0 ? 0 : (dragLocation.y > rect.height ? rect.height - 0 : dragLocation.y)
        )
        
        let yFromBottomLeft = rect.height - abs(normalizedDragLocation.y)
        let w = abs(normalizedDragLocation.x)
        let h = yFromBottomLeft
        
        let tanAngle = h / w
        let degreesInRadians = atan(tanAngle)
        return ((CGFloat.pi / 4) - degreesInRadians) * 2
    }
    
    func xOffset(rect: CGSize) -> Double {
        let normalizedDragLocation = CGPoint(
            x: dragLocation.x < 0 ? 0 : (dragLocation.x > rect.width ? rect.width : dragLocation.x),
            y: dragLocation.y < 0 ? 0 : (dragLocation.y > rect.height ? rect.height - 0 : dragLocation.y)
        )
        
        let yFromBottomLeft = rect.height - abs(normalizedDragLocation.y)
        let w = abs(normalizedDragLocation.x)
        let h = yFromBottomLeft
        
        return -rect.width + 2*w
    }
    
    func yOffset(rect: CGSize) -> Double {
        let normalizedDragLocation = CGPoint(
            x: dragLocation.x < 0 ? 0 : (dragLocation.x > rect.width ? rect.width : dragLocation.x),
            y: dragLocation.y < 0 ? 0 : (dragLocation.y > rect.height ? rect.height - 0 : dragLocation.y)
        )
        
        let yFromBottomLeft = rect.height - abs(normalizedDragLocation.y)
        let w = abs(normalizedDragLocation.x)
        let h = yFromBottomLeft
        
        return rect.height - 2*h
    }
}

struct PeelShape: Shape {
    var point1: CGPoint
    var point2: CGPoint
    
    var animatableData: AnimatablePair<CGPoint.AnimatableData, CGPoint.AnimatableData> {
        get {
            AnimatablePair(point1.animatableData, point2.animatableData)
        }
        set {
            point1.animatableData = newValue.first
            point2.animatableData = newValue.second
        }
    }
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: point1)
        path.addLine(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: rect.width, y: 0))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: point2)
        path.closeSubpath()
        
        // Logic if the drag point will exceed top left corner; delete later, seemingly not needed
        /*
        let w3 = (rect.height - h) / tanAngle
        
        let angleInRads = atan(tanAngle)
        let alpha = (Double.pi / 2) - angleInRads
        let w4 = h / tan(alpha)
        
        path.move(to: CGPoint(x: rect.width - w4 - w3, y: 0))
        path.addLine(to: CGPoint(x: rect.width, y: 0))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: w + w4, y: rect.height))
        path.closeSubpath()
        */
        
        return path
    }
}

struct PeelShape2: Shape {
    var dragLocation: CGPoint
    var dragTranslation: CGSize
    
    var animatableData: AnimatablePair<CGPoint.AnimatableData, CGSize.AnimatableData> {
        get {
            AnimatableData(dragLocation.animatableData, dragTranslation.animatableData)
        }
        set {
            dragLocation.animatableData = newValue.first
            dragTranslation.animatableData = newValue.second
        }
    }
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        
        let normalizedDragLocation = CGPoint(
            x: dragLocation.x < 0 ? 0.1 : (dragLocation.x > rect.width ? rect.width : dragLocation.x),
            y: dragLocation.y < 0 ? 0 : (dragLocation.y > rect.height ? rect.height - 0.1 : dragLocation.y)
        )
        
        let yFromBottomLeft = rect.height - abs(normalizedDragLocation.y)
        
        let w = abs(normalizedDragLocation.x)
        let h = yFromBottomLeft
        
        let tanAngle = w / h
        let h2 = w * tanAngle
        let w2 = (h + h2) / tanAngle
        
        path.move(to: .init(x: 0, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height - h - h2))
        path.addLine(to: CGPoint(x: w2, y: rect.height))
        path.closeSubpath()
        
        return path
    }
}

private struct PeelPoints: Equatable {
    let point1: CGPoint
    let point2: CGPoint
}

private struct PeelShapePoints: PreferenceKey {
    static let defaultValue: PeelPoints = .init(point1: .zero, point2: .zero)
    static func reduce(value: inout PeelPoints, nextValue: () -> PeelPoints) {
        value = nextValue()
    }
}

public enum CoverType {
    case color(_ color: Color)
    case image(imageName: String, contentMode: ContentMode?)
}

extension View {
    public func vitaView(coverType: CoverType) -> some View {
        modifier(VitaView(coverType: coverType))
    }
}
