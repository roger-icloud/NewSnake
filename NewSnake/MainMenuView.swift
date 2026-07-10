import SwiftUI

struct MainMenuView: View {
    @StateObject private var userManager = UserManager()
    @State private var showingGame = false
    @State private var showingUserSelection = false
    @State private var showingPuzzle = false
    @State private var showingTest = false

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()

            if showingGame, let user = userManager.currentUser {
                GameView(userId: user.id, userManager: userManager) {
                    showingGame = false
                }
                .transition(.move(edge: .trailing))
            } else if showingPuzzle, let user = userManager.currentUser {
                SnakePuzzleView(userId: user.id, userManager: userManager, initialTable: nil) {
                    showingPuzzle = false
                }
                .transition(.move(edge: .trailing))
            } else if showingTest {
                PuzzleSnakeAnimationTestView(onBack: { showingTest = false }, table: 2)
                    .transition(.move(edge: .trailing))
            } else {
                menuContent
                    .transition(.move(edge: .leading))
            }

            if showingUserSelection {
                UserSelectionScreen(userManager: userManager) { _ in
                    showingUserSelection = false
                }
            }
        }
        .animation(.easeInOut(duration: 0.3), value: showingGame)
        .onAppear {
            if userManager.users.isEmpty && userManager.currentUser == nil { 
                showingUserSelection = true 
            }
        }
    }

    private var menuContent: some View {
        ScrollView {
            VStack(spacing: 0) {
                // Header
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Number Snake")
                            .font(.custom("ChalkboardSE-Bold", size: 28))
                        Text("Times Tables")
                            .font(.custom("ChalkboardSE-Regular", size: 16))
                            .foregroundColor(.secondary)
                    }
                    Spacer()

                    if let user = userManager.currentUser {
                        Button { showingUserSelection = true } label: {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(Color(hex: user.avatarColor))
                                    .frame(width: 36, height: 36)
                                    .overlay(
                                        Text(String(user.name.prefix(1)))
                                            .font(.system(size: 16, weight: .bold))
                                            .foregroundColor(.white)
                                    )
                                Text(user.name)
                                    .font(.custom("ChalkboardSE-Regular", size: 16))
                                    .foregroundColor(.primary)
                            }
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 32)
                .padding(.bottom, 24)

                // Guest player option
                Button {
                    _ = userManager.createGuestUser()
                    showingGame = true
                } label: {
                    VStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(Color.blue.opacity(0.15))
                                .frame(width: 80, height: 80)
                            Text("👤")
                                .font(.system(size: 40))
                        }

                        Text("Play as Guest")
                            .font(.custom("ChalkboardSE-Bold", size: 20))
                            .foregroundColor(.primary)

                        Text("Quick practice session")
                            .font(.custom("ChalkboardSE-Regular", size: 14))
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: 280)
                    .padding(.vertical, 20)
                    .padding(.horizontal, 24)
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(20)
                    .overlay(
                        RoundedRectangle(cornerRadius: 20)
                            .stroke(Color.blue.opacity(0.4), lineWidth: 2)
                    )
                    .shadow(color: Color.black.opacity(0.06), radius: 12, y: 4)
                }
                .buttonStyle(.plain)

                // Puzzle option
                if userManager.currentUser != nil || !userManager.users.isEmpty {
                    Button {
                        if userManager.currentUser != nil {
                            showingPuzzle = true
                        } else {
                            showingUserSelection = true
                        }
                    } label: {
                        VStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(Color.purple.opacity(0.15))
                                    .frame(width: 80, height: 80)
                                Text("🧩")
                                    .font(.system(size: 40))
                            }

                            Text(userManager.currentUser != nil ? "Snake Puzzle" : "Select Player for Puzzle")
                                .font(.custom("ChalkboardSE-Bold", size: 20))
                                .foregroundColor(.primary)

                            Text(userManager.currentUser != nil ? "Practice with drag & drop" : "Choose your profile")
                                .font(.custom("ChalkboardSE-Regular", size: 14))
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: 280)
                        .padding(.vertical, 20)
                        .padding(.horizontal, 24)
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(20)
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .stroke(Color.purple.opacity(0.4), lineWidth: 2)
                        )
                        .shadow(color: Color.black.opacity(0.06), radius: 12, y: 4)
                    }
                    .buttonStyle(.plain)
                }

                // Registered player option
                if userManager.currentUser != nil || !userManager.users.isEmpty {
                    Button {
                        if userManager.currentUser != nil {
                            showingGame = true
                        } else {
                            showingUserSelection = true
                        }
                    } label: {
                        VStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(Color.green.opacity(0.15))
                                    .frame(width: 80, height: 80)
                                Text("🐍")
                                    .font(.system(size: 40))
                            }

                            Text(userManager.currentUser != nil ? "Continue as \(userManager.currentUser!.name)" : "Select Player")
                                .font(.custom("ChalkboardSE-Bold", size: 20))
                                .foregroundColor(.primary)

                            Text(userManager.currentUser != nil ? "Track your long-term progress" : "Choose your profile")
                                .font(.custom("ChalkboardSE-Regular", size: 14))
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: 280)
                        .padding(.vertical, 20)
                        .padding(.horizontal, 24)
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(20)
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .stroke(Color.green.opacity(0.4), lineWidth: 2)
                        )
                        .shadow(color: Color.black.opacity(0.06), radius: 12, y: 4)
                    }
                    .buttonStyle(.plain)
                }

                // Test: record-and-replay snake animation
                if userManager.currentUser != nil {
                    Button {
                        showingTest = true
                    } label: {
                        Text("Test Snake Animation")
                            .font(.custom("ChalkboardSE-Regular", size: 14))
                            .foregroundColor(.primary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(Color.gray.opacity(0.15))
                            .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
