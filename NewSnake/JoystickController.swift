import Foundation
import Combine
import SwiftUI

class JoystickController: ObservableObject {
    @Published var movementVector: CGVector = .zero
    @Published var isActive: Bool = false
    @Published var joystickPosition: CGPoint = CGPoint(x: 60, y: 60)

    private let maxDistance: CGFloat = 40

    func handleDrag(_ location: CGPoint, in bounds: CGRect) {
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        let deltaX = location.x - center.x
        let deltaY = location.y - center.y
        let distance = sqrt(deltaX * deltaX + deltaY * deltaY)
        isActive = true

        if distance <= maxDistance {
            joystickPosition = location
        } else {
            let angle = atan2(deltaY, deltaX)
            joystickPosition = CGPoint(
                x: center.x + cos(angle) * maxDistance,
                y: center.y + sin(angle) * maxDistance
            )
        }

        let normalizedX = deltaX / maxDistance
        let normalizedY = deltaY / maxDistance
        let magnitude = sqrt(normalizedX * normalizedX + normalizedY * normalizedY)
        let clampedMagnitude = min(magnitude, 1.0)
        let maxSpeed: CGFloat = 0.4

        if magnitude > 0 {
            movementVector = CGVector(
                dx: (normalizedX / magnitude) * clampedMagnitude * maxSpeed,
                dy: (normalizedY / magnitude) * clampedMagnitude * maxSpeed
            )
        } else {
            movementVector = .zero
        }
    }

    func endTouch() {
        movementVector = .zero
        isActive = false
        joystickPosition = CGPoint(x: 60, y: 60)
    }
}
