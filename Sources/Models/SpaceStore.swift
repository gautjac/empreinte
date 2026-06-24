import Foundation
import Combine

/// On-device store for spaces. Metadata lives in a single JSON index; each
/// space's captured `ARWorldMap` is archived to its own binary file keyed by the
/// space id. Everything is local — nothing leaves the device.
///
/// The world-map read/write is split out behind `worldMapURL(for:)` so the AR
/// layer can own the ARKit-specific (un)archiving while this store stays pure
/// and unit-testable.
@MainActor
final class SpaceStore: ObservableObject {
    /// The app-wide live store. Assigned once at launch so the AR controller —
    /// created inside a `UIViewRepresentable` init where the environment isn't
    /// yet available — can reach the same persistence the UI uses.
    static private(set) var shared: SpaceStore!

    @Published private(set) var spaces: [Space] = []

    private let indexURL: URL
    private let mapsDir: URL

    /// Designated init lets tests point at a scratch directory.
    init(rootDirectory: URL? = nil) {
        let base = rootDirectory ?? Self.defaultRoot()
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        self.indexURL = base.appendingPathComponent("spaces.json")
        self.mapsDir = base.appendingPathComponent("worldmaps", isDirectory: true)
        try? FileManager.default.createDirectory(at: mapsDir, withIntermediateDirectories: true)
        load()
        // First store built at launch becomes the app-wide shared instance.
        if SpaceStore.shared == nil { SpaceStore.shared = self }
    }

    private static func defaultRoot() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("Empreinte", isDirectory: true)
    }

    // MARK: - Persistence

    private func load() {
        guard let data = try? Data(contentsOf: indexURL) else { spaces = []; return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        spaces = (try? decoder.decode([Space].self, from: data)) ?? []
        spaces.sort { $0.lastVisited > $1.lastVisited }
    }

    private func persist() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(spaces) {
            try? data.write(to: indexURL, options: .atomic)
        }
    }

    // MARK: - Space CRUD

    @discardableResult
    func createSpace(named name: String) -> Space {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let space = Space(name: trimmed.isEmpty ? "Sans nom" : trimmed)
        spaces.insert(space, at: 0)
        persist()
        return space
    }

    func space(id: UUID) -> Space? {
        spaces.first { $0.id == id }
    }

    func rename(_ id: UUID, to name: String) {
        guard let i = spaces.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        spaces[i].name = trimmed.isEmpty ? spaces[i].name : trimmed
        persist()
    }

    func touch(_ id: UUID) {
        guard let i = spaces.firstIndex(where: { $0.id == id }) else { return }
        spaces[i].lastVisited = Date()
        spaces.sort { $0.lastVisited > $1.lastVisited }
        persist()
    }

    func deleteSpace(_ id: UUID) {
        spaces.removeAll { $0.id == id }
        try? FileManager.default.removeItem(at: worldMapURL(for: id))
        persist()
    }

    /// Replaces the full measurement set for a space (called when the AR editor
    /// commits) and bumps the visited timestamp.
    func updateMeasurements(_ measurements: [Measurement], for id: UUID, hasWorldMap: Bool) {
        guard let i = spaces.firstIndex(where: { $0.id == id }) else { return }
        spaces[i].measurements = measurements
        spaces[i].hasWorldMap = hasWorldMap
        spaces[i].lastVisited = Date()
        spaces.sort { $0.lastVisited > $1.lastVisited }
        persist()
    }

    // MARK: - Single-measurement edits (from the management list)

    func updateLabel(_ label: String, measurement mid: UUID, in sid: UUID) {
        guard let si = spaces.firstIndex(where: { $0.id == sid }),
              let mi = spaces[si].measurements.firstIndex(where: { $0.id == mid }) else { return }
        spaces[si].measurements[mi].label = label
        persist()
    }

    func deleteMeasurement(_ mid: UUID, in sid: UUID) {
        guard let si = spaces.firstIndex(where: { $0.id == sid }) else { return }
        spaces[si].measurements.removeAll { $0.id == mid }
        persist()
    }

    // MARK: - World-map file locations (binary handled by the AR layer)

    func worldMapURL(for id: UUID) -> URL {
        mapsDir.appendingPathComponent("\(id.uuidString).worldmap")
    }

    func worldMapExists(for id: UUID) -> Bool {
        FileManager.default.fileExists(atPath: worldMapURL(for: id).path)
    }
}
