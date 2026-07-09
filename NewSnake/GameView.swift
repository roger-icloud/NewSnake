import SwiftUI
import Combine
import UIKit

struct GameView: View {
    enum ControlMode: String, CaseIterable {
        case tilt, joystick, keyboard, touch
    }

    let userId: UUID
    @ObservedObject var userManager: UserManager
    let onBack: () -> Void

    @StateObject private var game: GameModel
    @StateObject private var motion = MotionController()
    @StateObject private var joystick = JoystickController()
    @StateObject private var keyboard = KeyboardController()
    @State private var lastUpdate = Date()
    @State private var showingAdmin = false
    @State private var controlMode: ControlMode = .tilt
    @State private var showUserSelection = false
    @State private var showTableSelector = false
    @State private var previousOrientation: UIInterfaceOrientationMask? = nil
    
    // Touch control and recording
    @State private var isDragging = false
    @State private var recordedPath: [CGPoint] = []
    @State private var pathTimestamps: [Date] = []
    @State private var dragStartPoint: CGPoint = .zero
    @State private var lastTouchPoint: CGPoint = .zero
    @State private var useDirectControl = true // Direct position vs vector control
    @State private var fingerOffset: CGFloat = 40 // Offset for finger visibility

    private let timer = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    init(userId: UUID, userManager: UserManager, onBack: @escaping () -> Void) {
        self.userId = userId
        self.userManager = userManager
        self.onBack = onBack
        self._game = StateObject(wrappedValue: GameModel(userId: userId, userManager: userManager))
    }

    var body: some View {
        GeometryReader { geometry in
            let isPad = UIDevice.current.userInterfaceIdiom == .pad
            let isSmallScreen = geometry.size.height < 800
            let isSmallPhone = !isPad && geometry.size.height < 700
            let boardLength: CGFloat = isPad ? 550 : (isSmallPhone ? 280 : 350)
            let boardSize = CGSize(width: boardLength, height: boardLength)

            ZStack {
                VStack(spacing: isSmallScreen ? 4 : 8) {
                    // Header
                    headerView

                    Spacer(minLength: 0)

                    // Game board
                    ZStack {
                        RoundedRectangle(cornerRadius: 24)
                            .fill(Color(.secondarySystemBackground))
                        RoundedRectangle(cornerRadius: 24)
                            .stroke(GameModel.colorForTable(game.currentTable).opacity(0.6), lineWidth: 4)

                        ForEach(game.tailSegments, id: \.id) { segment in
                            TailSegmentView(number: segment.number, table: segment.table, opacity: segment.opacity)
                                .frame(width: game.ballRadius * 2, height: game.ballRadius * 2)
                                .position(segment.position)
                                .id("segment-\(segment.id)-\(game.currentTable)")  // Force recreation on table change
                        }

                        ForEach(game.balls) { ball in
                            if !ball.isCollected {
                                BallView(number: ball.number,
                                         table: game.currentTable,
                                         isActive: ball.number == game.nextNumber,
                                         hintDelay: game.hintDelay,
                                         opacity: ball.opacity)
                                    .frame(width: game.ballRadius * 2, height: game.ballRadius * 2)
                                    .position(ball.position)
                            }
                        }

                        SnakeHeadView(
                            color: GameModel.colorForTable(game.currentTable),
                            diameter: game.snakeRadius * 2,
                            tableNumber: game.currentTable
                        )
                        .position(game.snakePosition)
                    }
                    .id("gameboard-\(game.currentTable)")  // Stable ID - don't break touch gesture
                    .frame(width: boardLength, height: boardLength)
                    .gesture(
                        DragGesture(minimumDistance: 10)
                            .onChanged { value in
                                if controlMode == .touch {
                                    handleTouchDrag(value: value, boardSize: boardSize)
                                }
                            }
                            .onEnded { value in
                                if controlMode == .touch {
                                    handleTouchEnd()
                                }
                            }
                    )
                    .onAppear {
                        game.configureBoard(size: boardSize)
                        game.configureForScreen(isPhone: !isPad)
                        motion.start()
                    }
                    .onDisappear { motion.stop() }

                    Spacer(minLength: 0)

                    // Joystick (dimmed unless in joystick mode)
                    joystickView(size: isSmallScreen ? 90 : 120, knobSize: isSmallScreen ? 40 : 50)
                        .opacity(controlMode == .joystick ? 1.0 : 0.35)
                        .saturation(controlMode == .joystick ? 1.0 : 0.0)
                        .allowsHitTesting(controlMode == .joystick)
                        .padding(.bottom, 24)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if showingAdmin {
                    AdminOverlay(
                        isShowing: $showingAdmin,
                        controlMode: $controlMode,
                        game: game,
                        userManager: userManager
                    ) { showUserSelection = true }
                }

                if showUserSelection {
                    UserSelectionScreen(userManager: userManager) { user in
                        userManager.setCurrentUser(user)
                        showUserSelection = false
                    }
                }
                
                if showTableSelector {
                    ZStack {
                        Color.black.opacity(0.4).ignoresSafeArea()
                        
                        VStack(spacing: 20) {
                            Text("Choose Practice Table")
                                .font(.custom("ChalkboardSE-Bold", size: 24))
                            
                            ProgressSelectorView(
                                game: game,
                                userManager: userManager,
                                onTableSelect: { table in
                                    game.selectNewTable(table)
                                    showTableSelector = false
                                }
                            )
                            
                            Button("Cancel") {
                                showTableSelector = false
                            }
                            .font(.custom("ChalkboardSE-Regular", size: 16))
                            .foregroundColor(.secondary)
                            .buttonStyle(.plain)
                        }
                        .padding(24)
                        .background(Color(.systemBackground))
                        .cornerRadius(16)
                        .shadow(radius: 20)
                        .frame(maxWidth: 400)
                        .padding(40)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.systemBackground))
            .onAppear {
                if #available(iOS 16.0, *) {
                    lockOrientation()
                }
            }
            .onDisappear {
                if #available(iOS 16.0, *) {
                    unlockOrientation()
                }
            }
            .background(KeyboardResponderView(keyboardController: keyboard).frame(width: 0, height: 0))
            .onReceive(timer) { now in
                let dt = now.timeIntervalSince(lastUpdate)
                lastUpdate = now
                
                // Only use vector-based movement when not in direct touch control
                if !(controlMode == .touch && useDirectControl && isDragging) {
                    game.update(tilt: movementVector, deltaTime: dt)
                }
                // Direct control updates are handled immediately in handleTouchDrag
            }
            .font(.custom("ChalkboardSE-Regular", size: 17, relativeTo: .body))
        }
    }

    // MARK: - Header
    private var headerView: some View {
        VStack(spacing: 8) {
            HStack {
                // Left: back link
                Button(action: onBack) {
                    Text("Main Menu")
                        .font(.custom("ChalkboardSE-Regular", size: 14))
                        .foregroundColor(.accentColor)
                }
                .padding(.leading, 16)

                Spacer()

                // Centre: title
                Text("Number Snake")
                    .font(.custom("ChalkboardSE-Bold", size: 22))

                Spacer()

                // Right: user patch + hamburger
                HStack(spacing: 8) {
                    if let user = userManager.currentUser {
                        Circle()
                            .fill(Color(hex: user.avatarColor))
                            .frame(width: 32, height: 32)
                            .overlay(
                                Text(String(user.name.prefix(1)))
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                            )
                    }
                    Button { showingAdmin = true } label: {
                        Image(systemName: "line.3.horizontal")
                            .font(.title2)
                            .foregroundColor(.primary)
                    }
                }
                .padding(.trailing, 16)
            }
            .padding(.vertical, 8)
            .background(Color(.systemBackground))
            
            // Progress Selector
            ProgressSelectorView(
                game: game,
                userManager: userManager,
                onTableSelect: { table in
                    game.selectNewTable(table)
                }
            )
            
            // Feedback Banner (fixed height to prevent layout jump)
            HStack {
                if !game.completionMessage.isEmpty && game.recentlyCompletedTable != nil {
                    ScrollView(.horizontal, showsIndicators: false) {
                        Text(game.completionMessage)
                            .font(.custom("ChalkboardSE-Regular", size: 13))
                            .foregroundColor(.green)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                Capsule()
                                    .fill(Color.green.opacity(0.1))
                                    .overlay(
                                        Capsule()
                                            .stroke(Color.green.opacity(0.3), lineWidth: 1)
                                    )
                            )
                            .padding(.horizontal, 8)
                    }
                    .transition(.opacity.combined(with: .move(edge: .leading)))
                } else {
                    // Placeholder to maintain consistent height
                    Spacer()
                        .frame(height: 28)
                }
            }
            .frame(maxWidth: .infinity)
            .clipped()
            .animation(.easeInOut(duration: 0.6), value: game.completionMessage)
        }
    }

    // MARK: - Controls
    private var movementVector: CGVector {
        switch controlMode {
        case .tilt:     return motion.tilt
        case .joystick: return joystick.movementVector
        case .keyboard: return keyboard.movementVector
        case .touch:    
            if useDirectControl {
                // Direct control - no vector movement needed
                return .zero
            } else {
                // Vector-based control
                return isDragging ? calculateTouchVector() : .zero
            }
        }
    }

    private func joystickView(size: CGFloat, knobSize: CGFloat) -> some View {
        let center: CGFloat = size / 2
        return ZStack {
            Circle()
                .fill(Color.gray.opacity(0.5))
                .frame(width: size, height: size)
                .overlay(Circle().stroke(Color.gray.opacity(0.3), lineWidth: 2))

            Circle()
                .fill(LinearGradient(colors: [.red, .gray], startPoint: .top, endPoint: .bottom))
                .frame(width: knobSize, height: knobSize)
                .overlay(Circle().stroke(Color.white, lineWidth: 2))
                .frame(width: size, height: size)
                .offset(
                    x: joystick.isActive ? joystick.joystickPosition.x - center : 0,
                    y: joystick.isActive ? joystick.joystickPosition.y - center : 0
                )
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            joystick.handleDrag(value.location, in: CGRect(x: 0, y: 0, width: size, height: size))
                        }
                        .onEnded { _ in joystick.endTouch() }
                )
        }
        .frame(width: size, height: size)
        .onAppear { joystick.joystickPosition = CGPoint(x: center, y: center) }
    }
    
    // MARK: - Orientation Management
    @available(iOS 16.0, *)
    private func lockOrientation() {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { return }
        
        // Store current orientation (assume portrait as default for now)
        previousOrientation = .portrait
        
        // Lock to current orientation
        let currentOrientation = windowScene.interfaceOrientation
        let orientationMask: UIInterfaceOrientationMask
        
        switch currentOrientation {
        case .portrait:
            orientationMask = .portrait
        case .landscapeLeft:
            orientationMask = .landscapeLeft
        case .landscapeRight:
            orientationMask = .landscapeRight
        case .portraitUpsideDown:
            orientationMask = .portraitUpsideDown
        default:
            orientationMask = .portrait
        }
        
        windowScene.requestGeometryUpdate(.iOS(interfaceOrientations: orientationMask))
    }
    
    @available(iOS 16.0, *)
    private func unlockOrientation() {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let previousOrientation = previousOrientation else { return }
        
        // Restore to portrait orientation (default)
        windowScene.requestGeometryUpdate(.iOS(interfaceOrientations: previousOrientation))
    }
    
    // MARK: - Touch Control Functions
    
    private func handleTouchDrag(value: DragGesture.Value, boardSize: CGSize) {
        let currentPoint = value.location
        
        // Start recording if this is the first drag
        if !isDragging {
            isDragging = true
            recordedPath = [currentPoint]
            pathTimestamps = [Date()]
            dragStartPoint = currentPoint
            lastTouchPoint = currentPoint
        } else {
            // Record the path with timestamps
            recordedPath.append(currentPoint)
            pathTimestamps.append(Date())
        }
        
        if useDirectControl {
            // Direct position control - instant response
            lastTouchPoint = currentPoint
            
            // Apply offset for finger visibility (but not for stylus)
            let adjustedPoint = applyFingerOffset(to: currentPoint)
            game.updateDirectPosition(adjustedPoint)
        } else {
            // Vector-based control (fallback)
            let deltaX = currentPoint.x - dragStartPoint.x
            let deltaY = currentPoint.y - dragStartPoint.y
            let length = sqrt(deltaX * deltaX + deltaY * deltaY)
            if length > 0 {
                let directionX = deltaX / length
                let directionY = deltaY / length
                // Movement will be handled by movementVector property
            }
        }
    }
    
    private func handleTouchEnd() {
        isDragging = false
        
        // Stop the snake movement - handled by movementVector returning zero when not dragging
        
        // Save the recorded journey for potential animation replay
        if recordedPath.count > 5 { // Only save meaningful paths
            saveRecordedJourney()
        }
        
        // Clear current recording
        recordedPath = []
        pathTimestamps = []
    }
    
    private func calculateTouchVector() -> CGVector {
        guard recordedPath.count >= 2 else { return .zero }
        
        let currentPoint = recordedPath.last!
        let previousPoint = recordedPath[recordedPath.count - 2]
        
        let deltaX = currentPoint.x - previousPoint.x
        let deltaY = currentPoint.y - previousPoint.y
        
        // Normalize the vector and scale by speed
        let length = sqrt(deltaX * deltaX + deltaY * deltaY)
        if length > 0 {
            let speed = min(length / 20, 1.0) // Scale speed based on drag distance
            return CGVector(dx: (deltaX / length) * speed, dy: (deltaY / length) * speed)
        }
        
        return .zero
    }
    
    private func saveRecordedJourney() {
        // Create a journey record with path and timestamps
        let journey = RecordedJourney(
            path: recordedPath,
            timestamps: pathTimestamps,
            table: game.currentTable,
            date: Date()
        )
        
        // For now, just print the journey info
        // Later we can save to a database or use for animations
        print("🐍 Recorded journey: \(journey.path.count) points for table \(journey.table)")
        
        // TODO: Save to user's recorded journeys collection
        // This could be used for puzzle completion animations
    }
    
    // Apply offset for finger visibility while preserving stylus precision
    private func applyFingerOffset(to point: CGPoint) -> CGPoint {
        // For now, assume finger input and apply offset
        // TODO: Could detect stylus vs finger using touch properties if available
        let offsetDistance = fingerOffset
        
        // Calculate direction from drag start to current point
        let deltaX = point.x - dragStartPoint.x
        let deltaY = point.y - dragStartPoint.y
        let length = sqrt(deltaX * deltaX + deltaY * deltaY)
        
        if length > 0 {
            // Normalize and apply offset in the direction of movement
            let directionX = deltaX / length
            let directionY = deltaY / length
            
            return CGPoint(
                x: point.x + directionX * offsetDistance,
                y: point.y + directionY * offsetDistance
            )
        } else {
            // No movement yet, apply offset in a default direction (up)
            return CGPoint(x: point.x, y: point.y - offsetDistance)
        }
    }
}

// MARK: - Recorded Journey Model

struct RecordedJourney {
    let path: [CGPoint]
    let timestamps: [Date]
    let table: Int
    let date: Date
    
    // Calculate total duration of the journey
    var duration: TimeInterval {
        guard timestamps.count >= 2 else { return 0 }
        return timestamps.last!.timeIntervalSince(timestamps.first!)
    }
    
    // Get position at a specific time during the journey
    func position(at time: TimeInterval) -> CGPoint? {
        guard !path.isEmpty, !timestamps.isEmpty else { return nil }
        
        let targetTime = timestamps.first!.addingTimeInterval(time)
        
        // Find the timestamp that matches or is closest to our target time
        for (index, timestamp) in timestamps.enumerated() {
            if timestamp >= targetTime {
                return path[min(index, path.count - 1)]
            }
        }
        
        return path.last
    }
}
