import CoreGraphics
import Combine
import Foundation
import SwiftUI

struct SessionFeedback {
    let title: String
    let message: String
    let accuracy: Double
    let timeTaken: TimeInterval
    let errors: Int
    let recommendedTables: [Int]
}

struct NumberBall: Identifiable, Equatable {
    let id = UUID()
    let number: Int
    var position: CGPoint
    var isCollected: Bool = false
    var opacity: Double = 1.0
}

struct SnakeSegment: Identifiable, Equatable {
    let id = UUID()
    let number: Int
    let table: Int
    var position: CGPoint
    var opacity: Double = 1.0
    
    // Migration initializer for legacy segments without table
    init(number: Int, position: CGPoint, opacity: Double = 1.0, table: Int = 1) {
        self.number = number
        self.position = position
        self.opacity = opacity
        self.table = table
    }
}

@MainActor
final class GameModel: ObservableObject {
    @Published var snakePosition = CGPoint(x: 150, y: 150)
    @Published var balls: [NumberBall] = []
    @Published var tailSegments: [SnakeSegment] = []
    @Published var nextNumber = 1
    @Published var isComplete = false
    @Published var currentTable = 1
    @Published var completions: [Int: Int] = [:]
    @Published var showWellDone = false
    @Published var showGameComplete = false
    @Published var sessionFeedback: SessionFeedback?
    @Published var recentlyCompletedTable: Int? = nil
    @Published var completionMessage: String = ""

    let snakeRadius: CGFloat = 20.5
    let ballRadius: CGFloat = 24
    let movementSpeed: CGFloat = 600
    let collisionPadding: CGFloat = 6
    let targetBallCount = 12
    let windowSize = 6

    @Published var windowedMode = false
    private var nextSpawnMultiplier = 1

    let groups: [[Int]] = [[1, 2, 5, 10], [4, 3, 6, 8], [7, 9, 11, 12]]
    var tableOrder: [Int] { groups.flatMap { $0 } }
    let completionsToMaster = 3

    static func colorForTable(_ table: Int) -> Color {
        switch table {
        case 1:  return Color(red: 0.85, green: 0.85, blue: 0.85)
        case 2:  return Color(red: 1.0,  green: 0.95, blue: 0.0)
        case 3:  return Color(red: 1.0,  green: 0.75, blue: 0.8)
        case 4:  return Color(red: 0.3,  green: 0.5,  blue: 0.8)
        case 5:  return Color(red: 1.0,  green: 0.9,  blue: 0.2)
        case 6:  return Color(red: 0.3,  green: 0.7,  blue: 0.3)
        case 7:  return Color(red: 0.7,  green: 0.4,  blue: 0.3)
        case 8:  return Color(red: 0.4,  green: 0.5,  blue: 0.6)
        case 9:  return Color(red: 0.6,  green: 0.4,  blue: 0.2)
        case 10: return Color(red: 0.6,  green: 0.2,  blue: 0.3)
        case 11: return Color(red: 0.8,  green: 0.6,  blue: 0.4)
        case 12: return Color(red: 0.1,  green: 0.1,  blue: 0.3)
        default: return Color.green
        }
    }

    private let userId: UUID
    private let userManager: UserManager

    private var tableStartTime: Date?
    private var tableAttempts: Int = 0
    private var tableErrors: Int = 0

    private var boardSize: CGSize = .zero
    private var headHistory: [CGPoint] = []
    private let segmentSpacing: CGFloat = 50
    private let minimumHistoryDistance: CGFloat = 2
    private var fadeInTasks: [UUID: Task<Void, Never>] = [:]

    init(userId: UUID, userManager: UserManager) {
        self.userId = userId
        self.userManager = userManager
        loadProgress()
    }

    // MARK: - Mastery helpers
    func completionCount(for table: Int) -> Int {
        if userManager.isGuestSession {
            return userManager.sessionProgress[table] ?? 0
        } else {
            return completions[table] ?? 0
        }
    }
    
    func isMastered(_ table: Int) -> Bool { completionCount(for: table) >= completionsToMaster }
    func isGroupMastered(_ group: [Int]) -> Bool { group.allSatisfy { isMastered($0) } }

    var visibleGroups: [[Int]] {
        var result: [[Int]] = []
        for (index, group) in groups.enumerated() {
            if index == 0 || isGroupMastered(groups[index - 1]) {
                result.append(group)
            } else { break }
        }
        return result
    }

    var currentPass: Int { min(completionCount(for: currentTable) + 1, completionsToMaster) }

    var hintDelay: TimeInterval? {
        switch currentPass {
        case 1: return 0.5
        case 2: return 4.0
        default: return nil
        }
    }

    var nextTable: Int? {
        guard let index = tableOrder.firstIndex(of: currentTable), index + 1 < tableOrder.count else { return nil }
        return tableOrder[index + 1]
    }

    var nextBall: NumberBall? {
        balls.first { $0.number == nextNumber && !$0.isCollected }
    }

    func configureBoard(size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        let oldSize = boardSize
        boardSize = size
        if oldSize == .zero || balls.isEmpty { reset() }
        else { snakePosition = clamped(position: snakePosition) }
    }

    func reset() {
        guard boardSize.width > 0, boardSize.height > 0 else { return }
        startTable()
    }

    func selectTable(_ table: Int) {
        currentTable = table
        saveProgress()
        startTable()
    }

    func loadNextTable() {
        if let next = nextTable { currentTable = next; saveProgress() }
        startTable()
    }

    private func startTable() {
        snakePosition = CGPoint(x: boardSize.width / 2, y: boardSize.height / 2)
        isComplete = false
        showWellDone = false
        nextNumber = currentTable
        tailSegments = []
        headHistory = [snakePosition]
        var generatedBalls: [NumberBall] = []
        let initialCount = windowedMode ? min(windowSize, targetBallCount) : targetBallCount
        for multiplier in 1...initialCount {
            let value = multiplier * currentTable
            let position = randomBallPosition(avoiding: generatedBalls.map(\.position))
            generatedBalls.append(NumberBall(number: value, position: position))
        }
        balls = generatedBalls
        nextSpawnMultiplier = initialCount + 1
        tableStartTime = Date()
        tableAttempts += 1
        tableErrors = 0
    }

    func update(tilt: CGVector, deltaTime: TimeInterval) {
        guard !isComplete, boardSize.width > 0, boardSize.height > 0 else { return }
        let dx = tilt.dx * movementSpeed * deltaTime
        let dy = tilt.dy * movementSpeed * deltaTime
        let proposed = CGPoint(x: snakePosition.x + dx, y: snakePosition.y + dy)
        snakePosition = clamped(position: proposed)
        recordHeadPosition()
        updateTailPositions()
        collectIfNeeded()
    }
    
    // Direct position control for touch input
    func updateDirectPosition(_ newPosition: CGPoint) {
        guard !isComplete, boardSize.width > 0, boardSize.height > 0 else { return }
        
        // Store current position before collection
        let beforeCollectionPosition = snakePosition
        
        // Update position
        snakePosition = clamped(position: newPosition)
        recordHeadPosition()
        updateTailPositions()
        
        // Handle collection without interrupting movement
        collectIfNeededWithoutStop()
        
        // Ensure movement continues smoothly
        if snakePosition == beforeCollectionPosition {
            // If collection caused position reset, restore the intended position
            snakePosition = clamped(position: newPosition)
            recordHeadPosition()
        }
    }

    private func collectIfNeeded() {
        guard let index = balls.firstIndex(where: { $0.number == nextNumber && !$0.isCollected }) else { return }
        let ball = balls[index]
        let distance = hypot(snakePosition.x - ball.position.x, snakePosition.y - ball.position.y)
        guard distance <= snakeRadius + ballRadius + collisionPadding else { return }

        balls[index].isCollected = true
        let tailPosition = calculateTailPosition(for: tailSegments.count)
        let newSegment = SnakeSegment(number: ball.number, position: tailPosition, opacity: 1.0, table: currentTable)
        tailSegments.append(newSegment)
        nextNumber += currentTable
        // No fade-in - segment appears instantly

        if windowedMode && nextSpawnMultiplier <= targetBallCount {
            let value = nextSpawnMultiplier * currentTable
            let activePositions = balls.filter { !$0.isCollected }.map(\.position)
            let position = randomBallPosition(avoiding: activePositions)
            let newBall = NumberBall(number: value, position: position, opacity: 0.0)
            balls.append(newBall)
            nextSpawnMultiplier += 1
            fadeInBall(id: newBall.id)
        }

        if tailSegments.count >= targetBallCount { completeRun() }
        else { updateTailPositions() }
    }
    
    // Collection without stopping movement for direct touch control
    private func collectIfNeededWithoutStop() {
        guard let index = balls.firstIndex(where: { $0.number == nextNumber && !$0.isCollected }) else { return }
        let ball = balls[index]
        let distance = hypot(snakePosition.x - ball.position.x, snakePosition.y - ball.position.y)
        guard distance <= snakeRadius + ballRadius + collisionPadding else { return }

        balls[index].isCollected = true
        let tailPosition = calculateTailPosition(for: tailSegments.count)
        let newSegment = SnakeSegment(number: ball.number, position: tailPosition, opacity: 1.0, table: currentTable)
        tailSegments.append(newSegment)
        nextNumber += currentTable

        if windowedMode && nextSpawnMultiplier <= targetBallCount {
            let value = nextSpawnMultiplier * currentTable
            let activePositions = balls.filter { !$0.isCollected }.map(\.position)
            let position = randomBallPosition(avoiding: activePositions)
            let newBall = NumberBall(number: value, position: position, opacity: 0.0)
            balls.append(newBall)
            nextSpawnMultiplier += 1
            fadeInBall(id: newBall.id)
        }

        // Don't call updateTailPositions() here - it's already called in updateDirectPosition
        if tailSegments.count >= targetBallCount { completeRun() }
    }
    
    // Calculate the position for a new tail segment (behind the existing tail)
    private func calculateTailPosition(for segmentCount: Int) -> CGPoint {
        guard segmentCount > 0 else {
            return snakePosition
        }
        
        // Position the new segment behind the LAST existing segment
        // If we have 3 segments, the new one should be at position 4 (behind segment 3)
        let distanceBehindHead = CGFloat(segmentCount + 1) * segmentSpacing
        return historicalPosition(distanceBehindHead: distanceBehindHead) ?? snakePosition
    }

    private func completeRun() {
        // Increment progress for current table
        if userManager.isGuestSession {
            userManager.incrementSessionCompletion(for: currentTable)
        } else {
            completions[currentTable] = completionCount(for: currentTable) + 1
            saveProgress()
        }
        
        recordPerformanceMetrics()
        generateSessionFeedback()
        
        // Show completion state instead of dialog
        isComplete = true
    }

    // MARK: - Persistence
    private func loadProgress() {
        if let progress = userManager.loadProgress(for: userId) {
            completions = progress.completions
            currentTable = tableOrder.contains(progress.currentTable) ? progress.currentTable : (tableOrder.first ?? 1)
            nextNumber = progress.nextNumber
            windowedMode = progress.windowedMode
        } else {
            currentTable = tableOrder.first ?? 1
            nextNumber = currentTable
            windowedMode = false
        }
    }

    private func saveProgress() {
        let progress = UserProgress(userId: userId, completions: completions, currentTable: currentTable, nextNumber: nextNumber, windowedMode: windowedMode)
        userManager.saveProgress(progress)
    }

    private func recordPerformanceMetrics() {
        guard let startTime = tableStartTime else { return }
        let timeTaken = Date().timeIntervalSince(startTime)
        let accuracy = Double(targetBallCount - tableErrors) / Double(targetBallCount)
        let metric = PerformanceMetrics(userId: userId, table: currentTable, timeTaken: timeTaken, accuracy: accuracy, attempts: tableAttempts, timestamp: Date())
        userManager.addMetric(metric)
    }

    func configureForScreen(isPhone: Bool) {
        let desired = isPhone ? true : windowedMode
        guard desired != windowedMode else { return }
        windowedMode = desired
        if boardSize.width > 0, boardSize.height > 0 { startTable() }
    }

    func setWindowedMode(_ enabled: Bool) {
        guard enabled != windowedMode else { return }
        windowedMode = enabled
        saveProgress()
        if boardSize.width > 0, boardSize.height > 0 { startTable() }
    }

    // MARK: - Head history / tail tracking
    private func recordHeadPosition() {
        guard let lastPosition = headHistory.last else { headHistory.append(snakePosition); return }
        guard distanceBetween(lastPosition, snakePosition) >= minimumHistoryDistance else { return }
        headHistory.append(snakePosition)
        trimHeadHistory()
    }

    private func updateTailPositions() {
        guard !headHistory.isEmpty else { return }
        for index in tailSegments.indices {
            let distanceBehindHead = CGFloat(index + 1) * segmentSpacing
            if let position = historicalPosition(distanceBehindHead: distanceBehindHead) {
                tailSegments[index].position = position
            }
        }
    }

    private func historicalPosition(distanceBehindHead targetDistance: CGFloat) -> CGPoint? {
        guard headHistory.count > 1 else { return headHistory.first }
        var travelledDistance: CGFloat = 0
        for index in stride(from: headHistory.count - 1, through: 1, by: -1) {
            let current = headHistory[index]
            let previous = headHistory[index - 1]
            let segmentDistance = distanceBetween(current, previous)
            if travelledDistance + segmentDistance >= targetDistance {
                let remainingDistance = targetDistance - travelledDistance
                let ratio = segmentDistance == 0 ? 0 : remainingDistance / segmentDistance
                return CGPoint(x: current.x + (previous.x - current.x) * ratio,
                               y: current.y + (previous.y - current.y) * ratio)
            }
            travelledDistance += segmentDistance
        }
        return headHistory.first
    }

    private func trimHeadHistory() {
        let requiredDistance = CGFloat(max(tailSegments.count + 2, targetBallCount + 2)) * segmentSpacing
        var travelledDistance: CGFloat = 0
        guard headHistory.count > 2 else { return }
        for index in stride(from: headHistory.count - 1, through: 1, by: -1) {
            travelledDistance += distanceBetween(headHistory[index], headHistory[index - 1])
            if travelledDistance > requiredDistance {
                headHistory.removeFirst(index - 1)
                return
            }
        }
    }

    private func clamped(position: CGPoint) -> CGPoint {
        CGPoint(
            x: min(max(position.x, snakeRadius), max(snakeRadius, boardSize.width - snakeRadius)),
            y: min(max(position.y, snakeRadius), max(snakeRadius, boardSize.height - snakeRadius))
        )
    }

    private func randomBallPosition(avoiding existingPositions: [CGPoint]) -> CGPoint {
        let margin = ballRadius + 16
        let minX = margin, maxX = max(margin, boardSize.width - margin)
        let minY = margin, maxY = max(margin, boardSize.height - margin)
        for _ in 0..<100 {
            let candidate = CGPoint(x: CGFloat.random(in: minX...maxX), y: CGFloat.random(in: minY...maxY))
            if distanceBetween(candidate, snakePosition) > ballRadius * 3 &&
               existingPositions.allSatisfy({ distanceBetween(candidate, $0) > ballRadius * 2.4 }) {
                return candidate
            }
        }
        return CGPoint(x: CGFloat.random(in: minX...maxX), y: CGFloat.random(in: minY...maxY))
    }

    private func distanceBetween(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }

    private func fadeInSegment(id: UUID) {
        fadeInTasks[id]?.cancel()
        fadeInTasks[id] = Task {
            let steps = 60
            let stepDuration = 3.0 / Double(steps)
            for step in 1...steps {
                guard !Task.isCancelled else { return }
                try? await Task.sleep(nanoseconds: UInt64(stepDuration * 1_000_000_000))
                await MainActor.run {
                    guard let index = tailSegments.firstIndex(where: { $0.id == id }) else { fadeInTasks.removeValue(forKey: id); return }
                    let t = Double(step) / Double(steps)
                    tailSegments[index].opacity = t * t
                }
            }
            _ = await MainActor.run { fadeInTasks.removeValue(forKey: id) }
        }
    }

    private func fadeInBall(id: UUID) {
        fadeInTasks[id]?.cancel()
        fadeInTasks[id] = Task {
            let steps = 60
            let stepDuration = 3.0 / Double(steps)
            for step in 1...steps {
                guard !Task.isCancelled else { return }
                try? await Task.sleep(nanoseconds: UInt64(stepDuration * 1_000_000_000))
                await MainActor.run {
                    guard let index = balls.firstIndex(where: { $0.id == id }) else { fadeInTasks.removeValue(forKey: id); return }
                    let t = Double(step) / Double(steps)
                    balls[index].opacity = t * t
                }
            }
            _ = await MainActor.run { fadeInTasks.removeValue(forKey: id) }
        }
    }
    
    // MARK: - Session Feedback
    private func generateSessionFeedback() {
        guard let startTime = tableStartTime else { return }
        let timeTaken = Date().timeIntervalSince(startTime)
        let accuracy = Double(targetBallCount - tableErrors) / Double(targetBallCount)
        
        var feedbackMessage = ""
        
        if accuracy >= 0.9 {
            feedbackMessage = "Great stuff! Excellent accuracy on the \(currentTable)× table!"
        } else if accuracy >= 0.7 {
            feedbackMessage = "Well done! Good job on the \(currentTable)× table."
        } else {
            feedbackMessage = "Keep practicing! Focus on the \(currentTable)× table."
        }
        
        if timeTaken < 30 {
            feedbackMessage += " Very fast!"
        } else if timeTaken > 60 {
            feedbackMessage += " Try to speed up next time."
        }
        
        recentlyCompletedTable = currentTable
        completionMessage = feedbackMessage
        
        sessionFeedback = SessionFeedback(
            title: "Table Complete",
            message: feedbackMessage,
            accuracy: accuracy,
            timeTaken: timeTaken,
            errors: tableErrors,
            recommendedTables: accuracy < 0.7 ? [currentTable] : []
        )
    }
    
    func playAgain() {
        recentlyCompletedTable = nil
        completionMessage = ""
        isComplete = false
        startTable()
    }
    
    func selectNewTable(_ table: Int) {
        currentTable = table
        saveProgress()
        recentlyCompletedTable = nil
        completionMessage = ""
        isComplete = false
        startTable()
    }
}
