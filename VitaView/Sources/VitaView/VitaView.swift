import SwiftUI

struct VitaView: ViewModifier {
    @State private var dragAmount: CGSize = .zero
    
    func body(content: Content) -> some View {
        ZStack {
            content
                .overlay {
                    ZStack(alignment: .bottomLeading) {
                        Color.blue
                        Color.green
                            .frame(width: 50, height: 50)
                            .gesture(
                                DragGesture()
                                    .onChanged {
                                        dragAmount = $0.translation
                                    }
                            )
                    }
                }
        }
    }
}

extension View {
    public func vitaView() -> some View {
        modifier(VitaView())
    }
}
