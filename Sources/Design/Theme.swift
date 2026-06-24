import SwiftUI

/// Empreinte's visual language: a surveyor's blueprint at night. A near-black
/// ink base, cyan/indigo line work, a crisp monospace for every number, fine
/// grid motifs. Calm, precise, technical-but-beautiful.
enum Theme {
    // Ink — the dark base, like deep blueprint paper.
    static let ink = Color(red: 0.043, green: 0.055, blue: 0.078)         // #0B0E14
    static let inkRaised = Color(red: 0.071, green: 0.090, blue: 0.122)   // #12171F
    static let panel = Color(red: 0.094, green: 0.118, blue: 0.157)       // #181E28
    static let hairline = Color(red: 0.18, green: 0.24, blue: 0.32)

    // Blueprint line work.
    static let cyan = Color(red: 0.243, green: 0.835, blue: 0.953)        // #3ED5F3
    static let cyanDim = Color(red: 0.18, green: 0.55, blue: 0.66)
    static let indigo = Color(red: 0.451, green: 0.498, blue: 0.984)      // #737FFB
    static let indigoDim = Color(red: 0.30, green: 0.34, blue: 0.66)

    // Type / ink on paper.
    static let chalk = Color(red: 0.925, green: 0.953, blue: 0.984)       // #ECF3FB
    static let chalkDim = Color(red: 0.66, green: 0.72, blue: 0.80)
    static let textDim = Color(red: 0.44, green: 0.51, blue: 0.60)

    // Status.
    static let ok = Color(red: 0.36, green: 0.85, blue: 0.62)
    static let searching = Color(red: 0.98, green: 0.78, blue: 0.36)
    static let warning = Color(red: 0.96, green: 0.42, blue: 0.42)

    // Type ramp — clean grotesque headers, monospace for all numerics.
    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: .default)
    }
    static func header(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold, design: .default)
    }
    static func mono(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    static let corner: CGFloat = 14
}

/// A fine blueprint grid drawn behind content. Respects reduced-transparency by
/// staying extremely subtle; purely decorative.
struct BlueprintGrid: View {
    var spacing: CGFloat = 26
    var color: Color = Theme.cyan.opacity(0.06)

    var body: some View {
        Canvas { ctx, size in
            var path = Path()
            var x: CGFloat = 0
            while x <= size.width {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
                x += spacing
            }
            var y: CGFloat = 0
            while y <= size.height {
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
                y += spacing
            }
            ctx.stroke(path, with: .color(color), lineWidth: 0.5)
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }
}

/// Standard app background: ink wash + faint grid.
struct InkBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Theme.inkRaised, Theme.ink],
                startPoint: .top, endPoint: .bottom)
            BlueprintGrid()
        }
        .ignoresSafeArea()
    }
}
