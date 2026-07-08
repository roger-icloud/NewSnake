import Foundation
import Combine
import SwiftUI
import UIKit

class KeyboardController: ObservableObject {
    @Published var movementVector: CGVector = .zero
    @Published var isActive: Bool = false
    private var activeKeys: Set<String> = []
    private let movementSpeed: CGFloat = 0.3

    func handleKeyPress(_ key: String) { activeKeys.insert(key); updateMovementVector() }
    func handleKeyRelease(_ key: String) { activeKeys.remove(key); updateMovementVector() }

    private func updateMovementVector() {
        var dx: CGFloat = 0, dy: CGFloat = 0
        if activeKeys.contains("↑") || activeKeys.contains("w") || activeKeys.contains("W") { dy -= movementSpeed }
        if activeKeys.contains("↓") || activeKeys.contains("s") || activeKeys.contains("S") { dy += movementSpeed }
        if activeKeys.contains("←") || activeKeys.contains("a") || activeKeys.contains("A") { dx -= movementSpeed }
        if activeKeys.contains("→") || activeKeys.contains("d") || activeKeys.contains("D") { dx += movementSpeed }
        movementVector = CGVector(dx: dx, dy: dy)
        isActive = !activeKeys.isEmpty
    }

    func reset() { activeKeys.removeAll(); movementVector = .zero; isActive = false }
}
