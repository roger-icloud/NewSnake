import SwiftUI

enum SegmentState {
    case blank
    case filled
    case correct
}

// MARK: - Railway Carriage Movement for Snake Animation
struct RailwayCarriageMove {
    static func easeInOut(_ t: CGFloat) -> CGFloat {
        let t = max(0, min(1, t))
        return t * t * (3.0 - 2.0 * t)
    }
    
    static func arcTable(_ pts: [CGPoint]) -> [CGFloat] {
        var c: [CGFloat] = [0]
        c.reserveCapacity(pts.count)
        var t: CGFloat = 0
        guard pts.count > 1 else { return c }
        for i in 1..<pts.count {
            t += hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y)
            c.append(t)
        }
        return c
    }
    
    static func sampleAlong(_ pts: [CGPoint], _ cumul: [CGFloat], _ arc: CGFloat) -> CGPoint {
        guard pts.count > 1 else { return pts.first ?? .zero }
        let a = min(max(arc, 0), cumul.last ?? 0)
        for i in 1..<pts.count where cumul[i] >= a {
            let segLen = cumul[i] - cumul[i - 1]
            let r = segLen == 0 ? 0 : (a - cumul[i - 1]) / segLen
            return CGPoint(x: pts[i - 1].x + (pts[i].x - pts[i - 1].x) * r,
                           y: pts[i - 1].y + (pts[i].y - pts[i - 1].y) * r)
        }
        return pts.last ?? .zero
    }
}

// MARK: - Snake Shape Generator
struct SnakeShapeGenerator {
    func generateRandomShape(in size: CGSize) -> [CGPoint] {
        // For now, return a predefined shape from the library
        // This can be enhanced later with true random generation
        let shapes = [
            generateCurvedShape(in: size),
            generateDiagonalShape(in: size),
            generateSShape(in: size),
            generateCShape(in: size)
        ]
        return shapes.randomElement() ?? generateCurvedShape(in: size)
    }
    
    private func generateCurvedShape(in size: CGSize) -> [CGPoint] {
        let margin: CGFloat = 60
        let width = size.width - 2 * margin
        let height = size.height - 2 * margin
        
        return [
            CGPoint(x: margin + 0.0873 * width, y: margin + 0.0873 * height),
            CGPoint(x: margin + 0.1936 * width, y: margin + 0.0927 * height),
            CGPoint(x: margin + 0.2745 * width, y: margin + 0.1500 * height),
            CGPoint(x: margin + 0.3273 * width, y: margin + 0.2373 * height),
            CGPoint(x: margin + 0.2818 * width, y: margin + 0.3209 * height),
            CGPoint(x: margin + 0.2473 * width, y: margin + 0.4191 * height),
            CGPoint(x: margin + 0.2982 * width, y: margin + 0.5118 * height),
            CGPoint(x: margin + 0.3791 * width, y: margin + 0.5664 * height),
            CGPoint(x: margin + 0.4700 * width, y: margin + 0.5945 * height),
            CGPoint(x: margin + 0.5536 * width, y: margin + 0.5545 * height),
            CGPoint(x: margin + 0.6336 * width, y: margin + 0.6118 * height),
            CGPoint(x: margin + 0.6718 * width, y: margin + 0.7045 * height),
            CGPoint(x: margin + 0.7655 * width, y: margin + 0.7336 * height)
        ]
    }
    
    private func generateDiagonalShape(in size: CGSize) -> [CGPoint] {
        let margin: CGFloat = 60
        let width = size.width - 2 * margin
        let height = size.height - 2 * margin
        
        return [
            CGPoint(x: margin + 0.0873 * width, y: margin + 0.0873 * height),
            CGPoint(x: margin + 0.1561 * width, y: margin + 0.1561 * height),
            CGPoint(x: margin + 0.2248 * width, y: margin + 0.2248 * height),
            CGPoint(x: margin + 0.2936 * width, y: margin + 0.2936 * height),
            CGPoint(x: margin + 0.3624 * width, y: margin + 0.3624 * height),
            CGPoint(x: margin + 0.4312 * width, y: margin + 0.4312 * height),
            CGPoint(x: margin + 0.5000 * width, y: margin + 0.5000 * height),
            CGPoint(x: margin + 0.5688 * width, y: margin + 0.5688 * height),
            CGPoint(x: margin + 0.6376 * width, y: margin + 0.6376 * height),
            CGPoint(x: margin + 0.7064 * width, y: margin + 0.7064 * height),
            CGPoint(x: margin + 0.7752 * width, y: margin + 0.7752 * height),
            CGPoint(x: margin + 0.8439 * width, y: margin + 0.8439 * height),
            CGPoint(x: margin + 0.9127 * width, y: margin + 0.9127 * height)
        ]
    }
    
    private func generateSShape(in size: CGSize) -> [CGPoint] {
        let margin: CGFloat = 60
        let width = size.width - 2 * margin
        let height = size.height - 2 * margin
        
        return [
            CGPoint(x: margin + 0.4918 * width, y: margin + 0.3191 * height),
            CGPoint(x: margin + 0.5782 * width, y: margin + 0.3582 * height),
            CGPoint(x: margin + 0.6618 * width, y: margin + 0.3927 * height),
            CGPoint(x: margin + 0.7455 * width, y: margin + 0.4491 * height),
            CGPoint(x: margin + 0.7582 * width, y: margin + 0.5491 * height),
            CGPoint(x: margin + 0.6909 * width, y: margin + 0.6291 * height),
            CGPoint(x: margin + 0.6100 * width, y: margin + 0.6982 * height),
            CGPoint(x: margin + 0.5291 * width, y: margin + 0.7564 * height),
            CGPoint(x: margin + 0.5227 * width, y: margin + 0.8536 * height),
            CGPoint(x: margin + 0.6009 * width, y: margin + 0.9191 * height),
            CGPoint(x: margin + 0.7045 * width, y: margin + 0.9309 * height),
            CGPoint(x: margin + 0.8082 * width, y: margin + 0.9000 * height),
            CGPoint(x: margin + 0.8991 * width, y: margin + 0.8573 * height)
        ]
    }
    
    private func generateCShape(in size: CGSize) -> [CGPoint] {
        let margin: CGFloat = 60
        let width = size.width - 2 * margin
        let height = size.height - 2 * margin
        
        return [
            CGPoint(x: margin + 0.1509 * width, y: margin + 0.4482 * height),
            CGPoint(x: margin + 0.1709 * width, y: margin + 0.3491 * height),
            CGPoint(x: margin + 0.2209 * width, y: margin + 0.2564 * height),
            CGPoint(x: margin + 0.3191 * width, y: margin + 0.2518 * height),
            CGPoint(x: margin + 0.4082 * width, y: margin + 0.3064 * height),
            CGPoint(x: margin + 0.4509 * width, y: margin + 0.3982 * height),
            CGPoint(x: margin + 0.4591 * width, y: margin + 0.5045 * height),
            CGPoint(x: margin + 0.5045 * width, y: margin + 0.5900 * height),
            CGPoint(x: margin + 0.5927 * width, y: margin + 0.6427 * height),
            CGPoint(x: margin + 0.6864 * width, y: margin + 0.6682 * height),
            CGPoint(x: margin + 0.7809 * width, y: margin + 0.6791 * height),
            CGPoint(x: margin + 0.8500 * width, y: margin + 0.6018 * height),
            CGPoint(x: margin + 0.8882 * width, y: margin + 0.5064 * height)
        ]
    }
}

