import SwiftUI

struct AdminOverlay: View {
    @Binding var isShowing: Bool
    @Binding var controlMode: GameView.ControlMode
    @ObservedObject var game: GameModel
    @ObservedObject var userManager: UserManager
    @State private var showingAddUser = false
    let onSwitchUser: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.4).ignoresSafeArea()

            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    HStack {
                        Button { isShowing = false } label: {
                            Image(systemName: "xmark")
                                .font(.title2)
                                .foregroundColor(.primary)
                        }
                        Text("Settings")
                            .font(.custom("ChalkboardSE-Bold", size: 24))
                        Spacer()
                    }

                    // Current player
                    if let currentUser = userManager.currentUser {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Current Player")
                                .font(.custom("ChalkboardSE-Bold", size: 18))
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(Color(hex: currentUser.avatarColor))
                                    .frame(width: 40, height: 40)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(currentUser.name)
                                        .font(.custom("ChalkboardSE-Bold", size: 16))
                                    Text("Switch player to change progress")
                                        .font(.custom("ChalkboardSE-Regular", size: 13))
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                Button("Switch") { onSwitchUser() }
                                    .buttonStyle(.bordered)
                            }
                            .padding(12)
                            .background(Color(.secondarySystemBackground))
                            .cornerRadius(12)
                        }
                    }

                    // Controls
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Controls")
                            .font(.custom("ChalkboardSE-Bold", size: 18))
                        HStack(spacing: 16) {
                            modeButton(.tilt,     icon: "gyroscope",      label: "Tilt")
                            modeButton(.joystick, icon: "gamecontroller",  label: "Joystick")
                            modeButton(.keyboard, icon: "keyboard",        label: "Keys")
                            modeButton(.touch,    icon: "hand.tap",        label: "Touch")
                        }
                    }

                    // Board mode (iPad only)
                    if UIDevice.current.userInterfaceIdiom == .pad {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Board")
                                .font(.custom("ChalkboardSE-Bold", size: 18))
                            Toggle(isOn: Binding(
                                get: { game.windowedMode },
                                set: { game.setWindowedMode($0) }
                            )) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Simplified board")
                                        .font(.custom("ChalkboardSE-Regular", size: 16))
                                    Text("Show 6 balls at a time")
                                        .font(.custom("ChalkboardSE-Regular", size: 13))
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                    }

                    // Tables
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Tables")
                            .font(.custom("ChalkboardSE-Bold", size: 18))
                        ForEach(Array(game.visibleGroups.enumerated()), id: \.offset) { _, group in
                            HStack(spacing: 12) {
                                ForEach(group, id: \.self) { table in tableButton(table) }
                            }
                        }
                    }

                    // Add player
                    if userManager.canAddUser {
                        Button { showingAddUser = true } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "plus.circle.fill")
                                Text("Add New Player")
                            }
                            .font(.custom("ChalkboardSE-Bold", size: 16))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.accentColor.opacity(0.1))
                            .foregroundColor(.accentColor)
                            .cornerRadius(12)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(24)
            }
            .background(Color(.systemBackground))
            .cornerRadius(16)
            .shadow(radius: 20)
            .frame(maxWidth: 520)
            .padding(40)

            if showingAddUser {
                AddUserDialog(isShowing: $showingAddUser, userManager: userManager) { _ in }
            }
        }
    }

    private func modeButton(_ mode: GameView.ControlMode, icon: String, label: String) -> some View {
        let isSelected = controlMode == mode
        return Button { controlMode = mode } label: {
            VStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 28))
                Text(label).font(.custom("ChalkboardSE-Regular", size: 15))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(isSelected ? Color.accentColor : Color(.secondarySystemBackground))
            .foregroundColor(isSelected ? .white : .primary)
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12)
                .stroke(isSelected ? Color.accentColor : Color.gray.opacity(0.3), lineWidth: 2))
        }
        .buttonStyle(.plain)
    }

    private func tableButton(_ table: Int) -> some View {
        let isSelected = game.currentTable == table
        let mastered = game.isMastered(table)
        let completions = game.completionCount(for: table)
        return Button {
            game.selectTable(table)
            isShowing = false
        } label: {
            VStack(spacing: 6) {
                Text("\(table)×")
                    .font(.custom("ChalkboardSE-Bold", size: 20))
                HStack(spacing: 4) {
                    ForEach(0..<game.completionsToMaster, id: \.self) { pip in
                        Circle()
                            .fill(pip < completions
                                  ? (mastered ? Color.green : Color.orange)
                                  : Color.gray.opacity(0.3))
                            .frame(width: 7, height: 7)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(isSelected ? Color.accentColor.opacity(0.15) : Color(.secondarySystemBackground))
            .foregroundColor(.primary)
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12)
                .stroke(isSelected ? Color.accentColor : (mastered ? Color.green : Color.gray.opacity(0.3)), lineWidth: 2))
        }
        .buttonStyle(.plain)
    }
}
