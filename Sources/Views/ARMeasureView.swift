import SwiftUI
#if canImport(ARKit)
import ARKit
#endif

/// The AR measuring screen: live camera, tap-to-measure, a blueprint HUD with
/// relocalization status, reticle, unit toggle, and save.
struct ARMeasureView: View {
    let spaceID: UUID
    let unit: MeasureUnit
    var highlight: UUID?

    @EnvironmentObject var store: SpaceStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage("preferImperial") private var preferImperial = false

    @StateObject private var controller: ARMeasureController
    @State private var saved = false

    init(spaceID: UUID, unit: MeasureUnit, highlight: UUID?) {
        self.spaceID = spaceID
        self.unit = unit
        self.highlight = highlight
        // The controller is created with the real store at appear time via the
        // environment; we seed a temporary store-less init through onAppear.
        _controller = StateObject(wrappedValue: ARMeasureController(
            spaceID: spaceID, store: SpaceStore.shared, unit: unit))
    }

    var body: some View {
        ZStack {
            ARContainer(controller: controller)
                .ignoresSafeArea()

            #if !canImport(ARKit)
            unavailableOverlay
            #else
            if case .unavailable = controller.status {
                unavailableOverlay
            } else {
                hud
            }
            #endif
        }
        .onAppear {
            controller.unit = unit
            controller.start()
            if let h = highlight { controller.setHighlight(h) }
        }
        .onDisappear { controller.pause() }
        .statusBarHidden(true)
    }

    // MARK: HUD

    private var hud: some View {
        VStack(spacing: 0) {
            statusBar
            Spacer()
            ReticleView(active: controller.pendingPoint == nil)
            Spacer()
            controls
        }
    }

    private var statusBar: some View {
        HStack(spacing: 12) {
            Button { commitAndClose() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.chalk)
                    .padding(10)
                    .background(Circle().fill(.black.opacity(0.45)))
            }

            HStack(spacing: 8) {
                statusDot
                Text(controller.status.title)
                    .font(Theme.mono(13, weight: .medium))
                    .foregroundStyle(Theme.chalk)
            }
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(Capsule().fill(.black.opacity(0.45)))

            Spacer()

            Button {
                preferImperial.toggle()
                controller.unit = preferImperial ? .imperial : .metric
                controller.refreshLabels()
            } label: {
                Text(controller.unit.shortLabel)
                    .font(Theme.mono(14, weight: .bold))
                    .foregroundStyle(Theme.cyan)
                    .frame(width: 44, height: 38)
                    .background(Capsule().fill(.black.opacity(0.45)))
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    @ViewBuilder private var statusDot: some View {
        let color: Color = {
            switch controller.status {
            case .relocalized, .fresh: return Theme.ok
            case .searching, .loadingMap: return Theme.searching
            default: return Theme.warning
            }
        }()
        Circle()
            .fill(color)
            .frame(width: 9, height: 9)
            .overlay(
                controller.status.isWorking
                ? Circle().stroke(color.opacity(0.5), lineWidth: 6).scaleEffect(1.6)
                    .opacity(0.6) : nil
            )
    }

    private var controls: some View {
        VStack(spacing: 12) {
            // count + hint
            HStack {
                let count = controller.measurements.count
                Text("\(count) " + t("mesure(s)", "measurement(s)"))
                    .font(Theme.mono(13))
                    .foregroundStyle(Theme.cyanDim)
                Spacer()
                Text(controller.pendingPoint == nil
                     ? t("Touche le point A", "Tap point A")
                     : t("Touche le point B", "Tap point B"))
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.chalkDim)
            }
            .padding(.horizontal, 4)

            HStack(spacing: 12) {
                if controller.pendingPoint != nil {
                    Button { controller.cancelPending() } label: {
                        Label(t("Annuler", "Cancel"), systemImage: "xmark")
                            .font(Theme.header(15))
                            .foregroundStyle(Theme.chalk)
                            .frame(maxWidth: .infinity).padding(.vertical, 13)
                            .background(RoundedRectangle(cornerRadius: Theme.corner).fill(.black.opacity(0.5)))
                    }
                }
                BlueprintButton(title: saved ? t("Enregistré ✓", "Saved ✓") : t("Enregistrer le lieu", "Save space"),
                                systemImage: saved ? nil : "square.and.arrow.down") {
                    controller.saveSpace { _ in saved = true }
                }
            }
        }
        .padding(16)
        .background(
            LinearGradient(colors: [.clear, .black.opacity(0.55)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private func commitAndClose() {
        controller.saveSpace { _ in dismiss() }
    }

    private var unavailableOverlay: some View {
        ZStack {
            InkBackground()
            VStack(spacing: 18) {
                Image(systemName: "arkit")
                    .font(.system(size: 50, weight: .light))
                    .foregroundStyle(Theme.cyan)
                Text(t("AR indisponible ici", "AR unavailable here"))
                    .font(Theme.display(22)).foregroundStyle(Theme.chalk)
                Text(t("La mesure en réalité augmentée a besoin d'un iPhone ou iPad compatible ARKit. Le simulateur ne peut pas suivre l'espace.",
                       "AR measuring needs an ARKit-capable iPhone or iPad. The simulator can't track space."))
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.textDim)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 36)
                BlueprintButton(title: t("Retour", "Back"), filled: false) { dismiss() }
                    .frame(maxWidth: 200)
            }
        }
    }
}

/// The crosshair reticle that shows where a tap will land.
private struct ReticleView: View {
    let active: Bool
    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(active ? Theme.cyan : Theme.indigo, lineWidth: 1.5)
                .frame(width: 46, height: 46)
            Rectangle().fill(active ? Theme.cyan : Theme.indigo).frame(width: 1.5, height: 14)
            Rectangle().fill(active ? Theme.cyan : Theme.indigo).frame(width: 14, height: 1.5)
        }
        .shadow(color: .black.opacity(0.5), radius: 3)
    }
}

#if canImport(ARKit)
/// Bridges the ARSCNView and routes taps to the controller.
private struct ARContainer: UIViewRepresentable {
    let controller: ARMeasureController

    func makeUIView(context: Context) -> ARSCNView {
        let view = controller.sceneView
        let tap = UITapGestureRecognizer(target: context.coordinator,
                                         action: #selector(Coordinator.onTap(_:)))
        view.addGestureRecognizer(tap)
        return view
    }
    func updateUIView(_ uiView: ARSCNView, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(controller: controller) }

    final class Coordinator: NSObject {
        let controller: ARMeasureController
        init(controller: ARMeasureController) { self.controller = controller }
        @MainActor @objc func onTap(_ g: UITapGestureRecognizer) {
            // Measure at screen centre (the reticle) for precision, not the
            // raw finger point — surveyor-style aim.
            let v = g.view!
            let centre = CGPoint(x: v.bounds.midX, y: v.bounds.midY)
            controller.handleTap(at: centre)
        }
    }
}
#else
private struct ARContainer: View {
    let controller: ARMeasureController
    var body: some View { Color.black }
}
#endif
