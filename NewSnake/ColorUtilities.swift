// MARK: - Color Utilities (Platform-agnostic)
struct ColorComponents {
    let red: Double
    let green: Double
    let blue: Double
    let alpha: Double
    
    init(red: Double, green: Double, blue: Double, alpha: Double = 1.0) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }
}

// MARK: - Table Colors
struct TableColors {
    static func colorComponentsForTable(_ table: Int) -> ColorComponents {
    switch table {
    case 1: return ColorComponents(red: 0.32, green: 0.96, blue: 0.88) // Light Grey
    case 2: return ColorComponents(red: 0.95, green: 1.00, blue: 0.16) // Bright Yellow
    case 3: return ColorComponents(red: 0.80, green: 0.09, blue: 0.58) // Pink
    case 4: return ColorComponents(red: 0.06, green: 0.42, blue: 0.96) // Mid Blue
    case 5: return ColorComponents(red: 0.98, green: 0.76, blue: 0.00) // Yellow
    case 6: return ColorComponents(red: 0.46, green: 0.70, blue: 0.30) // Green
    case 7: return ColorComponents(red: 1.00, green: 0.22, blue: 0.22) // Rust
    case 8: return ColorComponents(red: 0.40, green: 0.44, blue: 0.47) // Mid Blue Grey
    case 9: return ColorComponents(red: 1.00, green: 0.53, blue: 0.00) // Brown
    case 10: return ColorComponents(red: 0.65, green: 0.05, blue: 0.05) // Burgundy
    case 11: return ColorComponents(red: 0.58, green: 0.32, blue: 0.08) // Pale Brown
    case 12: return ColorComponents(red: 0.05, green: 0.05, blue: 0.53) // Navy Blue
    default: return ColorComponents(red: 0, green: 1, blue: 0)
    }
}
}
