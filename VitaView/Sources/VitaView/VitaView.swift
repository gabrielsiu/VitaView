import SwiftUI

struct VitaView: ViewModifier {
    @State private var dragLocation: CGPoint = .zero
    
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
                            .mask(PeelShape(dragLocation: dragLocation, size: geometry.size))
                            .gesture(
                                DragGesture()
                                    .onChanged { value in
                                        dragLocation = value.location
                                    }
                            )
                    }
                
                
            }
        }
    }
}

struct PeelShape: Shape {
    let dragLocation: CGPoint
    let size: CGSize
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        
        let yFromBottomLeft = rect.height - abs(dragLocation.y)
        
        let w = abs(dragLocation.x)
        let h = yFromBottomLeft
        
        let tanAngle = w / h
        let h2 = w * tanAngle
        let w2 = (h + h2) / tanAngle
        
        path.move(to: CGPoint(x: 0, y: rect.height - h))
        path.addLine(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: rect.width, y: 0))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: w, y: rect.height))
        path.addLine(to: CGPoint(x: w, y: rect.height - h))
        path.closeSubpath()
        
        return path
    }
}

extension View {
    public func vitaView() -> some View {
        modifier(VitaView())
    }
}
