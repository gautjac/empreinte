import Foundation

/// User-facing relocalization state for a space, surfaced as a calm status line.
enum RelocalizationStatus: Equatable {
    case fresh            // brand-new space, no saved map
    case loadingMap       // reading the world map off disk
    case searching        // map loaded, ARKit looking for your landmarks
    case relocalized      // found it — measurements are back in place
    case limited(String)  // tracking limited (reason)
    case unavailable      // AR not supported on this device/simulator

    @MainActor
    var title: String {
        switch self {
        case .fresh: return t("Nouvel espace", "New space")
        case .loadingMap: return t("Chargement de la carte…", "Loading the map…")
        case .searching: return t("Cherche tes repères…", "Looking for your landmarks…")
        case .relocalized: return t("Retrouvé!", "Found it!")
        case .limited(let why): return why
        case .unavailable: return t("AR indisponible", "AR unavailable")
        }
    }

    var isWorking: Bool {
        switch self {
        case .loadingMap, .searching: return true
        default: return false
        }
    }
}
