import Foundation
import SwiftUI
import Combine

// MARK: - User Models
struct User: Identifiable, Codable {
    let id: UUID
    var name: String
    var avatarColor: String
    var createdAt: Date
    var isGuest: Bool = false

    init(name: String, avatarColor: String, isGuest: Bool = false) {
        self.id = UUID()
        self.name = name
        self.avatarColor = avatarColor
        self.createdAt = Date()
        self.isGuest = isGuest
    }
}

struct UserProgress: Codable {
    let userId: UUID
    var completions: [Int: Int]
    var currentTable: Int
    var nextNumber: Int
    var windowedMode: Bool
}

struct PerformanceMetrics: Codable {
    let userId: UUID
    let table: Int
    let timeTaken: TimeInterval
    let accuracy: Double
    let attempts: Int
    let timestamp: Date
}

// MARK: - User Manager
@MainActor
final class UserManager: ObservableObject {
    @Published var users: [User] = []
    @Published var currentUser: User?
    @Published var sessionProgress: [Int: Int] = [:]

    private let maxUsers = 5
    private let usersKey = "NewSnake.users"
    let currentUserKey = "NewSnake.currentUser"

    var canAddUser: Bool { users.count < maxUsers }
    var isGuestSession: Bool { currentUser?.isGuest ?? false }

    let avatarColors: [String] = [
        "#FF6B6B",
        "#4ECDC4",
        "#45B7D1",
        "#96CEB4",
        "#FFEAA7",
        "#DDA0DD",
    ]

    init() {
        loadUsers()
        loadCurrentUser()
    }

    func addUser(name: String, color: String) -> Result<User, Error> {
        guard users.count < maxUsers else { return .failure(UserError.maxUsersReached) }
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return .failure(UserError.emptyName) }
        let newUser = User(name: name, avatarColor: color, isGuest: false)
        users.append(newUser)
        saveUsers()
        if currentUser == nil { setCurrentUser(newUser) }
        return .success(newUser)
    }
    
    func createGuestUser() -> User {
        let guestUser = User(name: "Guest", avatarColor: avatarColors.randomElement() ?? "#FF6B6B", isGuest: true)
        currentUser = guestUser
        sessionProgress = [:]
        return guestUser
    }
    
    func endGuestSession() {
        if isGuestSession {
            currentUser = nil
            sessionProgress = [:]
        }
    }

    func setCurrentUser(_ user: User) {
        currentUser = user
        UserDefaults.standard.set(user.id.uuidString, forKey: currentUserKey)
    }

    private func loadUsers() {
        if let data = UserDefaults.standard.data(forKey: usersKey),
           let decoded = try? JSONDecoder().decode([User].self, from: data) {
            users = decoded
        }
    }

    func saveUsers() {
        if let encoded = try? JSONEncoder().encode(users) {
            UserDefaults.standard.set(encoded, forKey: usersKey)
        }
    }

    private func loadCurrentUser() {
        if let userIdString = UserDefaults.standard.string(forKey: currentUserKey),
           let userId = UUID(uuidString: userIdString) {
            currentUser = users.first { $0.id == userId }
        }
    }

    func loadProgress(for userId: UUID) -> UserProgress? {
        if let user = users.first(where: { $0.id == userId }), user.isGuest {
            return UserProgress(userId: userId, completions: sessionProgress, currentTable: 1, nextNumber: 1, windowedMode: false)
        }
        
        let key = "NewSnake.progress.\(userId.uuidString)"
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode(UserProgress.self, from: data) {
            return decoded
        }
        return nil
    }

    func saveProgress(_ progress: UserProgress) {
        guard let user = users.first(where: { $0.id == progress.userId }) else { return }
        
        if user.isGuest {
            sessionProgress = progress.completions
            return
        }
        
        let key = "NewSnake.progress.\(progress.userId.uuidString)"
        if let encoded = try? JSONEncoder().encode(progress) {
            UserDefaults.standard.set(encoded, forKey: key)
        }
    }

    func addMetric(_ metric: PerformanceMetrics) {
        guard !(users.first(where: { $0.id == metric.userId })?.isGuest ?? false) else { return }
        
        let key = "NewSnake.metrics.\(metric.userId.uuidString)"
        var metrics: [PerformanceMetrics] = []
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode([PerformanceMetrics].self, from: data) {
            metrics = decoded
        }
        metrics.append(metric)
        if let encoded = try? JSONEncoder().encode(metrics) {
            UserDefaults.standard.set(encoded, forKey: key)
        }
    }

    func migrateExistingProgress() {
        guard users.isEmpty else { return }
        let defaultUser = User(name: "Player 1", avatarColor: avatarColors[0], isGuest: false)
        users.append(defaultUser)
        saveUsers()
        setCurrentUser(defaultUser)
    }
    
    func incrementSessionCompletion(for table: Int) {
        guard isGuestSession else { return }
        sessionProgress[table, default: 0] += 1
    }
}

// MARK: - Color extension
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 200, 200, 200)
        }
        self.init(.sRGB,
                  red: Double(r) / 255,
                  green: Double(g) / 255,
                  blue: Double(b) / 255,
                  opacity: Double(a) / 255)
    }
}

// MARK: - Errors
enum UserError: LocalizedError {
    case maxUsersReached
    case emptyName

    var errorDescription: String? {
        switch self {
        case .maxUsersReached: return "Maximum of 5 players allowed"
        case .emptyName: return "Name cannot be empty"
        }
    }
}
