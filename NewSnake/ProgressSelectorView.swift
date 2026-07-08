import SwiftUI

struct ProgressSelectorView: View {
    @ObservedObject var game: GameModel
    @ObservedObject var userManager: UserManager
    let onTableSelect: (Int) -> Void
    
    // Get mastered tables for golden row
    private var masteredTables: [Int] {
        if userManager.isGuestSession { return [] }
        return (1...12).filter { game.isMastered($0) }
    }
    
    // Get practice tables (non-mastered)
    private var practiceTables: [Int] {
        game.visibleGroups.flatMap { $0 }.filter { !masteredTables.contains($0) }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Tables I know - 12 boxes in numerical order
            VStack(spacing: 4) {
                Text("Tables I know")
                    .font(.custom("ChalkboardSE-Bold", size: 12))
                    .foregroundColor(.secondary)
                
                HStack(spacing: 2) {
                    ForEach(1...12, id: \.self) { table in
                        if masteredTables.contains(table) {
                            compactGoldenButton(table)
                                .transition(.asymmetric(
                                    insertion: .opacity.combined(with: .scale(scale: 0.8)),
                                    removal: .opacity.combined(with: .scale(scale: 1.2))
                                ))
                        } else {
                            // Pale grey placeholder box
                            VStack(spacing: 1) {
                                Text("\(table)")
                                    .font(.custom("ChalkboardSE-Bold", size: 10))
                                    .foregroundColor(.gray.opacity(0.4))
                                
                                HStack(spacing: 1) {
                                    ForEach(0..<3, id: \.self) { star in
                                        Image(systemName: "star")
                                            .font(.system(size: 5))
                                            .foregroundColor(.gray.opacity(0.2))
                                    }
                                }
                            }
                            .frame(width: 24, height: 24)
                            .background(Color.gray.opacity(0.1))
                            .cornerRadius(3)
                            .overlay(
                                RoundedRectangle(cornerRadius: 3)
                                    .stroke(Color.gray.opacity(0.2), lineWidth: 1)
                            )
                        }
                    }
                }
                .frame(height: 32) // Fixed height for the row
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .background(Color(.systemBackground).opacity(0.9))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.gray.opacity(0.3), lineWidth: 1)
            )
            
            // I'm working on it! - single row of 4 sliding buttons
            VStack(spacing: 8) {
                Text("I'm working on it!")
                    .font(.custom("ChalkboardSE-Bold", size: 14))
                    .foregroundColor(.secondary)
                
                HStack(spacing: 8) {
                    ForEach(getCurrentPracticeTables(), id: \.self) { table in
                        practiceButton(table)
                            .transition(.asymmetric(
                                insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal: .opacity
                            ))
                    }
                }
                .frame(height: 60) // Fixed height for button row
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color(.secondarySystemBackground).opacity(0.8))
            .cornerRadius(12)
            .frame(height: 100) // Total fixed height
        }
    }
    
    // Get current 4 practice tables (non-mastered, in sequence)
    private func getCurrentPracticeTables() -> [Int] {
        let availableTables = (1...12).filter { !masteredTables.contains($0) }
        return Array(availableTables.prefix(4))
    }
    
    private func compactGoldenButton(_ table: Int) -> some View {
        let isSelected = game.currentTable == table
        let completions = game.completionCount(for: table)
        
        return Button {
            // TODO: Launch advanced game mode with obstacles
            onTableSelect(table) // For now, just select the table
        } label: {
            VStack(spacing: 1) {
                Text("\(table)")
                    .font(.custom("ChalkboardSE-Bold", size: 10))
                    .foregroundColor(.white)
                
                // Show completion stars
                HStack(spacing: 1) {
                    ForEach(0..<3, id: \.self) { star in
                        Image(systemName: star < completions ? "star.fill" : "star")
                            .font(.system(size: 5))
                            .foregroundColor(.yellow)
                    }
                }
            }
            .frame(width: 24, height: 24) // Compact square button
            .background(
                LinearGradient(
                    colors: [Color.yellow.opacity(0.8), Color.orange.opacity(0.6)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .foregroundColor(.white)
            .cornerRadius(3)
            .overlay(
                RoundedRectangle(cornerRadius: 3)
                    .stroke(isSelected ? Color.white : Color.yellow.opacity(0.8), lineWidth: 1)
            )
            .shadow(color: .yellow.opacity(0.4), radius: 2)
        }
        .buttonStyle(.plain)
    }
    
    private func practiceButton(_ table: Int) -> some View {
        let isSelected = game.currentTable == table
        let isRecentlyCompleted = game.recentlyCompletedTable == table
        let completions = userManager.isGuestSession 
            ? userManager.sessionProgress[table] ?? 0
            : game.completionCount(for: table)
        let mastered = !userManager.isGuestSession && game.isMastered(table)
        
        // Determine halo effect
        let hasGoldHalo = isRecentlyCompleted
        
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
                    }
                }
            )
        }
        .buttonStyle(.plain)
        .animation(.easeInOut(duration: 0.7), value: masteredTables)
    }
    
    private func goldenButton(_ table: Int) -> some View {
        let isSelected = game.currentTable == table
        let completions = game.completionCount(for: table)
        
        return Button {
            onTableSelect(table)
        } label: {
            VStack(spacing: 2) {
                Text("\(table)")
                    .font(.custom("ChalkboardSE-Bold", size: 12))
                    .foregroundColor(.white)
                
                // Show completion stars
                HStack(spacing: 1) {
                    ForEach(0..<3, id: \.self) { star in
                        Image(systemName: star < completions ? "star.fill" : "star")
                            .font(.system(size: 6))
                            .foregroundColor(.yellow)
                    }
                }
            }
            .frame(width: 28, height: 28) // Square button
            .background(
                LinearGradient(
                    colors: [Color.yellow.opacity(0.8), Color.orange.opacity(0.6)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .foregroundColor(.white)
            .cornerRadius(4)
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .stroke(isSelected ? Color.white : Color.yellow.opacity(0.8), lineWidth: 1)
            )
            .shadow(color: .yellow.opacity(0.4), radius: 2)
        }
        .buttonStyle(.plain)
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
