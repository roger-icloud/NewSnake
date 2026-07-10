import SwiftUI
import Combine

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
    @State private var numberCenter: CGPoint = .zero          // resting centre of the current piece (board-local)
    @State private var targetedIndex: Int? = nil             // segment currently hovered
    @State private var errorSegmentIndex: Int? = nil         // segment flashing red after a wrong drop
    @State private var magnifyingRingOpacity: Double = 0
    @State private var completionMessageOpacity: Double = 0
    @State private var previousMagnifyingState: MagnifyingState = .none
    @StateObject private var controller = SnakeAnimationController()
    private let timer = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()
    
    private let puzzleSpace = "puzzleSpace"
    private let segmentSize: CGFloat = 48          // game ball size
    private let headDiameter: CGFloat = 41         // game snake head diameter (snakeRadius * 2)
    private let hoverThreshold: CGFloat = 34       // catch radius; < spacing so neighbours don't grab
    
    /// Magnifying glass ring shown during completion.
    private var magnifyingRing: some View {
        Circle()
            .stroke(Color.yellow, lineWidth: 4)
            .frame(width: 120, height: 120)
            .position(controller.magnifyingPoint)
            .opacity(magnifyingRingOpacity)
            .animation(.easeInOut(duration: 0.5), value: magnifyingRingOpacity)
    }
    
    /// Completion message shown in the centre of the board.
    private var completionMessage: some View {
        Text("Puzzle completed\nWell Done!")
            .font(.system(size: 28, weight: .bold))
            .multilineTextAlignment(.center)
            .foregroundColor(.primary)
            .padding(.horizontal, 20)
            .opacity(completionMessageOpacity)
            .animation(.easeInOut(duration: 0.5), value: completionMessageOpacity)
            .position(controller.magnifyingPoint)
    }
    
    /// A helper segment view rendered at double size under the magnifying lens.
    private func magnifiedSegmentView(for index: Int) -> some View {
        let segment = segments[index]
        if segment.isHead {
            return AnyView(
                SnakeHeadView(color: snakeColor, diameter: headDiameter, tableNumber: table, magnifyScale: controller.magnifyScale(forSegmentIndex: index))
                    .scaleEffect(2)
            )
        } else {
            return AnyView(
                SnakeSegmentView(
                    number: segment.currentNumber ?? segment.expectedNumber,
                    table: table,
                    isBlank: segment.isBlank,
                    state: segment.state,
                    isHovered: false,
                    isError: errorSegmentIndex == index,
                    size: segmentSize,
                    magnifyScale: controller.magnifyScale(forSegmentIndex: index)
                )
                .scaleEffect(2)
            )
        }
    }
    
    /// The segment currently under the magnifying glass, drawn on top with a masking disc.
    private var magnifyingLens: some View {
        let index = controller.magnifyingIndex
        guard controller.magnifyingState != .none, segments.indices.contains(index) else {
            return AnyView(EmptyView())
        }
        return AnyView(
            ZStack(alignment: .center) {
                Circle()
                    .fill(Color(.secondarySystemBackground))
                    .frame(width: 220, height: 220)
                
                // Current segment under the lens (fades during the final fade-out).
                magnifiedSegmentView(for: index)
                    .opacity(controller.fadeOpacity)
                
                // Next segment sliding over the current one during a cover transition.
                if let coverIndex = controller.magnifyingCoverIndex, segments.indices.contains(coverIndex) {
                    magnifiedSegmentView(for: coverIndex)
                        .offset(controller.coverOffset)
                }
            }
            .position(controller.magnifyingPoint)
        )
    }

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
                                        SnakeHeadView(color: snakeColor, diameter: headDiameter, tableNumber: table, magnifyScale: controller.magnifyScale(forSegmentIndex: index))
                                    } else {
                                        SnakeSegmentView(
                                            number: segment.currentNumber ?? segment.expectedNumber,
                                            table: table,
                                            isBlank: segment.isBlank,
                                            state: segment.state,
                                            isHovered: targetedIndex == index,
                                            isError: errorSegmentIndex == index,
                                            size: segmentSize,
                                            magnifyScale: controller.magnifyScale(forSegmentIndex: index)
                                        )
                                    }
                                }
                                .position(controller.position(forSegmentIndex: index))
                                .opacity((index < controller.magnifyingIndex || (index == controller.magnifyingIndex && controller.magnifyingState != .none) || (controller.magnifyingCoverIndex.map { $0 == index } ?? false)) ? 0 : 1)
                                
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
                                .position(spawnPosition(in: boardGeoSize))
                            }

                            // Magnifying lens during completion animation
                            if controller.magnifyingState != .none {
                                magnifyingLens
                            }

                            // Magnifying ring during completion animation
                            magnifyingRing

                            // Completion message shown after the snake disappears
                            completionMessage

                                                    }
                        .coordinateSpace(name: puzzleSpace)
                        .frame(width: boardLength, height: boardLength)
                        .onAppear {
                            boardSize = boardGeoSize
                            if segments.isEmpty && !showingTableSelector {
                                setupPuzzle()
                            }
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
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 8)

                            // Table indicator with change button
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
                                        SnakeHeadView(color: snakeColor, diameter: headDiameter, tableNumber: table, magnifyScale: controller.magnifyScale(forSegmentIndex: index))
                                    } else {
                                        SnakeSegmentView(
                                            number: segment.currentNumber ?? segment.expectedNumber,
                                            table: table,
                                            isBlank: segment.isBlank,
                                            state: segment.state,
                                            isHovered: targetedIndex == index,
                                            isError: errorSegmentIndex == index,
                                            size: segmentSize,
                                            magnifyScale: controller.magnifyScale(forSegmentIndex: index)
                                        )
                                    }
                                }
                                .position(controller.position(forSegmentIndex: index))
                                .opacity((index < controller.magnifyingIndex || (index == controller.magnifyingIndex && controller.magnifyingState != .none) || (controller.magnifyingCoverIndex.map { $0 == index } ?? false)) ? 0 : 1)
                                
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
                                .position(spawnPosition(in: boardGeoSize))
                            }

                            // Magnifying lens during completion animation
                            if controller.magnifyingState != .none {
                                magnifyingLens
                            }

                            // Magnifying ring during completion animation
                            magnifyingRing

                            // Completion message shown after the snake disappears
                            completionMessage

                        }
                        .coordinateSpace(name: puzzleSpace)   // board-local == drag space == centre space
                        .frame(width: boardLength, height: boardLength)
                        .onAppear {
                            boardSize = boardGeoSize
                            if segments.isEmpty && !showingTableSelector {
                                setupPuzzle()
                            }
                        }
                    .padding(.horizontal, 12)

                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .onAppear {
                // Use initialTable if provided, otherwise show selector.
                // The board's onAppear will handle setup once the board size is known.
                if let initialTable = initialTable {
                    table = initialTable
                    showingTableSelector = false
                }
            }
            .sheet(isPresented: $showingTableSelector) {
                TableSelectorView(selectedTable: $table, onConfirm: {
                    showingTableSelector = false
                    resetPuzzle()
                })
            }
            .onReceive(timer) { _ in
                if controller.isReplaying {
                    controller.updateReplay()
                }
            }
            .onChange(of: controller.magnifyingState) { newState in
                if previousMagnifyingState == .fading, newState == .none {
                    runCelebrationSequence()
                }
                previousMagnifyingState = newState
            }
        }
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

    /// Spawn point for the loose number, in board-local coordinates.
    /// Ensures spawn position is at least 100pt away from all snake segments.
    private func spawnPosition(in size: CGSize) -> CGPoint {
        let minDistance: CGFloat = 100

        // Try top-right corner first
        var candidate = CGPoint(x: size.width - 70, y: 70)

        // Check distance from all snake segments
        var minSegmentDistance: CGFloat = .infinity
        for index in segments.indices {
            let segmentPos = controller.position(forSegmentIndex: index)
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
                    let segmentPos = controller.position(forSegmentIndex: index)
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

    /// A clockwise tour around the board edges, starting from the corner nearest to the snake head.
    private func perimeterTourPath(startingFrom head: CGPoint, in size: CGSize) -> [CGPoint] {
        let margin: CGFloat = 30
        let w = size.width
        let h = size.height
        let corners: [CGPoint] = [
            CGPoint(x: margin, y: margin),
            CGPoint(x: w - margin, y: margin),
            CGPoint(x: w - margin, y: h - margin),
            CGPoint(x: margin, y: h - margin)
        ]

        var nearestIndex = 0
        var nearestDistance = CGFloat.infinity
        for (i, corner) in corners.enumerated() {
            let d = hypot(corner.x - head.x, corner.y - head.y)
            if d < nearestDistance {
                nearestDistance = d
                nearestIndex = i
            }
        }

        var points: [CGPoint] = []
        for i in 0..<4 {
            points.append(corners[(nearestIndex + i) % 4])
        }
        // Bring the head back to the top edge before the magnifying point (centre).
        points.append(CGPoint(x: w / 2, y: margin))
        return points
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

        // Configure the physics controller with the static puzzle layout.
        let magnifyingPoint = CGPoint(x: effectiveSize.width / 2, y: effectiveSize.height / 2)
        let head = snakePath.first ?? .zero
        let dx = magnifyingPoint.x - head.x
        let dy = magnifyingPoint.y - head.y
        let length = hypot(dx, dy)
        let unitX = length > 0 ? dx / length : 1.0
        let unitY = length > 0 ? dy / length : 0.0
        let exitDistance = max(effectiveSize.width, effectiveSize.height) * 1.5
        let exitPoint = CGPoint(
            x: magnifyingPoint.x + unitX * exitDistance,
            y: magnifyingPoint.y + unitY * exitDistance
        )
        let tour = perimeterTourPath(startingFrom: head, in: effectiveSize)
        let completionPath = [head] + tour + [magnifyingPoint, exitPoint]
        controller.configurePuzzle(
            boardSize: effectiveSize,
            snakePath: snakePath,
            magnifyingPoint: magnifyingPoint,
            recordedPath: completionPath
        )

        numberCenter = spawnPosition(in: effectiveSize)
    }
    
    /// Nearest blank segment to a point, regardless of threshold (used for hover + diagnostics).
    private func nearestBlankSegment(to point: CGPoint) -> (index: Int, center: CGPoint, distance: CGFloat)? {
        var result: (index: Int, center: CGPoint, distance: CGFloat)? = nil
        for index in segments.indices {
            let segment = segments[index]
            guard segment.isBlank, segment.state == .blank else { continue }
            let centre = controller.position(forSegmentIndex: index)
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
        
        let nearest = nearestBlankSegment(to: current)
        let newTarget: Int? = (nearest != nil && nearest!.distance < hoverThreshold) ? nearest!.index : nil
        
        targetedIndex = newTarget
    }
    
    /// Handle a release. Returns true if accepted (correct), so the piece is consumed.
    private func handleDrop(translation: CGSize) -> Bool {
        updateHover(translation: translation)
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
                
                // Check if puzzle is complete and start the completion animation
                if isComplete && !controller.isReplaying {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        startSnakeAnimation()
                    }
                }
            } else {
                flashError(at: index)
            }
        }
        
        targetedIndex = nil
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
    
    // MARK: - Celebration
    
    /// Start the completion animation: the snake wakes up and moves off.
    private func startSnakeAnimation() {
        guard !controller.isReplaying else { return }
        magnifyingRingOpacity = 1
        completionMessageOpacity = 0
        previousMagnifyingState = .none
        controller.startCompletion()
    }
    
    /// Run the end-of-celebration sequence: ring fades out, text fades in, then text fades out.
    private func runCelebrationSequence() {
        withAnimation(.easeInOut(duration: 0.5)) {
            magnifyingRingOpacity = 0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            withAnimation(.easeInOut(duration: 0.5)) {
                completionMessageOpacity = 1
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            withAnimation(.easeInOut(duration: 1.0)) {
                completionMessageOpacity = 0
            }
        }
    }
    
    private func resetPuzzle() {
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
        }   }
}
