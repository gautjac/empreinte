import Foundation

/// Measurement display units. The model always stores metres; units only affect
/// presentation, so toggling never mutates stored data.
enum MeasureUnit: String, Codable, CaseIterable, Identifiable {
    case metric   // centimetres / metres
    case imperial // inches / feet-inches

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .metric: return "cm"
        case .imperial: return "in"
        }
    }
}

/// Pure formatting of a metre distance into a human string for a given unit.
/// Kept free of UI so it is unit-testable on the simulator without an AR session.
enum DistanceFormatter {

    /// Primary readout, e.g. "184 cm" or "6′ 0″".
    static func string(metres m: Double, unit: MeasureUnit) -> String {
        switch unit {
        case .metric:
            let cm = m * 100.0
            if cm >= 100 {
                // metres with two decimals once we cross a metre
                return String(format: "%.2f m", m)
            } else {
                return String(format: "%.1f cm", cm)
            }
        case .imperial:
            let totalInches = m * 39.3700787
            // Round to 0.1″ first, then split — otherwise float error can leave
            // a residue like 5′ 12.0″ instead of rolling over to 6′ 0.0″.
            let rounded = (totalInches * 10).rounded() / 10
            var feet = Int(rounded / 12.0)
            var inches = rounded - Double(feet) * 12.0
            if inches >= 11.95 { feet += 1; inches = 0 }   // guard the rollover edge
            if feet > 0 {
                return String(format: "%d′ %.1f″", feet, inches)
            } else {
                return String(format: "%.1f″", inches)
            }
        }
    }

    /// Compact secondary readout used on the floating AR label, e.g. "184 cm".
    static func compact(metres m: Double, unit: MeasureUnit) -> String {
        switch unit {
        case .metric:
            let cm = m * 100.0
            return cm >= 100
                ? String(format: "%.2f m", m)
                : String(format: "%.0f cm", cm)
        case .imperial:
            let totalInches = (m * 39.3700787).rounded()
            var feet = Int(totalInches / 12.0)
            var inches = Int(totalInches) - feet * 12
            if inches >= 12 { feet += 1; inches = 0 }
            return feet > 0 ? "\(feet)′ \(inches)″" : "\(inches)″"
        }
    }

    /// Both systems, for exports — e.g. "184.0 cm  ·  6′ 0.4″".
    static func dual(metres m: Double) -> String {
        "\(string(metres: m, unit: .metric))  ·  \(string(metres: m, unit: .imperial))"
    }
}
