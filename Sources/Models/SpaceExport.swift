import Foundation

/// Renders a space's measurements to shareable Markdown / plain text. Pure and
/// deterministic so it can be unit-tested without any AR or UI dependency.
enum SpaceExport {

    static func markdown(for space: Space) -> String {
        var out = "# \(space.name)\n\n"

        let df = DateFormatter()
        df.locale = Locale(identifier: "fr_CA")
        df.dateStyle = .long
        df.timeStyle = .short
        out += "_Empreinte — relevé exporté le \(df.string(from: Date()))_\n\n"

        if space.measurements.isEmpty {
            out += "_Aucune mesure._\n"
            return out
        }

        out += "| # | Repère | Mesure (métrique) | Mesure (impérial) |\n"
        out += "|---|--------|-------------------|-------------------|\n"
        for (i, m) in space.measurements.enumerated() {
            let name = m.label.isEmpty ? "Mesure \(i + 1)" : m.label
            let metric = DistanceFormatter.string(metres: m.distanceMetres, unit: .metric)
            let imperial = DistanceFormatter.string(metres: m.distanceMetres, unit: .imperial)
            out += "| \(i + 1) | \(name) | \(metric) | \(imperial) |\n"
        }

        out += "\n**\(space.measurements.count) mesure(s).**\n"
        return out
    }

    static func plainText(for space: Space) -> String {
        var out = "\(space.name)\n"
        out += String(repeating: "=", count: max(3, space.name.count)) + "\n\n"
        if space.measurements.isEmpty {
            out += "Aucune mesure.\n"
            return out
        }
        for (i, m) in space.measurements.enumerated() {
            let name = m.label.isEmpty ? "Mesure \(i + 1)" : m.label
            out += "• \(name): \(DistanceFormatter.dual(metres: m.distanceMetres))\n"
        }
        out += "\n\(space.measurements.count) mesure(s).\n"
        return out
    }
}
