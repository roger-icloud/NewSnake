import SwiftUI

struct WellDoneDialog: View {
    let hasNext: Bool
    let onYes: () -> Void
    let onNo: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.4).ignoresSafeArea()

            VStack(spacing: 20) {
                Text("Well Done!")
                    .font(.custom("ChalkboardSE-Bold", size: 32))
                    .foregroundColor(.green)

                Text(hasNext ? "Load next table?" : "You've finished every table!")
                    .font(.custom("ChalkboardSE-Regular", size: 18))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                HStack(spacing: 20) {
                    Button(action: onNo) {
                        Text("No")
                            .font(.custom("ChalkboardSE-Bold", size: 18))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.bordered)

                    if hasNext {
                        Button(action: onYes) {
                            Text("Yes")
                                .font(.custom("ChalkboardSE-Bold", size: 18))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                .padding(.horizontal)
            }
            .padding(30)
            .background(Color(.systemBackground))
            .cornerRadius(20)
            .shadow(radius: 20)
            .frame(maxWidth: 420)
            .padding(40)
        }
    }
}
