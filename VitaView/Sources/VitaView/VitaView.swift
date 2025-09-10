import SwiftUI

struct VitaView: ViewModifier {
    @State private var dragLocation: CGPoint = .zero
    @State private var dragTranslation: CGSize = .zero
    
    private let coverType: CoverType
    
    init(coverType: CoverType) {
        self.coverType = coverType
    }
    
    func body(content: Content) -> some View {
        content
            .overlay {
                GeometryReader { geometry in
                    coverView
                        .mask({PeelShape(
                            dragLocation: dragLocation,
                            dragTranslation: dragTranslation
                        )})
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
                }
            }
            .clipped()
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
}

struct PeelShape: Shape {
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
        
        guard dragTranslation != .zero else {
            path.addRect(rect)
            return path
        }
        
        let normalizedDragLocation = CGPoint(
            x: dragLocation.x < 0 ? 0.1 : (dragLocation.x > rect.width ? rect.width : dragLocation.x),
            y: dragLocation.y < 0 ? 0 : (dragLocation.y > rect.height ? rect.height - 0.1 : dragLocation.y)
        )
        
        let bottomLeftCorner = CGPoint(x: 0, y: rect.height) // (0.0, 300.0)
        
        let yFromBottomLeft = rect.height - abs(normalizedDragLocation.y)
        
        let w = abs(normalizedDragLocation.x)
        let h = yFromBottomLeft
        
        let tanAngle = w / h
        let h2 = w * tanAngle
        let w2 = (h + h2) / tanAngle
        
        path.move(to: CGPoint(x: 0, y: rect.height - h - h2))
        path.addLine(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: rect.width, y: 0))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: w2, y: rect.height))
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

public enum CoverType {
    case color(_ color: Color)
    case image(imageName: String, contentMode: ContentMode?)
}

extension View {
    public func vitaView(coverType: CoverType) -> some View {
        modifier(VitaView(coverType: coverType))
    }
}
