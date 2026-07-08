import CoreGraphics
import Combine
import CoreMotion
import Foundation

@MainActor
final class MotionController: ObservableObject {
    @Published private(set) var tilt = CGVector.zero
    @Published private(set) var isMotionAvailable = false

    private let motionManager = CMMotionManager()
    private let updateInterval = 1.0 / 60.0
    private let smoothing: CGFloat = 0.18
    private let deadZone: CGFloat = 0.03
    private let sensitivity: CGFloat = 1.35

    func start() {
        guard motionManager.isDeviceMotionAvailable else { isMotionAvailable = false; return }
        isMotionAvailable = true
        motionManager.deviceMotionUpdateInterval = updateInterval
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, error in
            guard let self, let motion, error == nil else { return }
            Task { @MainActor in self.handle(motion: motion) }
        }
    }

    func stop() { motionManager.stopDeviceMotionUpdates() }

    private func handle(motion: CMDeviceMotion) {
        let gravity = motion.gravity
        let rawX = applyDeadZone(CGFloat(gravity.x)) * sensitivity
        let rawY = applyDeadZone(CGFloat(-gravity.y)) * sensitivity
        let target = CGVector(dx: clamp(rawX), dy: clamp(rawY))
        tilt = CGVector(
            dx: tilt.dx + (target.dx - tilt.dx) * smoothing,
            dy: tilt.dy + (target.dy - tilt.dy) * smoothing
        )
    }

    private func applyDeadZone(_ value: CGFloat) -> CGFloat { abs(value) < deadZone ? 0 : value }
    private func clamp(_ value: CGFloat) -> CGFloat { min(max(value, -1), 1) }
}
