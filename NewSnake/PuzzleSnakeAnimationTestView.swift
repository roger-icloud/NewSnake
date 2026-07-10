import SwiftUI
import Combine

enum MagnifyingState: String, Equatable {
    case none
    case paused
    case covering
    case fading
}

@MainActor
final class SnakeAnimationController: ObservableObject {
    @Published var headPosition: CGPoint = .zero
    @Published var segmentPositions: [CGPoint] = []
    @Published var isReplaying = false
    @Published var isRecording = false
    @Published var recordedPath: [CGPoint] = []
    @Published var magnifyingPoint: CGPoint = .zero
    @Published var magnifyingIndex: Int = 0
    @Published var magnifyingState: MagnifyingState = .none
    @Published var magnifyingCoverIndex: Int? = nil
    @Published var coverOffset: CGSize = .zero
    @Published var fadeOpacity: CGFloat = 1.0
    
    var boardSize: CGSize = .zero
    var segmentCount: Int = 12
    var segmentSpacing: CGFloat = 58
    var headRadius: CGFloat = 26.5
    var movementSpeed: CGFloat = 300
    var magnifyingPauseDuration: TimeInterval = 0.7
    var magnifyingRadius: CGFloat = 5
    var magnifyingScale: CGFloat = 1.0
    
    private var headHistory: [CGPoint] = []
    private var tailSpacings: [CGFloat]?
    private var puzzleSnakePath: [CGPoint] = []
    private let minimumHistoryDistance: CGFloat = 2
    private var replayDistance: CGFloat = 0
    private var lastReplayTime: Date?
    private var magnifyingPauseStart: Date?
    private var magnifyingCoverStart: Date?
    private var magnifyingCoverDuration: TimeInterval = 0.5
    private var magnifyingCoverFrom: CGPoint = .zero
    private var magnifyingCoverTo: CGPoint = .zero
    private var magnifyingFadeStart: Date?
    private var isCompletion: Bool = false
    
    init(segmentCount: Int = 12) {
        self.segmentCount = segmentCount
    }
    
    func configureBoard(size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        boardSize = size
        let scale = size.width / 350.0
        segmentSpacing = 58 * scale
        headRadius = (61 * scale - 8) / 2
        reset()
    }
    
    func reset() {
        headPosition = CGPoint(x: boardSize.width / 2, y: boardSize.height / 2)
        headHistory = [headPosition]
        segmentPositions = Array(repeating: headPosition, count: segmentCount)
        recordedPath = []
        replayDistance = 0
        isReplaying = false
        isRecording = false
        isCompletion = false
        tailSpacings = nil
        magnifyingIndex = segmentCount + 1
        magnifyingState = .none
        magnifyingCoverIndex = nil
        coverOffset = .zero
        fadeOpacity = 1.0
        magnifyingCoverStart = nil
        magnifyingFadeStart = nil
    }
    
    func configurePuzzle(boardSize: CGSize, snakePath: [CGPoint], magnifyingPoint: CGPoint, recordedPath: [CGPoint]) {
        guard boardSize.width > 0, boardSize.height > 0, snakePath.count > 1 else { return }
        isRecording = false
        isReplaying = false
        isCompletion = false
        self.boardSize = boardSize
        self.magnifyingPoint = magnifyingPoint
        self.magnifyingIndex = 0
        self.magnifyingPauseStart = nil
        self.magnifyingState = .none
        self.magnifyingCoverIndex = nil
        self.coverOffset = .zero
        self.fadeOpacity = 1.0
        self.magnifyingCoverStart = nil
        self.magnifyingFadeStart = nil
        self.recordedPath = recordedPath
        self.puzzleSnakePath = snakePath
        self.headPosition = snakePath.first ?? .zero
        self.headHistory = snakePath.reversed()
        
        var spacings: [CGFloat] = []
        var cumulative: CGFloat = 0
        for i in 1..<snakePath.count {
            cumulative += distanceBetween(snakePath[i-1], snakePath[i])
            spacings.append(cumulative)
        }
        self.tailSpacings = spacings
        updateSegmentPositions()
    }
    
    func startCompletion() {
        guard !recordedPath.isEmpty, boardSize.width > 0 else { return }
        isRecording = false
        isCompletion = true
        isReplaying = true
        replayDistance = 0
        magnifyingIndex = 0
        magnifyingPauseStart = nil
        magnifyingState = .none
        magnifyingCoverIndex = nil
        coverOffset = .zero
        fadeOpacity = 1.0
        magnifyingCoverStart = nil
        magnifyingFadeStart = nil
        lastReplayTime = Date()
    }
    
    /// Position for a puzzle segment (0 is head, 1...segmentCount are tail).
    func position(forSegmentIndex index: Int) -> CGPoint {
        if index == 0 { return headPosition }
        let tailIndex = index - 1
        guard tailIndex < segmentPositions.count else { return headPosition }
        return segmentPositions[tailIndex]
    }
    
    /// Scale for a puzzle segment while it is under the magnifying point.
    func magnifyScale(forSegmentIndex index: Int) -> CGFloat {
        isReplaying && index == magnifyingIndex ? magnifyingScale : 1.0
    }
    
    // MARK: - Start position
    func loadPuzzleShape(shape: [[CGPoint]]) {
        guard boardSize.width > 0, boardSize.height > 0, !shape.isEmpty else { return }
        isRecording = false
        isReplaying = false
        let chosen = shape.randomElement() ?? shape[0]
        recordedPath = chosen.map { point in
            clamped(position: CGPoint(
                x: point.x * boardSize.width,
                y: point.y * boardSize.height
            ))
        }
        headPosition = recordedPath.first ?? headPosition
        headHistory = [headPosition]
        segmentPositions = Array(repeating: headPosition, count: segmentCount)
    }
    
    func setStartPosition(_ point: CGPoint) {
        guard !isRecording, !isReplaying, boardSize.width > 0 else { return }
        headPosition = clamped(position: point)
        recordedPath = [headPosition]
        headHistory = [headPosition]
    }
    
    // MARK: - Recording
    func startRecording() {
        isRecording = true
        isReplaying = false
        recordedPath = [headPosition]
    }
    
    func recordPoint(_ point: CGPoint) {
        guard isRecording else { return }
        let clamped = clamped(position: point)
        recordedPath.append(clamped)
    }
    
    func stopRecording() {
        isRecording = false
    }
    
    // MARK: - Ending presets
    enum EndingType {
        case spiral, loop, zigzag, straight
    }
    
    func appendEnding(_ type: EndingType) {
        guard !recordedPath.isEmpty, boardSize.width > 0 else { return }
        isRecording = false
        isReplaying = false
        let start = recordedPath.last!
        let lastDirection = direction(at: max(0, recordedPath.count - 2))
        let points = generateEnding(type: type, from: start, direction: lastDirection)
        recordedPath.append(contentsOf: points)
        headHistory = [recordedPath.first!]
        segmentPositions = Array(repeating: recordedPath.first!, count: segmentCount)
    }
    
    private func direction(at index: Int) -> CGVector {
        guard recordedPath.count > 1, index >= 0, index < recordedPath.count - 1 else { return CGVector(dx: 1, dy: 0) }
        let dx = recordedPath[index + 1].x - recordedPath[index].x
        let dy = recordedPath[index + 1].y - recordedPath[index].y
        let length = hypot(dx, dy)
        return length > 0 ? CGVector(dx: dx / length, dy: dy / length) : CGVector(dx: 1, dy: 0)
    }
    
    private func generateEnding(type: EndingType, from start: CGPoint, direction: CGVector) -> [CGPoint] {
        let count = 40
        let radius: CGFloat = min(boardSize.width, boardSize.height) / 5
        var points: [CGPoint] = []
        
        switch type {
        case .spiral:
            for i in 1...count {
                let angle = CGFloat(i) * 0.5
                let r = radius * CGFloat(i) / CGFloat(count)
                points.append(clamped(position: CGPoint(
                    x: start.x + cos(angle) * r,
                    y: start.y + sin(angle) * r
                )))
            }
        case .loop:
            let center = CGPoint(
                x: start.x - direction.dy * radius,
                y: start.y + direction.dx * radius
            )
            let startAngle = atan2(start.y - center.y, start.x - center.x)
            for i in 1...count {
                let angle = startAngle + CGFloat(i) * 2 * .pi / CGFloat(count)
                points.append(clamped(position: CGPoint(
                    x: center.x + cos(angle) * radius,
                    y: center.y + sin(angle) * radius
                )))
            }
        case .zigzag:
            let perp = CGVector(dx: -direction.dy, dy: direction.dx)
            let step = radius * 2 / CGFloat(count)
            for i in 1...count {
                let offset = (i % 2 == 0 ? 1 : -1) * radius
                points.append(clamped(position: CGPoint(
                    x: start.x + direction.dx * CGFloat(i) * step + perp.dx * offset,
                    y: start.y + direction.dy * CGFloat(i) * step + perp.dy * offset
                )))
            }
        case .straight:
            let step = radius * 2 / CGFloat(count)
            for i in 1...count {
                points.append(clamped(position: CGPoint(
                    x: start.x + direction.dx * CGFloat(i) * step,
                    y: start.y + direction.dy * CGFloat(i) * step
                )))
            }
        }
        
        return points
    }
    
    // MARK: - Replay
    func startReplay() {
        guard !recordedPath.isEmpty, boardSize.width > 0 else { return }
        replayDistance = 0
        headHistory = [recordedPath.first!]
        headPosition = recordedPath.first!
        segmentPositions = Array(repeating: headPosition, count: segmentCount)
        isReplaying = true
        isCompletion = false
        magnifyingIndex = segmentCount + 1
        lastReplayTime = Date()
    }
    
    func stopReplay() {
        isReplaying = false
    }
    
    func updateReplay() {
        guard isReplaying, !recordedPath.isEmpty else { return }
        let now = Date()
        let dt = now.timeIntervalSince(lastReplayTime ?? now)
        lastReplayTime = now
        
        switch magnifyingState {
        case .paused:
            if let pauseStart = magnifyingPauseStart,
               now.timeIntervalSince(pauseStart) >= magnifyingPauseDuration {
                endMagnifyingPause()
            }
            return
            
        case .covering:
            updateCovering(at: now)
            return
            
        case .fading:
            updateFading(at: now)
            return
            
        case .none:
            // Drive the head along the recorded path (perimeter tour then magnifying point).
            replayDistance += CGFloat(movementSpeed * dt)
            let totalLength = pathLength(recordedPath)
            guard totalLength > 0 else { return }
            
            let newPosition = isCompletion
                ? position(atDistance: replayDistance, along: recordedPath)
                : position(atDistance: replayDistance.truncatingRemainder(dividingBy: totalLength), along: recordedPath)
            updateDirectPosition(newPosition)
            
            // Start a pause when the current segment reaches the magnifying point.
            if magnifyingIndex < segmentCount + 1 {
                let segmentPosition = magnifyingIndex == 0 ? headPosition : segmentPositions[magnifyingIndex - 1]
                if distanceBetween(segmentPosition, magnifyingPoint) < magnifyingRadius {
                    startMagnifyingPause(at: now)
                }
            }
        }
    }
    
    private func startMagnifyingPause(at now: Date) {
        snapToMagnifyingPoint()
        magnifyingState = .paused
        magnifyingPauseStart = now
    }
    
    private func endMagnifyingPause() {
        magnifyingPauseStart = nil
        
        if magnifyingIndex < segmentCount {
            startMagnifyingCover()
        } else {
            startMagnifyingFade()
        }
    }
    
    private func startMagnifyingCover() {
        guard let spacings = tailSpacings else { return }
        let nextIndex = magnifyingIndex + 1
        guard nextIndex <= segmentCount, nextIndex - 1 < spacings.count else { return }
        
        let exitPoint = recordedPath.last ?? magnifyingPoint
        let dx = exitPoint.x - magnifyingPoint.x
        let dy = exitPoint.y - magnifyingPoint.y
        let exitLength = hypot(dx, dy)
        let unitX = exitLength > 0 ? dx / exitLength : 1.0
        let unitY = exitLength > 0 ? dy / exitLength : 0.0
        
        let fromDistance = magnifyingIndex == 0 ? 0 : spacings[magnifyingIndex - 1]
        let toDistance = spacings[nextIndex - 1]
        let coverDistance = toDistance - fromDistance
        
        magnifyingCoverFrom = CGPoint(x: magnifyingPoint.x + unitX * fromDistance,
                                      y: magnifyingPoint.y + unitY * fromDistance)
        magnifyingCoverTo = CGPoint(x: magnifyingPoint.x + unitX * toDistance,
                                    y: magnifyingPoint.y + unitY * toDistance)
        magnifyingCoverDuration = coverDistance > 0 ? TimeInterval(coverDistance / movementSpeed) : 0.3
        magnifyingCoverStart = Date()
        magnifyingCoverIndex = nextIndex
        magnifyingState = .covering
    }
    
    private func updateCovering(at now: Date) {
        guard let coverStart = magnifyingCoverStart else { finishMagnifyingCover(); return }
        let elapsed = now.timeIntervalSince(coverStart)
        let t = max(0, min(1, elapsed / magnifyingCoverDuration))
        
        let newHead = CGPoint(
            x: magnifyingCoverFrom.x + (magnifyingCoverTo.x - magnifyingCoverFrom.x) * CGFloat(t),
            y: magnifyingCoverFrom.y + (magnifyingCoverTo.y - magnifyingCoverFrom.y) * CGFloat(t)
        )
        updateDirectPosition(newHead)
        
        // Track the covering segment's position so the lens can overlay it.
        if let coverIndex = magnifyingCoverIndex, coverIndex - 1 < segmentPositions.count {
            let coverPosition = segmentPositions[coverIndex - 1]
            coverOffset = CGSize(width: coverPosition.x - magnifyingPoint.x,
                                 height: coverPosition.y - magnifyingPoint.y)
        }
        
        if t >= 1 {
            finishMagnifyingCover()
        }
    }
    
    private func finishMagnifyingCover() {
        coverOffset = .zero
        if let coverIndex = magnifyingCoverIndex {
            magnifyingIndex = coverIndex
            magnifyingCoverIndex = nil
        }
        snapToMagnifyingPoint()
        magnifyingState = .paused
        magnifyingPauseStart = Date()
    }
    
    private func startMagnifyingFade() {
        magnifyingFadeStart = Date()
        magnifyingState = .fading
        fadeOpacity = 1.0
    }
    
    private func updateFading(at now: Date) {
        guard let fadeStart = magnifyingFadeStart else { finishMagnifyingFade(); return }
        let elapsed = now.timeIntervalSince(fadeStart)
        let t = max(0, min(1, elapsed / 1.0))
        fadeOpacity = 1.0 - CGFloat(t)
        if t >= 1 {
            finishMagnifyingFade()
        }
    }
    
    private func finishMagnifyingFade() {
        fadeOpacity = 0
        isReplaying = false
        isCompletion = false
        magnifyingState = .none
        magnifyingIndex = segmentCount + 1
        magnifyingCoverIndex = nil
        magnifyingFadeStart = nil
    }
    
    func updateDirectPosition(_ point: CGPoint) {
        guard boardSize.width > 0, boardSize.height > 0 else { return }
        headPosition = isCompletion ? point : clamped(position: point)
        recordHeadPosition()
        updateSegmentPositions()
    }
    
    /// Snap the current magnifying segment exactly to the magnifying point and position the head accordingly.
    private func snapToMagnifyingPoint() {
        guard !puzzleSnakePath.isEmpty, !recordedPath.isEmpty else { return }
        let exitPoint = recordedPath.last!
        let dx = exitPoint.x - magnifyingPoint.x
        let dy = exitPoint.y - magnifyingPoint.y
        let exitLength = hypot(dx, dy)
        let unitX = exitLength > 0 ? dx / exitLength : 1.0
        let unitY = exitLength > 0 ? dy / exitLength : 0.0
        
        let distanceBehindHead: CGFloat
        if magnifyingIndex == 0 {
            distanceBehindHead = 0
        } else if let spacings = tailSpacings, magnifyingIndex - 1 < spacings.count {
            distanceBehindHead = spacings[magnifyingIndex - 1]
        } else {
            distanceBehindHead = CGFloat(magnifyingIndex) * segmentSpacing
        }
        
        headPosition = CGPoint(
            x: magnifyingPoint.x + unitX * distanceBehindHead,
            y: magnifyingPoint.y + unitY * distanceBehindHead
        )
        
        // Keep the full path history including the perimeter tour up to the magnifying point.
        let magnifyingPointIndex = max(1, recordedPath.count - 2)
        let tourPoints = Array(recordedPath[1..<magnifyingPointIndex])
        headHistory = puzzleSnakePath.reversed() + tourPoints + [magnifyingPoint, headPosition]
        updateSegmentPositions()
    }
    
    // MARK: - Path helpers
    private func pathLength(_ path: [CGPoint]) -> CGFloat {
        guard path.count > 1 else { return 0 }
        var length: CGFloat = 0
        for i in 1..<path.count {
            length += distanceBetween(path[i-1], path[i])
        }
        return length
    }
    
    private func position(atDistance target: CGFloat, along path: [CGPoint]) -> CGPoint {
        guard path.count > 1 else { return path.first ?? .zero }
        var length: CGFloat = 0
        for i in 1..<path.count {
            let segmentLength = distanceBetween(path[i-1], path[i])
            if length + segmentLength >= target {
                let ratio = segmentLength == 0 ? 0 : (target - length) / segmentLength
                return CGPoint(x: path[i-1].x + (path[i].x - path[i-1].x) * ratio,
                               y: path[i-1].y + (path[i].y - path[i-1].y) * ratio)
            }
            length += segmentLength
        }
        return path.last!
    }
    
    // MARK: - Tail following
    private func updateSegmentPositions() {
        guard !headHistory.isEmpty else { return }
        var positions: [CGPoint] = []
        for index in 0..<segmentCount {
            let distanceBehindHead: CGFloat
            if let spacings = tailSpacings, index < spacings.count {
                distanceBehindHead = spacings[index]
            } else {
                distanceBehindHead = CGFloat(index + 1) * segmentSpacing
            }
            let position = historicalPosition(distanceBehindHead: distanceBehindHead) ?? headPosition
            positions.append(position)
        }
        segmentPositions = positions
    }
    
    private func recordHeadPosition() {
        guard let lastPosition = headHistory.last else { headHistory.append(headPosition); return }
        guard distanceBetween(lastPosition, headPosition) >= minimumHistoryDistance else { return }
        headHistory.append(headPosition)
        trimHeadHistory()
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
        let requiredDistance = (tailSpacings?.last ?? CGFloat(segmentCount) * segmentSpacing) + segmentSpacing * 2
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
            x: min(max(position.x, headRadius), max(headRadius, boardSize.width - headRadius)),
            y: min(max(position.y, headRadius), max(headRadius, boardSize.height - headRadius))
        )
    }
    
    private func distanceBetween(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }
}

struct PuzzleSnakeAnimationTestView: View {
    let onBack: () -> Void
    let table: Int
    
    @StateObject private var controller = SnakeAnimationController()
    @State private var lastUpdate = Date()
    private let timer = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()
    
    private var snakeColor: Color {
        let c = TableColors.colorComponentsForTable(table)
        return Color(red: c.red, green: c.green, blue: c.blue)
    }
    
    var body: some View {
        GeometryReader { geometry in
            let isPad = UIDevice.current.userInterfaceIdiom == .pad
            let isSmallScreen = geometry.size.height < 800
            let isSmallPhone = !isPad && geometry.size.height < 700
            let boardLength: CGFloat = isPad ? 550 : max(240, min(350, min(geometry.size.width - 32, geometry.size.height - 180)))
            let boardSize = CGSize(width: boardLength, height: boardLength)
            let scale = boardLength / 350.0
            let segmentSize: CGFloat = 61 * scale
            let headDiameter = segmentSize - 8
            
            VStack(spacing: isSmallScreen ? 4 : 8) {
                HStack {
                    Button(action: onBack) {
                        Text("Back")
                            .font(.custom("ChalkboardSE-Regular", size: isSmallScreen ? 12 : 14))
                            .foregroundColor(.accentColor)
                    }
                    .padding(.leading)
                    Spacer()
                    Text("Snake Test")
                        .font(.custom("ChalkboardSE-Bold", size: isSmallScreen ? 18 : 22))
                    Spacer()
                    HStack(spacing: 12) {
                        Button(action: {
                            if controller.isRecording {
                                controller.stopRecording()
                            } else {
                                controller.startRecording()
                            }
                        }) {
                            Text(controller.isRecording ? "Stop" : "Record")
                                .font(.custom("ChalkboardSE-Regular", size: isSmallScreen ? 12 : 14))
                        }
                        Button(action: {
                            controller.startReplay()
                        }) {
                            Text("Replay")
                                .font(.custom("ChalkboardSE-Regular", size: isSmallScreen ? 12 : 14))
                        }
                        .disabled(controller.isRecording || controller.recordedPath.isEmpty)
                        
                        Menu {
                            Button("Load puzzle snake") {
                                controller.loadPuzzleShape(shape: snakeShapeLibrary)
                            }
                            Button("Add spiral ending") {
                                controller.appendEnding(.spiral)
                            }
                            .disabled(controller.recordedPath.isEmpty)
                            Button("Add loop ending") {
                                controller.appendEnding(.loop)
                            }
                            .disabled(controller.recordedPath.isEmpty)
                            Button("Add zigzag ending") {
                                controller.appendEnding(.zigzag)
                            }
                            .disabled(controller.recordedPath.isEmpty)
                            Button("Add straight ending") {
                                controller.appendEnding(.straight)
                            }
                            .disabled(controller.recordedPath.isEmpty)
                            Button("Reset") {
                                controller.reset()
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: isSmallScreen ? 14 : 18))
                                .foregroundColor(.primary)
                                .padding(.vertical, 4)
                        }
                    }
                    .padding(.trailing)
                }
                .padding(.vertical, isSmallScreen ? 4 : 8)
                
                ZStack {
                    RoundedRectangle(cornerRadius: 24)
                        .fill(Color(.secondarySystemBackground))
                    RoundedRectangle(cornerRadius: 24)
                        .stroke(snakeColor.opacity(0.6), lineWidth: 4)
                    
                    if !controller.recordedPath.isEmpty {
                        Path { path in
                            guard let first = controller.recordedPath.first else { return }
                            path.move(to: first)
                            for point in controller.recordedPath.dropFirst() {
                                path.addLine(to: point)
                            }
                        }
                        .stroke(snakeColor.opacity(0.3), lineWidth: 2)
                    }
                    
                    SnakeHeadView(color: snakeColor, diameter: headDiameter, tableNumber: table)
                        .position(controller.headPosition)
                    
                    if controller.isReplaying {
                        ForEach(0..<controller.segmentPositions.count, id: \.self) { index in
                            SnakeSegmentView(
                                number: (index + 1) * table,
                                table: table,
                                isBlank: false,
                                state: .filled,
                                isHovered: false,
                                isError: false,
                                size: segmentSize
                            )
                            .position(controller.segmentPositions[index])
                        }
                    }
                }
                .frame(width: boardLength, height: boardLength)
                .onAppear {
                    controller.configureBoard(size: boardSize)
                }
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if controller.isRecording {
                                controller.recordPoint(value.location)
                            } else if !controller.isReplaying && controller.recordedPath.count <= 1 {
                                controller.setStartPosition(value.location)
                            }
                        }
                )
                .onReceive(timer) { _ in
                    if controller.isReplaying {
                        controller.updateReplay()
                    }
                }
                
                Text(controller.isRecording ? "Drag to record a path" : "Drag head to set start, use ••• for presets, then Replay")
                    .font(.custom("ChalkboardSE-Regular", size: isSmallScreen ? 12 : 14))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                
                Spacer(minLength: 0)
            }
            .padding(.top, isSmallPhone ? 8 : 16)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }
}
