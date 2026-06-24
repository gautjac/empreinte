import Foundation
import SwiftUI
import Combine

/// Minimal FR-first bilingual helper. The app ships French (Québécois) as the
/// development language; `t(fr, en)` picks based on the user's preferred
/// language, defaulting to French. Mirrors the pattern across the Atelier apps.
@MainActor
final class LocManager: ObservableObject {
    static let shared = LocManager()
    @Published var preferEnglish: Bool

    private init() {
        let prefs = Locale.preferredLanguages.first ?? "fr"
        self.preferEnglish = prefs.hasPrefix("en")
            && UserDefaults.standard.object(forKey: "forceFrench") == nil
    }
}

/// Free function so call sites stay terse.
@MainActor
func t(_ fr: String, _ en: String) -> String {
    LocManager.shared.preferEnglish ? en : fr
}
