import SwiftUI

struct UserSelectionScreen: View {
    @ObservedObject var userManager: UserManager
    @State private var showingAddUser = false
    @State private var selectedUser: User? = nil
    let onUserSelected: (User) -> Void

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()

            VStack(spacing: 32) {
                VStack(spacing: 8) {
                    Text("Select Player")
                        .font(.custom("ChalkboardSE-Bold", size: 32))
                    Text("Choose a player to continue")
                        .font(.custom("ChalkboardSE-Regular", size: 18))
                        .foregroundColor(.secondary)
                }
                .padding(.top, 40)

                if userManager.users.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "person.3")
                            .font(.system(size: 60))
                            .foregroundColor(.gray.opacity(0.5))
                        Text("No players yet")
                            .font(.custom("ChalkboardSE-Bold", size: 20))
                            .foregroundColor(.secondary)
                    }
                } else {
                    ScrollView {
                        LazyVGrid(
                            columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 2),
                            spacing: 24
                        ) {
                            ForEach(userManager.users) { user in
                                UserCard(user: user, isSelected: selectedUser?.id == user.id) {
                                    selectedUser = user
                                    userManager.setCurrentUser(user)
                                    onUserSelected(user)
                                }
                            }
                        }
                        .padding(.horizontal, 24)
                    }
                }

                Spacer()

                Button {
                    showingAddUser = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "plus.circle.fill").font(.system(size: 24))
                        Text("Add Player").font(.custom("ChalkboardSE-Bold", size: 20))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(userManager.canAddUser ? Color.accentColor : Color.gray)
                    .foregroundColor(.white)
                    .cornerRadius(12)
                }
                .disabled(!userManager.canAddUser)
                .padding(.horizontal, 32)
                .padding(.bottom, 40)
            }

            if showingAddUser {
                AddUserDialog(isShowing: $showingAddUser, userManager: userManager) { newUser in
                    selectedUser = newUser
                    userManager.setCurrentUser(newUser)
                    onUserSelected(newUser)
                }
            }
        }
        .onAppear {
            if userManager.users.isEmpty { userManager.migrateExistingProgress() }
        }
    }
}
