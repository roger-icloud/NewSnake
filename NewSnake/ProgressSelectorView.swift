import SwiftUI

struct ProgressSelectorView: View {
    @ObservedObject var game: GameModel
    @ObservedObject var userManager: UserManager
    let onTableSelect: (Int) -> Void
    
    var body: some View {
        VStack(spacing: 0) {
            // Progress selector (fixed height)
            VStack(spacing: 8) {
                Text("Practice Tables")
                    .font(.custom("ChalkboardSE-Bold", size: 14))
                    .foregroundColor(.secondary)
                
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 8) {
                    ForEach(Array(game.visibleGroups.enumerated()), id: \.offset) { _, group in
                        ForEach(group, id: \.self) { table in
                            tableButton(table)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color(.secondarySystemBackground).opacity(0.8))
            .cornerRadius(12)
        }
    }
    
    private func tableButton(_ table: Int) -> some View {
        let isSelected = game.currentTable == table
        let isRecentlyCompleted = game.recentlyCompletedTable == table
        let completions = userManager.isGuestSession 
            ? userManager.sessionProgress[table] ?? 0
            : game.completionCount(for: table)
        let mastered = !userManager.isGuestSession && game.isMastered(table)
        
        // Determine halo effect
        let hasGoldHalo = isRecentlyCompleted
        let hasSilverHalo = !isRecentlyCompleted && game.visibleGroups.contains { $0.contains(table) }
        
        return Button {
            onTableSelect(table)
        } label: {
            VStack(spacing: 4) {
                Text("\(table)×")
                    .font(.custom("ChalkboardSE-Bold", size: 16))
                
                HStack(spacing: 2) {
                    ForEach(0..<3, id: \.self) { pip in
                        Circle()
                            .fill(pip < completions
                                  ? (mastered ? Color.green : Color.orange)
                                  : Color.gray.opacity(0.3))
                            .frame(width: 5, height: 5)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .padding(.horizontal, 4)
            .background(isSelected ? GameModel.colorForTable(table).opacity(0.3) : Color.clear)
            .foregroundColor(.primary)
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isSelected ? GameModel.colorForTable(table) : Color.gray.opacity(0.2), lineWidth: 1)
            )
            .overlay(
                // Halo effects
                Group {
                    if hasGoldHalo {
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.yellow, lineWidth: 3)
                            .shadow(color: .yellow, radius: 4)
                    } else if hasSilverHalo {
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.gray.opacity(0.6), lineWidth: 2)
                            .shadow(color: .gray.opacity(0.3), radius: 2)
                    }
                }
            )
        }
        .buttonStyle(.plain)
    }
}
