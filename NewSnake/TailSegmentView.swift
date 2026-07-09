import SwiftUI

struct TailSegmentView: View {
    let number: Int
    let table: Int
    var opacity: Double = 1.0

    var body: some View {
        ZStack {
            let fillColor = GameModel.colorForTable(table).opacity(0.70)
            Circle().fill(fillColor)
            Circle().stroke(Color.white.opacity(0.85), lineWidth: 3)
            Text("\(number)")
                .font(.custom("ChalkboardSE-Bold", size: 22))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .padding(.horizontal, 4)
                .foregroundColor(.white)
        }
        .opacity(opacity)
        .shadow(radius: 3)
    }
}
