import SwiftUI

struct AddUserDialog: View {
    @Binding var isShowing: Bool
    @ObservedObject var userManager: UserManager
    let onUserAdded: (User) -> Void

    @State private var userName: String = ""
    @State private var selectedColor: String = ""
    @State private var errorMessage: String? = nil

    var body: some View {
        ZStack {
            Color.black.opacity(0.4).ignoresSafeArea()

            VStack(spacing: 24) {
                Text("Add New Player")
                    .font(.custom("ChalkboardSE-Bold", size: 28))

                VStack(alignment: .leading, spacing: 8) {
                    Text("Name")
                        .font(.custom("ChalkboardSE-Bold", size: 16))
                        .foregroundColor(.secondary)
                    TextField("Enter name", text: $userName)
                        .textFieldStyle(.roundedBorder)
                        .font(.custom("ChalkboardSE-Regular", size: 18))
                    if let error = errorMessage {
                        Text(error).font(.caption).foregroundColor(.red)
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Choose Color")
                        .font(.custom("ChalkboardSE-Bold", size: 16))
                        .foregroundColor(.secondary)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 16) {
                        ForEach(userManager.avatarColors, id: \.self) { color in
                            ZStack {
                                Circle()
                                    .fill(Color(hex: color))
                                    .frame(width: 50, height: 50)
                                    .overlay(Circle().stroke(
                                        selectedColor == color ? Color.accentColor : Color.gray.opacity(0.3),
                                        lineWidth: selectedColor == color ? 3 : 1
                                    ))
                                if selectedColor == color {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 20, weight: .bold))
                                        .foregroundColor(.white)
                                }
                            }
                            .onTapGesture { selectedColor = color }
                        }
                    }
                }

                HStack(spacing: 16) {
                    Button("Cancel") { isShowing = false; resetForm() }
                        .font(.custom("ChalkboardSE-Bold", size: 18))
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .buttonStyle(.bordered)

                    Button("Add Player") { addUser() }
                        .font(.custom("ChalkboardSE-Bold", size: 18))
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .buttonStyle(.borderedProminent)
                        .disabled(userName.isEmpty || selectedColor.isEmpty)
                }
            }
            .padding(32)
            .background(Color(.systemBackground))
            .cornerRadius(20)
            .shadow(radius: 20)
            .frame(maxWidth: 400)
            .padding(40)
        }
        .onAppear {
            if selectedColor.isEmpty { selectedColor = userManager.avatarColors.first ?? "" }
        }
    }

    private func addUser() {
        switch userManager.addUser(name: userName, color: selectedColor) {
        case .success(let user): onUserAdded(user); isShowing = false; resetForm()
        case .failure(let error): errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    private func resetForm() {
        userName = ""
        selectedColor = userManager.avatarColors.first ?? ""
        errorMessage = nil
    }
}
