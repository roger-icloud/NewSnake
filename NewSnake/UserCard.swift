import SwiftUI

struct UserCard: View {
    let user: User
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 12) {
                Circle()
                    .fill(Color(hex: user.avatarColor))
                    .frame(width: 60, height: 60)
                    .overlay(Circle().stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 3))
                    .shadow(radius: isSelected ? 8 : 2)

                Text(user.name)
                    .font(.custom("ChalkboardSE-Bold", size: 16))
                    .foregroundColor(.primary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .background(isSelected ? Color.accentColor.opacity(0.1) : Color(.secondarySystemBackground))
            .cornerRadius(16)
            .overlay(RoundedRectangle(cornerRadius: 16)
                .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
    }
}
