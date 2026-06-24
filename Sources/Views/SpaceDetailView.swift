import SwiftUI

/// Per-space hub: the measurement list (edit label, delete, highlight-in-AR),
/// the button to open the AR session, and export.
struct SpaceDetailView: View {
    let spaceID: UUID
    @EnvironmentObject var store: SpaceStore
    @Environment(\.dismiss) private var dismiss

    @AppStorage("preferImperial") private var preferImperial = false
    @State private var showAR = false
    @State private var openToHighlight: UUID?
    @State private var renaming = false
    @State private var renameText = ""
    @State private var editingMeasurement: Measurement?
    @State private var showExport = false

    private var space: Space? { store.space(id: spaceID) }
    private var unit: MeasureUnit { preferImperial ? .imperial : .metric }

    var body: some View {
        ZStack {
            InkBackground()
            if let space {
                ScrollView {
                    VStack(spacing: 16) {
                        headerCard(space)
                        measureCTA
                        measurementList(space)
                    }
                    .padding(20)
                }
            } else {
                Text(t("Lieu introuvable", "Space not found"))
                    .foregroundStyle(Theme.textDim)
            }
        }
        .navigationTitle(space?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.ink, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        renameText = space?.name ?? ""; renaming = true
                    } label: { Label(t("Renommer", "Rename"), systemImage: "pencil") }
                    Picker(t("Unités", "Units"), selection: $preferImperial) {
                        Text(t("Métrique (cm)", "Metric (cm)")).tag(false)
                        Text(t("Impérial (po)", "Imperial (in)")).tag(true)
                    }
                    if let space, !space.measurements.isEmpty {
                        Button { showExport = true } label: {
                            Label(t("Exporter", "Export"), systemImage: "square.and.arrow.up")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle").foregroundStyle(Theme.cyan)
                }
            }
        }
        .fullScreenCover(isPresented: $showAR) {
            if let space {
                ARMeasureView(spaceID: space.id, unit: unit, highlight: openToHighlight)
                    .onDisappear { openToHighlight = nil }
            }
        }
        .sheet(item: $editingMeasurement) { m in
            LabelEditor(initial: m.label) { newLabel in
                store.updateLabel(newLabel, measurement: m.id, in: spaceID)
            }
            .presentationDetents([.height(220)])
        }
        .sheet(isPresented: $showExport) {
            if let space { ExportSheet(space: space) }
        }
        .alert(t("Renommer le lieu", "Rename space"), isPresented: $renaming) {
            TextField(t("Nom", "Name"), text: $renameText)
            Button(t("Enregistrer", "Save")) { store.rename(spaceID, to: renameText) }
            Button(t("Annuler", "Cancel"), role: .cancel) {}
        }
    }

    private func headerCard(_ space: Space) -> some View {
        SheetCard {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Eyebrow(text: t("Lieu", "Space"))
                    Text(space.name)
                        .font(Theme.display(26))
                        .foregroundStyle(Theme.chalk)
                    HStack(spacing: 6) {
                        Image(systemName: space.hasWorldMap ? "checkmark.seal.fill" : "square.dashed")
                            .font(.system(size: 12))
                        Text(space.hasWorldMap
                             ? t("Carte enregistrée — relocalisable", "Map saved — relocalizable")
                             : t("Pas encore de carte", "No map yet"))
                            .font(Theme.mono(12))
                    }
                    .foregroundStyle(space.hasWorldMap ? Theme.ok : Theme.textDim)
                }
                Spacer()
            }
        }
    }

    private var measureCTA: some View {
        BlueprintButton(title: t("Mesurer en AR", "Measure in AR"), systemImage: "camera.viewfinder") {
            showAR = true
        }
    }

    @ViewBuilder private func measurementList(_ space: Space) -> some View {
        if space.measurements.isEmpty {
            VStack(spacing: 10) {
                Image(systemName: "ruler")
                    .font(.system(size: 30, weight: .light))
                    .foregroundStyle(Theme.textDim)
                Text(t("Aucune mesure pour l'instant.", "No measurements yet."))
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.textDim)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 30)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                Eyebrow(text: t("Relevé", "Readings"))
                ForEach(Array(space.measurements.enumerated()), id: \.element.id) { i, m in
                    MeasurementRow(index: i, measurement: m, unit: unit,
                        onHighlight: { openToHighlight = m.id; showAR = true },
                        onEdit: { editingMeasurement = m },
                        onDelete: { store.deleteMeasurement(m.id, in: spaceID) })
                }
            }
        }
    }
}

private struct MeasurementRow: View {
    let index: Int
    let measurement: Measurement
    let unit: MeasureUnit
    let onHighlight: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        SheetCard {
            HStack(spacing: 14) {
                Text(String(format: "%02d", index + 1))
                    .font(Theme.mono(13, weight: .bold))
                    .foregroundStyle(Theme.indigo)
                    .frame(width: 26)
                VStack(alignment: .leading, spacing: 3) {
                    Text(measurement.label.isEmpty
                         ? t("Mesure \(index + 1)", "Measurement \(index + 1)")
                         : measurement.label)
                        .font(Theme.header(16))
                        .foregroundStyle(measurement.label.isEmpty ? Theme.textDim : Theme.chalk)
                    Text(DistanceFormatter.string(metres: measurement.distanceMetres, unit: unit))
                        .font(Theme.mono(18, weight: .semibold))
                        .foregroundStyle(Theme.cyan)
                }
                Spacer()
                Menu {
                    Button { onHighlight() } label: {
                        Label(t("Voir en AR", "Show in AR"), systemImage: "viewfinder")
                    }
                    Button { onEdit() } label: {
                        Label(t("Renommer", "Rename"), systemImage: "pencil")
                    }
                    Button(role: .destructive) { onDelete() } label: {
                        Label(t("Supprimer", "Delete"), systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 18))
                        .foregroundStyle(Theme.textDim)
                        .frame(width: 30, height: 30)
                }
            }
        }
    }
}

/// Small modal to edit a measurement's text label.
private struct LabelEditor: View {
    let initial: String
    let onSave: (String) -> Void
    @State private var text: String
    @Environment(\.dismiss) private var dismiss

    init(initial: String, onSave: @escaping (String) -> Void) {
        self.initial = initial
        self.onSave = onSave
        _text = State(initialValue: initial)
    }

    var body: some View {
        ZStack {
            Theme.ink.ignoresSafeArea()
            VStack(spacing: 18) {
                Eyebrow(text: t("Repère", "Label"))
                TextField(t("écart frigo, hauteur sous-plafond…", "fridge gap, ceiling height…"), text: $text)
                    .font(.system(size: 17))
                    .foregroundStyle(Theme.chalk)
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Theme.panel))
                BlueprintButton(title: t("Enregistrer", "Save")) {
                    onSave(text); dismiss()
                }
            }
            .padding(24)
        }
    }
}
