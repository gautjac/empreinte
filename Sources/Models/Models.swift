import Foundation
import simd

/// A single pinned measurement inside a space. Stored in metres. The two
/// endpoints are kept in the space's ARWorldMap coordinate frame so that, after
/// relocalization, they re-render exactly where they were anchored.
struct Measurement: Codable, Identifiable, Hashable {
    var id: UUID
    var label: String
    /// Endpoints in world coordinates (metres).
    var a: SIMD3<Float>
    var b: SIMD3<Float>
    /// The ARAnchor identifier this measurement is bound to, when one exists.
    /// Lets the AR layer rebind labels to relocalized anchors.
    var anchorID: UUID?
    var createdAt: Date

    init(id: UUID = UUID(),
         label: String = "",
         a: SIMD3<Float>,
         b: SIMD3<Float>,
         anchorID: UUID? = nil,
         createdAt: Date = Date()) {
        self.id = id
        self.label = label
        self.a = a
        self.b = b
        self.anchorID = anchorID
        self.createdAt = createdAt
    }

    /// Straight-line distance in metres. Pure math — unit-tested.
    var distanceMetres: Double {
        Double(simd_distance(a, b))
    }
}

/// A named space ("Cuisine", "Salon") that owns a saved ARWorldMap and its
/// measurements. The world map itself lives in a sibling binary file; this
/// metadata is the Codable index entry.
struct Space: Codable, Identifiable, Hashable {
    var id: UUID
    var name: String
    var measurements: [Measurement]
    var createdAt: Date
    var lastVisited: Date
    /// True once a world map has been captured and written to disk for this space.
    var hasWorldMap: Bool

    init(id: UUID = UUID(),
         name: String,
         measurements: [Measurement] = [],
         createdAt: Date = Date(),
         lastVisited: Date = Date(),
         hasWorldMap: Bool = false) {
        self.id = id
        self.name = name
        self.measurements = measurements
        self.createdAt = createdAt
        self.lastVisited = lastVisited
        self.hasWorldMap = hasWorldMap
    }
}

// MARK: - SIMD3<Float> Codable conformance

extension SIMD3: @retroactive Codable where Scalar == Float {
    public init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        let x = try c.decode(Float.self)
        let y = try c.decode(Float.self)
        let z = try c.decode(Float.self)
        self.init(x, y, z)
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.unkeyedContainer()
        try c.encode(x)
        try c.encode(y)
        try c.encode(z)
    }
}
