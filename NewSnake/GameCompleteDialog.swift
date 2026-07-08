import SwiftUI

struct GameCompleteDialog: View {
    let feedback: SessionFeedback
    let game: GameModel
    let userManager: UserManager
    let onAgain: () -> Void
    let onSelectTable: (Int) -> Void
    
    var body: some View {
        ZStack {
            Color.black.opacity(0.4).ignoresSafeArea()
            
            VStack(spacing: 20) {
                // Feedback Section
                VStack(spacing: 12) {
                    Text(feedback.title)
                        .font(.custom("ChalkboardSE-Bold", size: 28))
                        .foregroundColor(feedbackTitleColor)
                    
                    Text(feedback.message)
                        .font(.custom("ChalkboardSE-Regular", size: 16))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                    
                    // Stats
                    HStack(spacing: 20) {
                        VStack(spacing: 4) {
                            Text("\(Int(feedback.accuracy * 100))%")
                                .font(.custom("ChalkboardSE-Bold", size: 18))
                            Text("Accuracy")
                                .font(.custom("ChalkboardSE-Regular", size: 12))
                                .foregroundColor(.secondary)
                        }
                        
                        VStack(spacing: 4) {
                            Text("\(Int(feedback.timeTaken))s")
                                .font(.custom("ChalkboardSE-Bold", size: 18))
                            Text("Time")
                                .font(.custom("ChalkboardSE-Regular", size: 12))
                                .foregroundColor(.secondary)
                        }
                        
                        if feedback.errors > 0 {
                            VStack(spacing: 4) {
                                Text("\(feedback.errors)")
                                    .font(.custom("ChalkboardSE-Bold", size: 18))
                                    .foregroundColor(.red)
                                Text("Errors")
                                    .font(.custom("ChalkboardSE-Regular", size: 12))
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
                
                // Recommended Tables
                if !feedback.recommendedTables.isEmpty {
                    VStack(spacing: 8) {
                        Text("Recommended for practice:")
                            .font(.custom("ChalkboardSE-Bold", size: 14))
                            .foregroundColor(.secondary)
                        
                        HStack(spacing: 12) {
                            ForEach(feedback.recommendedTables, id: \.self) { table in
                                Button {
                                    onSelectTable(table)
                                } label: {
                                    Text("\(table)×")
                                        .font(.custom("ChalkboardSE-Bold", size: 16))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(GameModel.colorForTable(table).opacity(0.2))
                                        .foregroundColor(.primary)
                                        .cornerRadius(8)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                
                // Action Buttons
                VStack(spacing: 12) {
                    HStack(spacing: 16) {
                        Button("Again?") {
                            onAgain()
                        }
                        .font(.custom("ChalkboardSE-Bold", size: 18))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .buttonStyle(.borderedProminent)
                        
                        Button("Choose Table") {
                            // Show table selection (handled by parent)
                        }
                        .font(.custom("ChalkboardSE-Bold", size: 18))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .buttonStyle(.bordered)
                    }
                    
                    if !userManager.isGuestSession {
                        Button("Main Menu") {
                            // Navigate back to main menu (handled by parent)
                        }
                        .font(.custom("ChalkboardSE-Regular", size: 16))
                        .foregroundColor(.secondary)
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(24)
            .background(Color(.systemBackground))
            .cornerRadius(20)
            .shadow(radius: 20)
            .frame(maxWidth: 480)
            .padding(40)
        }
    }
    
    private var feedbackTitleColor: Color {
        switch feedback.title {
        case "Excellent!": return .green
        case "Good job!": return .blue
        default: return .orange
        }
    }
}
