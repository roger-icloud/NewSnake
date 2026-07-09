import SwiftUI

/// Size of the board container, used to compute all centres in board-local space.
struct BoardSizeKey: PreferenceKey {
    static var defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        let next = nextValue()
        if next != .zero { value = next }
    }
}

/// Manual snake shapes from route recorder (normalized coordinates 0-1)
let snakeShapeLibrary: [[CGPoint]] = [
    // Shape 1: Original curved shape
    [
        CGPoint(x: 0.0873, y: 0.0873),  // Segment 0 (head)
        CGPoint(x: 0.1936, y: 0.0927),  // Segment 1
        CGPoint(x: 0.2745, y: 0.1500),  // Segment 2
        CGPoint(x: 0.3273, y: 0.2373),  // Segment 3
        CGPoint(x: 0.2818, y: 0.3209),  // Segment 4
        CGPoint(x: 0.2473, y: 0.4191),  // Segment 5
        CGPoint(x: 0.2982, y: 0.5118),  // Segment 6
        CGPoint(x: 0.3791, y: 0.5664),  // Segment 7
        CGPoint(x: 0.4700, y: 0.5945),  // Segment 8
        CGPoint(x: 0.5536, y: 0.5545),  // Segment 9
        CGPoint(x: 0.6336, y: 0.6118),  // Segment 10
        CGPoint(x: 0.6718, y: 0.7045),  // Segment 11
        CGPoint(x: 0.7655, y: 0.7336),  // Segment 12
    ],
    // Shape 2: Straight diagonal
    [
        CGPoint(x: 0.0873, y: 0.0873),  // Segment 0
        CGPoint(x: 0.1561, y: 0.1561),  // Segment 1
        CGPoint(x: 0.2248, y: 0.2248),  // Segment 2
        CGPoint(x: 0.2936, y: 0.2936),  // Segment 3
        CGPoint(x: 0.3624, y: 0.3624),  // Segment 4
        CGPoint(x: 0.4312, y: 0.4312),  // Segment 5
        CGPoint(x: 0.5000, y: 0.5000),  // Segment 6
        CGPoint(x: 0.5688, y: 0.5688),  // Segment 7
        CGPoint(x: 0.6376, y: 0.6376),  // Segment 8
        CGPoint(x: 0.7064, y: 0.7064),  // Segment 9
        CGPoint(x: 0.7752, y: 0.7752),  // Segment 10
        CGPoint(x: 0.8439, y: 0.8439),  // Segment 11
        CGPoint(x: 0.9127, y: 0.9127),  // Segment 12
    ],
    // Shape 3: S-curve variant
    [
        CGPoint(x: 0.4918, y: 0.3191),  // Segment 0
        CGPoint(x: 0.5782, y: 0.3582),  // Segment 1
        CGPoint(x: 0.6618, y: 0.3927),  // Segment 2
        CGPoint(x: 0.7455, y: 0.4491),  // Segment 3
        CGPoint(x: 0.7582, y: 0.5491),  // Segment 4
        CGPoint(x: 0.6909, y: 0.6291),  // Segment 5
        CGPoint(x: 0.6100, y: 0.6982),  // Segment 6
        CGPoint(x: 0.5291, y: 0.7564),  // Segment 7
        CGPoint(x: 0.5227, y: 0.8536),  // Segment 8
        CGPoint(x: 0.6009, y: 0.9191),  // Segment 9
        CGPoint(x: 0.7045, y: 0.9309),  // Segment 10
        CGPoint(x: 0.8082, y: 0.9000),  // Segment 11
        CGPoint(x: 0.8991, y: 0.8573),  // Segment 12
    ],
    // Shape 4: C-curve
    [
        CGPoint(x: 0.1509, y: 0.4482),  // Segment 0
        CGPoint(x: 0.1709, y: 0.3491),  // Segment 1
        CGPoint(x: 0.2209, y: 0.2564),  // Segment 2
        CGPoint(x: 0.3191, y: 0.2518),  // Segment 3
        CGPoint(x: 0.4082, y: 0.3064),  // Segment 4
        CGPoint(x: 0.4509, y: 0.3982),  // Segment 5
        CGPoint(x: 0.4591, y: 0.5045),  // Segment 6
        CGPoint(x: 0.5045, y: 0.5900),  // Segment 7
        CGPoint(x: 0.5927, y: 0.6427),  // Segment 8
        CGPoint(x: 0.6864, y: 0.6682),  // Segment 9
        CGPoint(x: 0.7809, y: 0.6791),  // Segment 10
        CGPoint(x: 0.8500, y: 0.6018),  // Segment 11
        CGPoint(x: 0.8882, y: 0.5064),  // Segment 12
    ],
]

struct SnakePuzzleView: View {
    let userId: UUID
    let userManager: UserManager
    let initialTable: Int?
    let onBack: () -> Void

    // Table selection
    @State private var table = 2
    @State private var showingTableSelector = true
    private let segmentCount = 12
    @State private var showingAdmin = false

    // Snake segment positions for physics-based placement
    @State private var snakePath: [CGPoint] = []

    @State private var segments: [PuzzleSegment] = []
    @State private var numberQueue: [Int] = []            // remaining numbers, presented one at a time
    @State private var boardSize: CGSize = .zero             // measured once; drives all computed centres
    @State private var segmentCenters: [Int: CGPoint] = [:]   // array index -> centre (board-local)
    @State private var numberCenter: CGPoint = .zero          // resting centre of the current piece (board-local)
    @State private var targetedIndex: Int? = nil             // segment currently hovered
    @State private var errorSegmentIndex: Int? = nil         // segment flashing red after a wrong drop
    @State private var dragPoint: CGPoint? = nil             // DEBUG: computed object centre during drag
    
    // Head animation (exact from NumberSnake)
    @State private var headPosition: CGPoint = .zero
    @State private var isAnimatingHead = false
    @State private var recordedPath: [CGPoint] = []  // Record head's actual path as it moves
    @State private var animationTimer: Timer?
    @State private var animationStartTime: Date?
    @State private var animationPhase: Int = 0  // 0: perimeter phase, 1: exit phase, 2: fade-out phase, 3: table display phase, 4: well done fade phase, 5: complete
    @State private var segmentPositions: [Int: CGPoint] = [:]  // Current positions of all segments
    @State private var showingWellDone = false  // Show well done message
    @State private var snakeOpacity: CGFloat = 1.0  // For fade-out phase
    @State private var currentTableItem: Int = 0  // Current multiplication table item being displayed (0-11)
    @State private var tableItemOpacity: CGFloat = 0.0  // For cross-fade transition
    @State private var exitCompleteTime: Date?  // When exit phase completed
    @State private var exitedSegments: Set<Int> = []  // Segments that have exited the board
    @State private var wellDoneOpacity: CGFloat = 1.0  // For well done fade phase
    @State private var wellDoneFadeStartTime: Date?  // When well done fade phase started
    
    private let puzzleSpace = "puzzleSpace"
    private let segmentSize: CGFloat = 61          // segment + head diameter (game-like)
    private let segmentSpacing: CGFloat = 58       // centre-to-centre along the curve (~touching)
    private let hoverThreshold: CGFloat = 34       // catch radius; < spacing so neighbours don't grab
    private let debugMode = false   // DEBUG: overlay + console logging; set true to re-enable
    
    /// Snake colour for this table, mirroring the game's segment colour.
    private var snakeColor: Color {
        let c = TableColors.colorComponentsForTable(table)
        return Color(red: c.red, green: c.green, blue: c.blue)
    }
    
    /// The single loose number currently shown in the shared area.
    private var currentNumber: Int? { numberQueue.first }
    private var isComplete: Bool { !segments.isEmpty && numberQueue.isEmpty }
    
    var body: some View {
        GeometryReader { geometry in
            // Detect if device has small screen (iPad 5 or similar)
            let isSmallScreen = geometry.size.height < 800
            let verticalSpacing: CGFloat = isSmallScreen ? 4 : 8
            let headerFont: Font = .custom("ChalkboardSE-Bold", size: isSmallScreen ? 22 : 30)

            // Detect orientation
            let isLandscape = geometry.size.width > geometry.size.height

            ZStack {
                if isLandscape {
                    // Landscape layout: board on left, controls on right
                    HStack(spacing: 16) {
                        // Board on LHS
                        let isPad = UIDevice.current.userInterfaceIdiom == .pad
                        let boardLength: CGFloat = isPad ? 550 : 350
                        let boardGeoSize = CGSize(width: boardLength, height: boardLength)
                        ZStack {
                            // Board background and border (matching GameView styling)
                            RoundedRectangle(cornerRadius: 24)
                                .fill(Color(.secondarySystemBackground))
                            RoundedRectangle(cornerRadius: 24)
                                .stroke(snakeColor.opacity(0.6), lineWidth: 4)

                            // Snake: unnumbered head + numbered segments along the curve
                            ForEach(Array(segments.enumerated()), id: \.element.index) { index, segment in
                                Group {
                                    if segment.isHead {
                                        SnakeHeadView(color: snakeColor, diameter: segmentSize - 8, tableNumber: table)
                                    } else {
                                        SnakeSegmentView(
                                            number: segment.currentNumber ?? segment.expectedNumber,
                                            table: table,
                                            isBlank: segment.isBlank,
                                            state: segment.state,
                                            isHovered: targetedIndex == index,
                                            isError: errorSegmentIndex == index,
                                            size: segmentSize
                                        )
                                    }
                                }
                                .position(curvePosition(index: index, in: renderSize(boardGeoSize)))
                                
                            }

                            // Loose number to drag
                            if let number = currentNumber {
                                DraggableNumberView(
                                    number: number,
                                    table: table,
                                    coordinateSpaceName: puzzleSpace,
                                    onDragChanged: { translation in
                                        updateHover(translation: translation)
                                    },
                                    onDragEnded: { translation in
                                        _ = handleDrop(translation: translation)
                                    }
                                )
                                .id(number)
                                .position(spawnPosition(in: renderSize(boardGeoSize)))
                            }

                                                    }
                        .coordinateSpace(name: puzzleSpace)
                        .frame(width: boardLength, height: boardLength)
                        .onAppear {
                            boardSize = boardGeoSize
                            recomputeCenters()
                        }

                        // Controls on RHS
                        VStack(spacing: verticalSpacing) {
                            // Title row, inline with admin hamburger
                            HStack {
                                Button(action: onBack) {
                                    Text("Main Menu")
                                        .font(.custom("ChalkboardSE-Regular", size: 14))
                                        .foregroundColor(.accentColor)
                                }
                                .padding(.leading, 16)

                                Spacer()

                                Text("Snake Puzzle")
                                    .font(headerFont)
                                    .foregroundColor(.primary)
                                Spacer()

                                if let currentUser = userManager.currentUser {
                                    HStack(spacing: 8) {
                                        Circle()
                                            .fill(Color(hex: currentUser.avatarColor))
                                            .frame(width: 32, height: 32)
                                        Text(currentUser.name)
                                            .font(.custom("ChalkboardSE-Bold", size: 16))
                                            .foregroundColor(.primary)
                                    }
                                }

                                Button(action: {
                                    showingAdmin = true
                                }) {
                                    Image(systemName: "line.3.horizontal")
                                        .font(.title2)
                                        .foregroundColor(.primary)
                                        .padding(12)
                                        .background(Color(.systemBackground).opacity(0.8))
                                        .clipShape(Circle())
                                        .shadow(radius: 4)
                                }

                                DevelopmentLogButton()
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 8)

                            // Table indicator with change button
                            VStack(spacing: 4) {
                                HStack {
                                    Text("Table \(table) Puzzle  ·  \(isComplete ? "Snake complete" : "Drag the number to its place")")
                                        .font(.custom("ChalkboardSE-Regular", size: 15))
                                        .foregroundColor(.secondary)
                                    Button(action: {
                                        showingTableSelector = true
                                    }) {
                                        Image(systemName: "arrow.triangle.2.circlepath")
                                            .font(.system(size: 18))
                                            .foregroundColor(.blue)
                                            .padding(4)
                                    }
                                }
                                
                                // Well done marquee
                                if isComplete {
                                    HStack {
                                        Spacer()
                                        Text("🎉 Well done! Puzzle completed! 🎉")
                                            .font(.custom("ChalkboardSE-Bold", size: 16))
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
                                        Spacer()
                                    }
                                    .transition(.opacity.combined(with: .scale))
                                }
                            }

                            Spacer(minLength: 0)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                } else {
                    // Portrait layout
                    VStack(spacing: verticalSpacing) {
                    // Title row, inline with admin hamburger
                    HStack {
                        Button(action: onBack) {
                            Text("Main Menu")
                                .font(.custom("ChalkboardSE-Regular", size: 14))
                                .foregroundColor(.accentColor)
                        }
                        .padding(.leading, 16)

                        Spacer()

                        Text("Snake Puzzle")
                            .font(headerFont)
                            .foregroundColor(.primary)
                        Spacer()
                        Button(action: {
                            showingAdmin = true
                        }) {
                            Image(systemName: "line.3.horizontal")
                                .font(.title2)
                                .foregroundColor(.primary)
                                .padding(12)
                                .background(Color(.systemBackground).opacity(0.8))
                                .clipShape(Circle())
                                .shadow(radius: 4)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                    // Table indicator with change button
                    VStack(spacing: 4) {
                        HStack {
                            Text("Table \(table) Puzzle  ·  \(isComplete ? "Snake complete" : "Drag the number to its place")")
                                .font(.custom("ChalkboardSE-Regular", size: 15))
                                .foregroundColor(.secondary)
                            Button(action: {
                                showingTableSelector = true
                            }) {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(.system(size: 18))
                                    .foregroundColor(.blue)
                                    .padding(4)
                            }
                        }
                        
                        // Well done marquee with celebration animation
                        if isComplete {
                            HStack {
                                Spacer()
                                VStack(spacing: 4) {
                                    HStack {
                                        ForEach(0..<3, id: \.self) { _ in
                                            Text("🎉")
                                                .font(.title2)
                                                .scaleEffect(false ? 1.2 : 1.0)
                                                .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: false)
                                        }
                                    }
                                    Text("Puzzle completed!")
                                        .font(.custom("ChalkboardSE-Bold", size: 16))
                                        .foregroundColor(.green)
                                        .scaleEffect(false ? 1.1 : 1.0)
                                        .animation(.spring(response: 0.5, dampingFraction: 0.6), value: false)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    Capsule()
                                        .fill(Color.green.opacity(0.1))
                                        .overlay(
                                            Capsule()
                                                .stroke(Color.green.opacity(0.3), lineWidth: 1)
                                        )
                                        .shadow(color: .green.opacity(0.3), radius: false ? 8 : 4)
                                )
                                Spacer()
                            }
                            .transition(.asymmetric(
                                insertion: .scale(scale: 0.5).combined(with: .opacity),
                                removal: .opacity
                            ))
                            .onAppear {
                                // Trigger confetti effect
                                DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                                }
                            }
                        }
                    }

                    Spacer(minLength: 0)

                    // One board: the segments AND the loose number are siblings in
                    // the SAME container and the SAME coordinate space.
                    // Autodetect device and set board size
                    let isPad = UIDevice.current.userInterfaceIdiom == .pad
                    let boardLength: CGFloat = isPad ? 550 : 350
                    let boardGeoSize = CGSize(width: boardLength, height: boardLength)
                    ZStack {
                        // Board background and border (matching GameView styling)
                        RoundedRectangle(cornerRadius: 24)
                            .fill(Color(.secondarySystemBackground))
                        RoundedRectangle(cornerRadius: 24)
                            .stroke(snakeColor.opacity(0.6), lineWidth: 4)

                            // Snake: unnumbered head + numbered segments along the curve
                            ForEach(Array(segments.enumerated()), id: \.element.index) { index, segment in
                                Group {
                                    if segment.isHead {
                                        SnakeHeadView(color: snakeColor, diameter: segmentSize - 8, tableNumber: table)
                                    } else {
                                        SnakeSegmentView(
                                            number: segment.currentNumber ?? segment.expectedNumber,
                                            table: table,
                                            isBlank: segment.isBlank,
                                            state: segment.state,
                                            isHovered: targetedIndex == index,
                                            isError: errorSegmentIndex == index,
                                            size: segmentSize
                                        )
                                    }
                                }
                                .position(curvePosition(index: index, in: renderSize(boardGeoSize)))
                                
                            }
                            
                            // The single loose number - same container as the snake
                            if let number = currentNumber {
                                DraggableNumberView(
                                    number: number,
                                    table: table,
                                    coordinateSpaceName: puzzleSpace,
                                    onDragChanged: { translation in
                                        updateHover(translation: translation)
                                    },
                                    onDragEnded: { translation in
                                        _ = handleDrop(translation: translation)
                                    }
                                )
                                .id(number)   // fresh view per number so its offset resets
                                .position(spawnPosition(in: renderSize(boardGeoSize)))
                            }
                        }
                        .coordinateSpace(name: puzzleSpace)   // board-local == drag space == centre space
                        .frame(width: boardLength, height: boardLength)
                        .onAppear {
                            print("🐍 Puzzle board appeared - boardGeoSize: \(boardGeoSize)")
                            boardSize = boardGeoSize
                            recomputeCenters()
                            print("🐍 Board size set: \(boardSize), segments count: \(segments.count)")
                        }
                    .padding(.horizontal, 12)

                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .onAppear {
                // Use initialTable if provided, otherwise show selector
                if let initialTable = initialTable {
                    table = initialTable
                    showingTableSelector = false
                    setupPuzzle()
                }
            }
            .sheet(isPresented: $showingTableSelector) {
                TableSelectorView(selectedTable: $table, onConfirm: {
                    showingTableSelector = false
                    resetPuzzle()
                })
            }
        }
    }
    
    /// The size used for RENDERING must match the size used for HIT-TESTING
    /// (`boardSize`), otherwise the non-linear curve maps segments away from
    /// their catch-zones. Fall back to the geometry size only before the board
    /// has been measured.
    private func renderSize(_ geometrySize: CGSize) -> CGSize {
        boardSize == .zero ? geometrySize : boardSize
    }
    
    /// Recompute every centre from the measured board size. One source of truth,
    /// the same board-local space the segments and the piece are drawn in.
    private func recomputeCenters() {
        guard boardSize != .zero, !segments.isEmpty else { return }
        var centers: [Int: CGPoint] = [:]
        for index in segments.indices {
            centers[index] = curvePosition(index: index, in: boardSize)
        }
        segmentCenters = centers
        numberCenter = spawnPosition(in: boardSize)
    }
    
    /// Generate snake path using the shape library
    private func generateRandomCurveParameters(in size: CGSize) {
        // Use a random shape from the library
        let randomIndex = Int.random(in: 0..<snakeShapeLibrary.count)
        let normalizedShape = snakeShapeLibrary[randomIndex]
        
        // Convert normalized coordinates to actual board coordinates
        snakePath = normalizedShape.map { point in
            CGPoint(
                x: point.x * size.width,
                y: point.y * size.height
            )
        }
    }

    /// Position for a segment - animated or normal snake path
    private func curvePosition(index: Int, in size: CGSize) -> CGPoint {
        // Use animated position during snake animation
        if isAnimatingHead {
            return animatedPosition(for: index, in: size)
        }
        
        // Normal snake path from shape library
        guard !snakePath.isEmpty, index < snakePath.count else {
            // Fallback to vertical line if path is invalid
            let centerX = size.width / 2
            let margin: CGFloat = segmentSize + 20
            return CGPoint(x: centerX, y: margin + CGFloat(index) * segmentSpacing)
        }
        return snakePath[index]
    }

    /// Spawn point for the loose number, in board-local coordinates.
    /// Ensures spawn position is at least 100pt away from all snake segments.
    private func spawnPosition(in size: CGSize) -> CGPoint {
        let minDistance: CGFloat = 100

        // Try top-right corner first
        var candidate = CGPoint(x: size.width - 70, y: 70)

        // Check distance from all snake segments
        var minSegmentDistance: CGFloat = .infinity
        for index in segments.indices {
            let segmentPos = curvePosition(index: index, in: size)
            let distance = hypot(candidate.x - segmentPos.x, candidate.y - segmentPos.y)
            minSegmentDistance = min(minSegmentDistance, distance)
        }

        // If too close, try other corners
        if minSegmentDistance < minDistance {
            let corners = [
                CGPoint(x: 70, y: 70),  // top-left
                CGPoint(x: 70, y: size.height - 70),  // bottom-left
                CGPoint(x: size.width - 70, y: size.height - 70)  // bottom-right
            ]

            for corner in corners {
                var cornerDistance: CGFloat = .infinity
                for index in segments.indices {
                    let segmentPos = curvePosition(index: index, in: size)
                    let distance = hypot(corner.x - segmentPos.x, corner.y - segmentPos.y)
                    cornerDistance = min(cornerDistance, distance)
                }
                if cornerDistance > minSegmentDistance {
                    candidate = corner
                    minSegmentDistance = cornerDistance
                }
            }
        }

        return candidate
    }

    private func setupPuzzle() {
        var newSegments: [PuzzleSegment] = []
        var blanks: [Int] = []

        // Generate random curve parameters for dramatic variation
        // Use a safe default size if boardSize is not yet measured
        let effectiveSize = boardSize != .zero ? boardSize : CGSize(width: 350, height: 350)
        generateRandomCurveParameters(in: effectiveSize)

        // Unnumbered head leads the snake (index 0), mirroring the game.
        newSegments.append(PuzzleSegment(
            index: 0,
            expectedNumber: 0,
            isBlank: false,
            currentNumber: nil,
            state: .filled,
            isHead: true
        ))

        // 12 numbered segments (table*1 ... table*12); alternate ones start blank.
        for j in 1...segmentCount {
            let number = j * table
            let isBlank = j % 2 == 1

            newSegments.append(PuzzleSegment(
                index: j,
                expectedNumber: number,
                isBlank: isBlank,
                currentNumber: nil,
                state: isBlank ? .blank : .filled,
                isHead: false
            ))

            if isBlank { blanks.append(number) }
        }

        segments = newSegments
        numberQueue = blanks.shuffled()
        targetedIndex = nil
        errorSegmentIndex = nil
        recomputeCenters()
        
        print("🐍 Puzzle setup complete with \(segments.count) segments")
        print("🐍 Using inherited shape library animation")
    }
    
    /// Nearest blank segment to a point, regardless of threshold (used for hover + diagnostics).
    private func nearestBlankSegment(to point: CGPoint) -> (index: Int, center: CGPoint, distance: CGFloat)? {
        var result: (index: Int, center: CGPoint, distance: CGFloat)? = nil
        for (index, centre) in segmentCenters {
            let segment = segments[index]
            guard segment.isBlank, segment.state == .blank else { continue }
            let distance = hypot(point.x - centre.x, point.y - centre.y)
            if result == nil || distance < result!.distance {
                result = (index, centre, distance)
            }
        }
        return result
    }
    
    /// Highlight the nearest blank segment under the dragged piece (if within range).
    private func updateHover(translation: CGSize) {
        let current = CGPoint(
            x: numberCenter.x + translation.width,
            y: numberCenter.y + translation.height
        )
        dragPoint = current
        
        let nearest = nearestBlankSegment(to: current)
        let newTarget: Int? = (nearest != nil && nearest!.distance < hoverThreshold) ? nearest!.index : nil
        
        targetedIndex = newTarget
    }
    
    /// Handle a release. Returns true if accepted (correct), so the piece is consumed.
    private func handleDrop(translation: CGSize) -> Bool {
        updateHover(translation: translation)
        _ = dragPoint ?? CGPoint(x: numberCenter.x + translation.width,
                           y: numberCenter.y + translation.height)
        let dropIndex = targetedIndex
        
        var accepted = false
        
        if let index = dropIndex, let number = currentNumber,
           segments[index].isBlank, segments[index].state == .blank {
            if segments[index].expectedNumber == number {
                segments[index].state = .correct
                segments[index].currentNumber = number
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    if !numberQueue.isEmpty { numberQueue.removeFirst() }
                }
                accepted = true
                
                // Check if puzzle is complete and start NumberSnake animation
                if isComplete && !isAnimatingHead {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        startSnakeAnimation()
                    }
                }
            } else {
                flashError(at: index)
            }
        }
        
        targetedIndex = nil
        dragPoint = nil
        return accepted
    }
    
    private func flashError(at index: Int) {
        errorSegmentIndex = index
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            if errorSegmentIndex == index {
                errorSegmentIndex = nil
            }
        }
    }
    
    // MARK: - Snake Animation Functions (exact from NumberSnake)
    
    /// Start the snake animation when puzzle is completed
    private func startSnakeAnimation() {
        guard !isAnimatingHead && boardSize != .zero else { return }
        
        // Get current head position as starting point
        let currentHeadPos = segmentCenters[0] ?? CGPoint(x: boardSize.width / 2, y: boardSize.height / 2)
        
        // Reset animation state
        isAnimatingHead = true
        headPosition = currentHeadPos
        recordedPath = [currentHeadPos]
        animationStartTime = Date()
        animationPhase = 0
        segmentPositions = [:]
        exitedSegments = []
        exitCompleteTime = nil
        showingWellDone = false
        snakeOpacity = 1.0
        currentTableItem = 0
        tableItemOpacity = 0.0
        wellDoneOpacity = 1.0
        wellDoneFadeStartTime = nil
        
        // Start manual animation timer (60fps)
        animationTimer?.invalidate()
        animationTimer = Timer.scheduledTimer(withTimeInterval: 0.016, repeats: true) { _ in
            updateHeadAnimation(startPos: currentHeadPos)
        }
    }

    /// Update head animation with manual interpolation
    private func updateHeadAnimation(startPos: CGPoint) {
        guard let startTime = animationStartTime else { return }

        let elapsed = Date().timeIntervalSince(startTime)

        // Phase 1: 10-second perimeter animation
        let perimeterDuration: TimeInterval = 10.0

        if elapsed < perimeterDuration {
            // Perimeter phase
            animationPhase = 0
            let t = CGFloat(elapsed / perimeterDuration)

            // Apply ease-in-out only at start and finish
            let easedT = easeInOut(t)

            // Define perimeter waypoints
            let m: CGFloat = 30
            let w = boardSize.width, h = boardSize.height
            let topLeft = CGPoint(x: m, y: m)
            let bottomLeft = CGPoint(x: m, y: h - m)
            let bottomRight = CGPoint(x: w - m, y: h - m)
            let topRight = CGPoint(x: w - m, y: m)
            let topMiddle = CGPoint(x: w / 2, y: m)
            let bottomMiddle = CGPoint(x: w / 2, y: h - m)

            // 6 equal phases for smooth continuous motion
            let phaseDuration = 1.0 / 6.0
            let phase1End = phaseDuration  // to top-left
            let phase2End = phase1End + phaseDuration  // to bottom-left
            let phase3End = phase2End + phaseDuration  // to bottom-right
            let phase4End = phase3End + phaseDuration  // to top-right
            let phase5End = phase4End + phaseDuration  // to top-middle
            _ = phase5End + phaseDuration  // to bottom-middle

            var newPos: CGPoint
            if easedT < phase1End {
                newPos = interpolate(from: startPos, to: topLeft, t: easedT / phaseDuration)
            } else if easedT < phase2End {
                let phaseElapsed = easedT - phase1End
                newPos = interpolate(from: topLeft, to: bottomLeft, t: phaseElapsed / phaseDuration)
            } else if easedT < phase3End {
                let phaseElapsed = easedT - phase2End
                newPos = interpolate(from: bottomLeft, to: bottomRight, t: phaseElapsed / phaseDuration)
            } else if easedT < phase4End {
                let phaseElapsed = easedT - phase3End
                newPos = interpolate(from: bottomRight, to: topRight, t: phaseElapsed / phaseDuration)
            } else if easedT < phase5End {
                let phaseElapsed = easedT - phase4End
                newPos = interpolate(from: topRight, to: topMiddle, t: phaseElapsed / phaseDuration)
            } else {
                let phaseElapsed = easedT - phase5End
                newPos = interpolate(from: topMiddle, to: bottomMiddle, t: phaseElapsed / phaseDuration)
            }

            // All segments follow the head using railway linkage (normal snake motion)
            let cumulative = RailwayCarriageMove.arcTable(recordedPath)
            let currentPathLength = cumulative.last ?? 0

            for index in segments.indices {
                let segmentArc = max(0, currentPathLength - CGFloat(index) * segmentSpacing)
                segmentPositions[index] = RailwayCarriageMove.sampleAlong(recordedPath, cumulative, segmentArc)
            }

            headPosition = newPos
            recordedPath.append(newPos)
        } else {
            // Perimeter phase complete, transition to exit phase
            if animationPhase == 0 {
                animationPhase = 1
            }

            if animationPhase == 1 {
                // Phase 2: Exit phase - segments move downward following head
                updateExitAnimation(elapsed: elapsed, perimeterDuration: perimeterDuration, startPos: startPos)
            } else if animationPhase == 2 {
                // Phase 3: Fade-out phase - fade snake and well done message
                updateFadeOutAnimation(elapsed: elapsed, perimeterDuration: perimeterDuration)
            } else if animationPhase == 3 {
                // Phase 4: Table display phase - show multiplication table
                updateTableDisplayAnimation(elapsed: elapsed, perimeterDuration: perimeterDuration)
            } else if animationPhase == 4 {
                // Phase 5: Well done fade phase - fade well done message then return to menu
                updateWellDoneFadeAnimation()
            }
        }
    }

    /// Update exit animation - segments move downward following head
    private func updateExitAnimation(elapsed: TimeInterval, perimeterDuration: TimeInterval, startPos: CGPoint) {
        animationPhase = 1

        let w = boardSize.width, h = boardSize.height
        let m: CGFloat = 30
        let bottomMiddle = CGPoint(x: w / 2, y: h - m)

        // Head continues moving downward from bottomMiddle
        let exitElapsed = elapsed - perimeterDuration
        let exitSpeed: CGFloat = 100.0  // pixels per second
        let headY = bottomMiddle.y + CGFloat(exitElapsed) * exitSpeed
        let headPos = CGPoint(x: bottomMiddle.x, y: headY)

        headPosition = headPos
        recordedPath.append(headPos)

        // Update segment positions using railway linkage
        let cumulative = RailwayCarriageMove.arcTable(recordedPath)
        let currentPathLength = cumulative.last ?? 0

        for index in segments.indices {
            let segmentArc = max(0, currentPathLength - CGFloat(index) * segmentSpacing)
            let pos = RailwayCarriageMove.sampleAlong(recordedPath, cumulative, segmentArc)
            segmentPositions[index] = pos

            // Check if segment has exited the board (passed bottom edge)
            // Use very large threshold to handle all screen aspect ratios
            if pos.y > h + 1000 && !exitedSegments.contains(index) {
                exitedSegments.insert(index)
            }
        }

        // Only transition to fade-out phase when ALL segments have exited
        if exitedSegments.count == segments.count && exitCompleteTime == nil {
            exitCompleteTime = Date()
            animationPhase = 2
            showingWellDone = true
        }
    }

    /// Update fade-out animation - fade snake and well done message over 2 seconds
    private func updateFadeOutAnimation(elapsed: TimeInterval, perimeterDuration: TimeInterval) {
        animationPhase = 2

        guard let exitComplete = exitCompleteTime else { return }

        let fadeOutDuration: TimeInterval = 2.0
        let fadeOutElapsed = Date().timeIntervalSince(exitComplete)
        let t = CGFloat(min(fadeOutElapsed / fadeOutDuration, 1.0))

        snakeOpacity = 1.0 - t
        wellDoneOpacity = 1.0 - t

        if fadeOutElapsed >= fadeOutDuration {
            animationPhase = 3
            tableItemOpacity = 0.0
            currentTableItem = 0
        }
    }

    /// Update table display animation - show multiplication table items
    private func updateTableDisplayAnimation(elapsed: TimeInterval, perimeterDuration: TimeInterval) {
        animationPhase = 3

        guard let exitComplete = exitCompleteTime else { return }

        let tableDisplayDuration: TimeInterval = 8.0
        let tableElapsed = Date().timeIntervalSince(exitComplete) - 2.0  // Subtract fade-out duration
        let itemDuration = tableDisplayDuration / 13.0  // 13 items total (0-12)
        let crossFadeDuration = itemDuration * 0.3

        if tableElapsed >= tableDisplayDuration {
            animationPhase = 4
            wellDoneOpacity = 1.0
            wellDoneFadeStartTime = Date()
            return
        }

        // Calculate which item to display
        let itemIndex = Int(tableElapsed / itemDuration)
        let itemElapsed = tableElapsed - TimeInterval(itemIndex) * itemDuration

        if itemIndex < 13 {
            currentTableItem = itemIndex

            // Cross-fade in
            if itemElapsed < crossFadeDuration {
                tableItemOpacity = itemElapsed / crossFadeDuration
            }
            // Stay at full opacity
            else if itemElapsed < itemDuration - crossFadeDuration {
                tableItemOpacity = 1.0
            }
            // Cross-fade out (except for last item)
            else if itemIndex < 12 {
                let fadeOutElapsed = itemElapsed - (itemDuration - crossFadeDuration)
                tableItemOpacity = 1.0 - (fadeOutElapsed / crossFadeDuration)
            }
        }
    }

    /// Update well done fade animation - fade well done message then return to menu
    private func updateWellDoneFadeAnimation() {
        animationPhase = 4

        guard let fadeStart = wellDoneFadeStartTime else { return }

        // Fade well done message over 1 second
        let fadeDuration: TimeInterval = 1.0
        let fadeElapsed = Date().timeIntervalSince(fadeStart)
        let t = CGFloat(min(fadeElapsed / fadeDuration, 1.0))

        wellDoneOpacity = 1.0 - t

        if fadeElapsed >= fadeDuration {
            // Return to main menu
            animationTimer?.invalidate()
            animationTimer = nil
            animationPhase = 5
            resetPuzzle()
            showingTableSelector = true
        }
    }

    /// Interpolate between two points
    private func interpolate(from: CGPoint, to: CGPoint, t: CGFloat) -> CGPoint {
        CGPoint(
            x: from.x + (to.x - from.x) * t,
            y: from.y + (to.y - from.y) * t
        )
    }

    /// EaseInOut interpolation function
    private func easeInOut(_ t: CGFloat) -> CGFloat {
        RailwayCarriageMove.easeInOut(t)
    }

    /// Calculate animated position for a segment during completion animation.
    /// Segments use railway linkage physics - stay at start until pulled by segment in front.
    private func animatedPosition(for index: Int, in size: CGSize) -> CGPoint {
        if isAnimatingHead {
            if index == 0 {
                return headPosition
            } else {
                return segmentPositions[index] ?? curvePosition(index: index, in: size)
            }
        } else {
            return curvePosition(index: index, in: size)
        }
    }
    
    private func resetPuzzle() {
        // Keep segmentCenters: the layout is unchanged, so the GeometryReader
        // preferences won't re-fire - clearing them would break hover after reset.
        setupPuzzle()
    }
}

// MARK: - Supporting Types
struct PuzzleSegment {
    let index: Int
    let expectedNumber: Int
    var isBlank: Bool
    var currentNumber: Int?
    var state: SegmentState
    let isHead: Bool
}

// MARK: - Table Selector View
struct TableSelectorView: View {
    @Binding var selectedTable: Int
    let onConfirm: () -> Void
    
    private let tables = Array(2...12)
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Text("Select Table")
                    .font(.custom("ChalkboardSE-Bold", size: 28))
                    .padding(.top, 20)
                
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 16) {
                    ForEach(tables, id: \.self) { table in
                        Button(action: {
                            selectedTable = table
                        }) {
                            VStack(spacing: 8) {
                                Text("\(table)×")
                                    .font(.custom("ChalkboardSE-Bold", size: 20))
                                
                                Circle()
                                    .fill(selectedTable == table ? Color.green : Color.gray.opacity(0.3))
                                    .frame(width: 12, height: 12)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(selectedTable == table ? Color.green.opacity(0.2) : Color(.secondarySystemBackground))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(selectedTable == table ? Color.green : Color.gray.opacity(0.3), lineWidth: 2)
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
                
                Spacer()
                
                Button("Start Puzzle") {
                    onConfirm()
                }
                .font(.custom("ChalkboardSE-Bold", size: 18))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Color.green)
                .foregroundColor(.white)
                .cornerRadius(12)
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
            .navigationTitle("Snake Puzzle")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
