import SwiftUI

/// Reusable blueprint UI atoms.

/// A primary action pill in the cyan blueprint accent.
struct BlueprintButton: View {
    let title: String
    var systemImage: String? = nil
    var filled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let s = systemImage { Image(systemName: s) }
                Text(title).font(Theme.header(16))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .foregroundStyle(filled ? Theme.ink : Theme.cyan)
            .background(
                RoundedRectangle(cornerRadius: Theme.corner)
                    .fill(filled ? Theme.cyan : Color.clear)
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.corner)
                            .strokeBorder(Theme.cyan.opacity(filled ? 0 : 0.7), lineWidth: 1.5)
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

/// A card surface with a faint hairline border — the blueprint sheet motif.
struct SheetCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: Theme.corner)
                    .fill(Theme.panel)
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.corner)
                            .strokeBorder(Theme.hairline, lineWidth: 1)
                    )
            )
    }
}

/// Section eyebrow label in the surveyor register.
struct Eyebrow: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(Theme.mono(11, weight: .semibold))
            .tracking(2)
            .foregroundStyle(Theme.textDim)
    }
}

extension Date {
    /// "il y a 3 jours" style relative string, FR-aware.
    @MainActor func relative() -> String {
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: LocManager.shared.preferEnglish ? "en" : "fr_CA")
        f.unitsStyle = .full
        return f.localizedString(for: self, relativeTo: Date())
    }
}
