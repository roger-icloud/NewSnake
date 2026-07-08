import SwiftUI

struct BallView: View {
    let number: Int
    let table: Int
    let isActive: Bool
    let hintDelay: TimeInterval?
    var opacity: Double = 1.0

    @State private var hintOpacity: Double = 0
    
    private var ballColor: Color {
        return GameModel.colorForTable(table)
    }

    var body: some View {
        ZStack {
            Circle().fill(ballColor.opacity(0.95))
            Circle().stroke(Color.white, lineWidth: 3)
            Text("\(number)")
                .font(.custom("ChalkboardSE-Bold", size: 24))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .padding(.horizontal, 4)
                .foregroundColor(.white)
        }
        .opacity(opacity)
        .shadow(color: hintOpacity > 0 ? Color.yellow : Color.clear, radius: 12)
        .shadow(radius: isActive ? 8 : 2)
        .onChange(of: isActive) { newValue in applyHint(active: newValue) }
        .onAppear { applyHint(active: isActive) }
    }

    private func applyHint(active: Bool) {
        guard active, let delay = hintDelay else { hintOpacity = 0; return }
        withAnimation(.easeInOut(duration: 0.5).delay(delay)) { hintOpacity = 1 }
    }
}
