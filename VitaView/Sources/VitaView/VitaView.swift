import SwiftUI

struct VitaView: ViewModifier {
    @State private var dragLocation: CGPoint = .zero
    @State private var dragTranslation: CGSize = .zero
    
    private let overlayColor: Color
    
    init(overlayColor: Color = .yellow) {
        self.overlayColor = overlayColor
    }
    
    func body(content: Content) -> some View {
        ZStack {
            GeometryReader { geometry in
                content
                    .overlay {
                        overlayColor
                            .mask(PeelShape(
                                dragLocation: dragLocation,
                                dragTranslation: dragTranslation
                            ))
                            .gesture(
                                DragGesture()
                                    .onChanged {
                                        dragLocation = $0.location
                                        dragTranslation = $0.translation
                                    }
                            )
                    }
                
                
            }
        }
    }
}

struct PeelShape: Shape {
    let dragLocation: CGPoint
    let dragTranslation: CGSize
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        
        // Prevent drag gesture from going outside view bounds; for now this is only intended to handle the case of dragging from the bottom-left corner
        guard dragLocation.x > 0, dragLocation.x < rect.width, dragLocation.y > 0, dragLocation.y < rect.height else {
            return path
        }
        
        let bottomLeftCorner = CGPoint(x: 0, y: rect.height) // (0.0, 300.0)
        
        let yFromBottomLeft = rect.height - abs(dragLocation.y)
        
        let w = abs(dragLocation.x)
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

extension View {
    public func vitaView() -> some View {
        modifier(VitaView())
    }
}
