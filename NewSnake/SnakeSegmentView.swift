import SwiftUI

struct SnakeSegmentView: View {
    let number: Int
    let table: Int
    let isBlank: Bool
    let state: SegmentState
    let isHovered: Bool
    let isError: Bool
    let size: CGFloat
    var magnifyScale: CGFloat = 1.0
    
    private var snakeColor: Color {
        let c = TableColors.colorComponentsForTable(table)
        return Color(red: c.red, green: c.green, blue: c.blue)
    }
    
    private var fillOpacity: Double {
        if isBlank && state == .blank {
            return 0.0  // No fill color for blank segments
        } else if isBlank && state == .correct {
            return 1.0  // Full opacity when correctly filled
        } else {
            return 1.0  // Filled segments always show
        }
    }
    
    var body: some View {
        ZStack {
            Circle()
                .fill(snakeColor.opacity(fillOpacity))
                .frame(width: size, height: size)
                .overlay(
                    Circle()
                        .stroke(Color.white, lineWidth: 3)
                )
            
            if !isBlank || state == .correct {
                // Show number for filled segments or correctly filled blanks
                Text("\(number)")
                    .font(.custom("ChalkboardSE-Bold", size: size * 0.4 * magnifyScale))
                    .foregroundColor(.white)
            }
            // Blank segments show nothing - the empty circle speaks for itself
        }
        .scaleEffect(isHovered ? 1.1 : 1.0)
        .shadow(color: isError ? Color.red : Color.black.opacity(0.2), 
               radius: isError ? 8 : 4, 
               y: isError ? 4 : 2)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isHovered)
        .animation(.easeInOut(duration: 0.3), value: isError)
        .animation(.easeInOut(duration: 0.5), value: fillOpacity)  // Fade in when filled
    }
}
