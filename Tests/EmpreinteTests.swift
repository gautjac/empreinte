import XCTest
import simd
@testable import Empreinte

/// Pure-logic tests: distance math, unit formatting, export rendering, and
/// store round-tripping. No AR session required, so these run on the simulator.
final class EmpreinteTests: XCTestCase {

    // MARK: Distance

    func testDistanceMetres() {
        let m = Measurement(a: SIMD3<Float>(0, 0, 0), b: SIMD3<Float>(3, 0, 4))
        XCTAssertEqual(m.distanceMetres, 5.0, accuracy: 1e-5)
    }

    func testZeroDistance() {
        let p = SIMD3<Float>(1.2, -0.3, 0.8)
        let m = Measurement(a: p, b: p)
        XCTAssertEqual(m.distanceMetres, 0.0, accuracy: 1e-6)
    }

    // MARK: Unit formatting

    func testMetricFormattingBelowMetre() {
        XCTAssertEqual(DistanceFormatter.string(metres: 0.84, unit: .metric), "84.0 cm")
    }

    func testMetricFormattingAboveMetre() {
        XCTAssertEqual(DistanceFormatter.string(metres: 1.23, unit: .metric), "1.23 m")
        XCTAssertEqual(DistanceFormatter.string(metres: 2.5, unit: .metric), "2.50 m")
    }

    func testImperialFeetInches() {
        // 1.8288 m == exactly 6 feet
        let s = DistanceFormatter.string(metres: 1.8288, unit: .imperial)
        XCTAssertTrue(s.hasPrefix("6′"), "expected 6 feet, got \(s)")
    }

    func testImperialInchesOnly() {
        let s = DistanceFormatter.string(metres: 0.0254, unit: .imperial) // 1 inch
        XCTAssertEqual(s, "1.0″")
    }

    func testCompactMetric() {
        XCTAssertEqual(DistanceFormatter.compact(metres: 0.5, unit: .metric), "50 cm")
        XCTAssertEqual(DistanceFormatter.compact(metres: 1.5, unit: .metric), "1.50 m")
    }

    func testDualIncludesBothSystems() {
        let d = DistanceFormatter.dual(metres: 1.0)
        XCTAssertTrue(d.contains("cm") || d.contains("m"))
        XCTAssertTrue(d.contains("″") || d.contains("′"))
    }

    // MARK: Export

    func testMarkdownContainsNameAndRows() {
        var space = Space(name: "Cuisine")
        space.measurements = [
            Measurement(label: "écart frigo", a: SIMD3<Float>(0,0,0), b: SIMD3<Float>(0,0,1)),
            Measurement(label: "", a: SIMD3<Float>(0,0,0), b: SIMD3<Float>(2,0,0))
        ]
        let md = SpaceExport.markdown(for: space)
        XCTAssertTrue(md.contains("# Cuisine"))
        XCTAssertTrue(md.contains("écart frigo"))
        XCTAssertTrue(md.contains("Mesure 2")) // unlabeled gets a default name
        XCTAssertTrue(md.contains("2 mesure"))
    }

    func testEmptyExport() {
        let space = Space(name: "Vide")
        XCTAssertTrue(SpaceExport.markdown(for: space).contains("Aucune mesure"))
        XCTAssertTrue(SpaceExport.plainText(for: space).contains("Aucune mesure"))
    }

    // MARK: Store round-trip

    @MainActor
    func testStoreCreateAndPersist() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        let store = SpaceStore(rootDirectory: dir)
        XCTAssertTrue(store.spaces.isEmpty)

        let s = store.createSpace(named: "Salon")
        XCTAssertEqual(store.spaces.count, 1)

        let m = Measurement(label: "mur", a: SIMD3<Float>(0,0,0), b: SIMD3<Float>(3,0,0))
        store.updateMeasurements([m], for: s.id, hasWorldMap: true)

        // Reload from the same directory: data must survive.
        let reloaded = SpaceStore(rootDirectory: dir)
        XCTAssertEqual(reloaded.spaces.count, 1)
        let rs = try XCTUnwrap(reloaded.space(id: s.id))
        XCTAssertEqual(rs.name, "Salon")
        XCTAssertEqual(rs.measurements.count, 1)
        XCTAssertEqual(rs.measurements.first?.label, "mur")
        XCTAssertTrue(rs.hasWorldMap)
        XCTAssertEqual(rs.measurements.first?.distanceMetres ?? 0, 3.0, accuracy: 1e-5)
    }

    @MainActor
    func testStoreEditAndDelete() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        let store = SpaceStore(rootDirectory: dir)
        let s = store.createSpace(named: "Atelier")
        let m = Measurement(a: SIMD3<Float>(0,0,0), b: SIMD3<Float>(1,0,0))
        store.updateMeasurements([m], for: s.id, hasWorldMap: false)

        store.updateLabel("plinthe", measurement: m.id, in: s.id)
        XCTAssertEqual(store.space(id: s.id)?.measurements.first?.label, "plinthe")

        store.deleteMeasurement(m.id, in: s.id)
        XCTAssertTrue(store.space(id: s.id)?.measurements.isEmpty ?? false)

        store.deleteSpace(s.id)
        XCTAssertNil(store.space(id: s.id))
    }

    // MARK: SIMD3 Codable

    func testSIMD3CodableRoundTrip() throws {
        let v = SIMD3<Float>(1.5, -2.25, 3.0)
        let data = try JSONEncoder().encode(v)
        let back = try JSONDecoder().decode(SIMD3<Float>.self, from: data)
        XCTAssertEqual(back, v)
    }
}
