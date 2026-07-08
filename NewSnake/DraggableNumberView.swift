import SwiftUI

struct DraggableNumberView: View {
    let number: Int
    let table: Int
    let coordinateSpaceName: String
    let onDragChanged: (CGSize) -> Void
    let onDragEnded: (CGSize) -> Void
    
    @State private var dragOffset: CGSize = .zero
    @State private var isDragging: Bool = false
    
    private var numberColor: Color {
        let c = TableColors.colorComponentsForTable(table)
        return Color(red: c.red, green: c.green, blue: c.blue)
    }
    
    var body: some View {
        Text("\(number)")
            .font(.custom("ChalkboardSE-Bold", size: 24))
            .foregroundColor(.white)
            .frame(width: 56, height: 56)
            .background(
                Circle()
                    .fill(numberColor)
                    .overlay(
                        Circle()
                            .stroke(Color.white, lineWidth: 3)
                    )
            )
            .shadow(color: isDragging ? Color.black.opacity(0.3) : Color.black.opacity(0.1), 
                   radius: isDragging ? 8 : 4, y: isDragging ? 4 : 2)
            .scaleEffect(isDragging ? 1.1 : 1.0)
            .offset(dragOffset)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        dragOffset = value.translation
                        onDragChanged(value.translation)
                    }
                    .onEnded { value in
                        onDragEnded(value.translation)
                        dragOffset = .zero
                    }
            )
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isDragging)
    }
}

struct DevelopmentLogButton: View {
    var body: some View {
        Button(action: {
            // Development log functionality - can be implemented later
        }) {
            Image(systemName: "ladybug")
                .font(.system(size: 16))
                .foregroundColor(.secondary)
                .padding(8)
                .background(Color(.systemBackground).opacity(0.8))
                .clipShape(Circle())
                .shadow(radius: 2)
        }
    }
}
