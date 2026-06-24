import Foundation
import Combine
import simd
#if canImport(ARKit)
import ARKit
import SceneKit
#endif

/// Owns the ARKit session for one space: raycasting taps onto surfaces, drawing
/// blueprint line work + floating distance labels, anchoring every measurement
/// with an `ARAnchor`, and — the signature — saving the `ARWorldMap` and
/// relocalizing against it weeks later so measurements float exactly where they
/// were left.
///
/// On platforms without ARKit (e.g. the iOS Simulator with no AR support) the
/// type still compiles and exposes the same surface; it simply reports
/// `.unavailable`. That keeps the project building green everywhere while the
/// real session runs on device.
@MainActor
final class ARMeasureController: NSObject, ObservableObject {

    // MARK: Published UI state
    @Published var status: RelocalizationStatus = .fresh
    @Published var measurements: [Measurement] = []
    @Published var pendingPoint: SIMD3<Float>?      // first tapped endpoint, awaiting second
    @Published var unit: MeasureUnit = .metric
    @Published var highlightedID: UUID?
    @Published var canPlace: Bool = false           // a surface is under the reticle

    private let spaceID: UUID
    private let store: SpaceStore

    init(spaceID: UUID, store: SpaceStore, unit: MeasureUnit) {
        self.spaceID = spaceID
        self.store = store
        super.init()
        self.unit = unit
        if let s = store.space(id: spaceID) {
            self.measurements = s.measurements
        }
    }

    #if canImport(ARKit)
    let sceneView = ARSCNView(frame: .zero)
    private var hasMap = false

    private static var isSupported: Bool { ARWorldTrackingConfiguration.isSupported }

    // MARK: Session lifecycle

    func start() {
        guard Self.isSupported else { status = .unavailable; return }
        sceneView.delegate = self
        sceneView.session.delegate = self
        sceneView.automaticallyUpdatesLighting = true
        sceneView.scene = SCNScene()

        let mapURL = store.worldMapURL(for: spaceID)
        if store.worldMapExists(for: spaceID) {
            status = .loadingMap
            loadAndRun(mapURL: mapURL)
        } else {
            status = .fresh
            runFresh()
        }
    }

    func pause() { sceneView.session.pause() }

    private func makeConfig() -> ARWorldTrackingConfiguration {
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal, .vertical]
        config.environmentTexturing = .none
        return config
    }

    private func runFresh() {
        sceneView.session.run(makeConfig(), options: [.resetTracking, .removeExistingAnchors])
    }

    private func loadAndRun(mapURL: URL) {
        Task {
            // Read raw bytes off the main actor (Data is Sendable); unarchive the
            // non-Sendable ARWorldMap here on the main actor so it never crosses
            // an isolation boundary.
            let data = await Self.readData(at: mapURL)
            let map = data.flatMap {
                try? NSKeyedUnarchiver.unarchivedObject(ofClass: ARWorldMap.self, from: $0)
            }
            let config = self.makeConfig()
            if let map {
                config.initialWorldMap = map
                self.hasMap = true
                self.status = .searching
            } else {
                self.status = .fresh
            }
            self.sceneView.session.run(config, options: [.resetTracking, .removeExistingAnchors])
        }
    }

    // MARK: World-map (un)archiving — the ARKit-specific binary I/O lives here.

    private nonisolated static func readData(at url: URL) async -> Data? {
        await Task.detached(priority: .userInitiated) {
            try? Data(contentsOf: url)
        }.value
    }

    /// Persists the current world map plus measurement metadata. Returns whether
    /// a map was successfully written.
    func saveSpace(completion: ((Bool) -> Void)? = nil) {
        guard Self.isSupported else {
            store.updateMeasurements(measurements, for: spaceID, hasWorldMap: false)
            completion?(false); return
        }
        let url = store.worldMapURL(for: spaceID)
        let measurements = self.measurements
        Task {
            let wrote = await Self.captureAndArchive(session: sceneView.session, to: url)
            store.updateMeasurements(measurements, for: spaceID, hasWorldMap: wrote)
            completion?(wrote)
        }
    }

    /// Pulls the current world map off the session and archives it to disk.
    /// Isolated to one async hop so the non-Sendable `ARWorldMap` never escapes.
    private nonisolated static func captureAndArchive(session: ARSession, to url: URL) async -> Bool {
        // The map is archived to disk entirely inside the session's callback so
        // the non-Sendable ARWorldMap never crosses an isolation boundary; only
        // a Bool result is resumed.
        await withCheckedContinuation { (cont: CheckedContinuation<Bool, Never>) in
            session.getCurrentWorldMap { map, _ in
                guard let map,
                      let data = try? NSKeyedArchiver.archivedData(withRootObject: map, requiringSecureCoding: true)
                else { cont.resume(returning: false); return }
                do { try data.write(to: url, options: [.atomic]); cont.resume(returning: true) }
                catch { cont.resume(returning: false) }
            }
        }
    }

    // MARK: Tapping → raycast → measure

    /// Handle a tap at a screen point. Raycasts to a real surface; first tap sets
    /// endpoint A, second tap closes the segment, anchors it, and renders it.
    func handleTap(at screenPoint: CGPoint) {
        guard let world = raycastWorldPosition(screenPoint) else { return }
        if let a = pendingPoint {
            let m = Measurement(a: a, b: world)
            anchorAndRender(m)
            measurements.append(m)
            pendingPoint = nil
            UISelectionFeedback.tick()
        } else {
            pendingPoint = world
            placeNode(at: world, color: .cyan, radius: 0.012, name: "pending")
            UISelectionFeedback.tick()
        }
    }

    func cancelPending() {
        pendingPoint = nil
        sceneView.scene.rootNode.childNode(withName: "pending", recursively: true)?.removeFromParentNode()
    }

    private func raycastWorldPosition(_ point: CGPoint) -> SIMD3<Float>? {
        // Prefer existing detected planes; fall back to estimated planes so a tap
        // always lands somewhere sensible.
        let targets: [ARRaycastQuery.Target] = [.existingPlaneGeometry, .estimatedPlane]
        for target in targets {
            if let q = sceneView.raycastQuery(from: point, allowing: target, alignment: .any),
               let hit = sceneView.session.raycast(q).first {
                let c = hit.worldTransform.columns.3
                return SIMD3<Float>(c.x, c.y, c.z)
            }
        }
        return nil
    }

    // MARK: Anchoring + rendering

    private func anchorAndRender(_ measurement: Measurement) {
        // Anchor at the midpoint so the segment is bound into the world map and
        // survives relocalization.
        let mid = (measurement.a + measurement.b) / 2
        var transform = matrix_identity_float4x4
        transform.columns.3 = SIMD4<Float>(mid.x, mid.y, mid.z, 1)
        let anchor = ARAnchor(name: "measure:\(measurement.id.uuidString)", transform: transform)
        if let idx = measurements.firstIndex(where: { $0.id == measurement.id }) {
            measurements[idx].anchorID = anchor.identifier
        }
        sceneView.session.add(anchor: anchor)
        renderSegment(measurement)
        // remove the pending marker now that the segment is committed
        sceneView.scene.rootNode.childNode(withName: "pending", recursively: true)?.removeFromParentNode()
    }

    /// Draw (or redraw) a measurement's line, endpoints and label.
    private func renderSegment(_ m: Measurement) {
        let groupName = "seg:\(m.id.uuidString)"
        sceneView.scene.rootNode.childNode(withName: groupName, recursively: true)?.removeFromParentNode()

        let group = SCNNode()
        group.name = groupName

        let line = lineNode(from: m.a, to: m.b,
                            color: m.id == highlightedID ? .indigo : .cyan,
                            radius: m.id == highlightedID ? 0.005 : 0.003)
        group.addChildNode(line)
        group.addChildNode(endpointNode(at: m.a))
        group.addChildNode(endpointNode(at: m.b))

        let mid = (m.a + m.b) / 2
        group.addChildNode(labelNode(for: m, at: mid))

        sceneView.scene.rootNode.addChildNode(group)
    }

    /// Re-render every measurement (after relocalization).
    private func renderAll() {
        for m in measurements { renderSegment(m) }
    }

    func setHighlight(_ id: UUID?) {
        highlightedID = id
        renderAll()
    }

    // MARK: SceneKit node factories

    private func placeNode(at p: SIMD3<Float>, color: Theme.LineColor, radius: CGFloat, name: String) {
        let n = sphere(radius: radius, color: color)
        n.simdPosition = p
        n.name = name
        sceneView.scene.rootNode.addChildNode(n)
    }

    private func sphere(radius: CGFloat, color: Theme.LineColor) -> SCNNode {
        let g = SCNSphere(radius: radius)
        g.firstMaterial?.diffuse.contents = color.uiColor
        g.firstMaterial?.lightingModel = .constant
        return SCNNode(geometry: g)
    }

    private func endpointNode(at p: SIMD3<Float>) -> SCNNode {
        let n = sphere(radius: 0.008, color: .cyan)
        n.simdPosition = p
        return n
    }

    private func lineNode(from a: SIMD3<Float>, to b: SIMD3<Float>,
                          color: Theme.LineColor, radius: CGFloat) -> SCNNode {
        let dist = simd_distance(a, b)
        let cyl = SCNCylinder(radius: radius, height: CGFloat(dist))
        cyl.firstMaterial?.diffuse.contents = color.uiColor
        cyl.firstMaterial?.lightingModel = .constant
        let node = SCNNode(geometry: cyl)
        node.simdPosition = (a + b) / 2
        // orient cylinder (default +Y) along the segment
        let dir = simd_normalize(b - a)
        let up = SIMD3<Float>(0, 1, 0)
        let dot = simd_dot(up, dir)
        if abs(dot) > 0.9999 {
            if dot < 0 { node.simdEulerAngles = SIMD3<Float>(.pi, 0, 0) }
        } else {
            let axis = simd_normalize(simd_cross(up, dir))
            let angle = acos(dot)
            node.simdRotation = SIMD4<Float>(axis.x, axis.y, axis.z, angle)
        }
        return node
    }

    private func labelNode(for m: Measurement, at p: SIMD3<Float>) -> SCNNode {
        let text = DistanceFormatter.compact(metres: m.distanceMetres, unit: unit)
        let title = m.label.isEmpty ? text : "\(m.label)\n\(text)"

        let plane = SCNPlane(width: 0.001, height: 0.001) // sized after image build
        let img = Self.makeLabelImage(title)
        plane.firstMaterial?.diffuse.contents = img
        plane.firstMaterial?.lightingModel = .constant
        plane.firstMaterial?.isDoubleSided = true
        let aspect = img.size.width / max(img.size.height, 1)
        let h: CGFloat = 0.045
        plane.width = h * aspect
        plane.height = h

        let node = SCNNode(geometry: plane)
        node.simdPosition = SIMD3<Float>(p.x, p.y + 0.04, p.z)
        node.constraints = [SCNBillboardConstraint()] // always face the camera
        return node
    }

    /// Renders a crisp blueprint label chip to a UIImage (monospace numerals).
    private static func makeLabelImage(_ text: String) -> UIImage {
        let font = UIFont.monospacedSystemFont(ofSize: 44, weight: .semibold)
        let para = NSMutableParagraphStyle(); para.alignment = .center
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: UIColor(red: 0.93, green: 0.97, blue: 1.0, alpha: 1),
            .paragraphStyle: para
        ]
        let str = NSAttributedString(string: text, attributes: attrs)
        let pad: CGFloat = 28
        let textSize = str.boundingRect(with: CGSize(width: 1400, height: 800),
                                        options: [.usesLineFragmentOrigin, .usesFontLeading],
                                        context: nil).size
        let size = CGSize(width: ceil(textSize.width) + pad * 2,
                          height: ceil(textSize.height) + pad * 1.4)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let rect = CGRect(origin: .zero, size: size)
            let bg = UIBezierPath(roundedRect: rect, cornerRadius: 18)
            UIColor(red: 0.05, green: 0.07, blue: 0.11, alpha: 0.92).setFill()
            bg.fill()
            UIColor(red: 0.24, green: 0.83, blue: 0.95, alpha: 0.9).setStroke()
            bg.lineWidth = 3; bg.stroke()
            str.draw(with: CGRect(x: pad, y: pad * 0.7, width: textSize.width, height: textSize.height),
                     options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
        }
    }

    /// Rebuild labels when the unit toggle changes.
    func refreshLabels() { renderAll() }

    #else
    // Non-ARKit fallback so the project compiles on any SDK.
    func start() { status = .unavailable }
    func pause() {}
    func handleTap(at screenPoint: CGPoint) {}
    func cancelPending() {}
    func saveSpace(completion: ((Bool) -> Void)? = nil) {
        store.updateMeasurements(measurements, for: spaceID, hasWorldMap: false)
        completion?(false)
    }
    func setHighlight(_ id: UUID?) { highlightedID = id }
    func refreshLabels() {}
    #endif
}

#if canImport(ARKit)
// MARK: - ARSCNViewDelegate / ARSessionDelegate

extension ARMeasureController: ARSCNViewDelegate, ARSessionDelegate {

    nonisolated func session(_ session: ARSession, cameraDidChangeTrackingState camera: ARCamera) {
        Task { @MainActor in
            switch camera.trackingState {
            case .normal:
                if self.hasMap, self.status != .relocalized {
                    self.status = .relocalized
                    self.renderAll()
                } else if !self.hasMap {
                    self.canPlace = true
                }
            case .limited(let reason):
                let why: String
                switch reason {
                case .relocalizing: why = t("Cherche tes repères…", "Looking for your landmarks…")
                case .initializing: why = t("Initialisation…", "Warming up…")
                case .insufficientFeatures: why = t("Trop sombre — éclaire un peu", "Too dark — add light")
                case .excessiveMotion: why = t("Bouge plus lentement", "Move more slowly")
                @unknown default: why = t("Suivi limité", "Tracking limited")
                }
                if self.hasMap, self.status != .relocalized {
                    self.status = .searching
                } else {
                    self.status = .limited(why)
                }
            case .notAvailable:
                self.status = .limited(t("Suivi indisponible", "Tracking unavailable"))
            }
        }
    }
}

// MARK: - Theme line colors bridged to UIColor (kept near the AR code).

extension Theme {
    enum LineColor {
        case cyan, indigo
        var uiColor: UIColor {
            switch self {
            case .cyan: return UIColor(red: 0.243, green: 0.835, blue: 0.953, alpha: 1)
            case .indigo: return UIColor(red: 0.451, green: 0.498, blue: 0.984, alpha: 1)
            }
        }
    }
}

/// Tiny haptic helper, no-op where unavailable.
enum UISelectionFeedback {
    @MainActor static func tick() {
        #if canImport(UIKit)
        let g = UISelectionFeedbackGenerator()
        g.selectionChanged()
        #endif
    }
}
#else
enum UISelectionFeedback { @MainActor static func tick() {} }
#endif
