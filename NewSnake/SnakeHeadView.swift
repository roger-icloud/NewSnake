import SwiftUI

struct SnakeHeadView: View {
    let color: Color
    let diameter: CGFloat
    let tableNumber: Int?
    var magnifyScale: CGFloat = 1.0

    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [color, color.opacity(0.7)],
                                     center: .topLeading,
                                     startRadius: 4,
                                     endRadius: diameter))
                .overlay(Circle().stroke(Color.black, lineWidth: 4))
                .overlay(Circle().stroke(Color.white, lineWidth: 3))
                .shadow(radius: 6)
                .frame(width: diameter, height: diameter)

            if let tableNumber {
                Text("\(tableNumber)")
                    .font(.system(size: diameter * 0.4 * magnifyScale, weight: .bold))
                    .foregroundColor(.white)
            }
        }
    }
}
