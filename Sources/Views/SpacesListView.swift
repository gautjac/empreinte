import SwiftUI

/// Home: the list of Lieux (spaces) with last-visited dates, plus creation.
struct SpacesListView: View {
    @EnvironmentObject var store: SpaceStore
    @State private var showingNew = false
    @State private var newName = ""
    @State private var path: [UUID] = []

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                InkBackground()
                content
            }
            .navigationDestination(for: UUID.self) { id in
                SpaceDetailView(spaceID: id)
            }
            .toolbar { toolbarContent }
            .navigationTitle("")
            .toolbarBackground(.hidden, for: .navigationBar)
        }
        .alert(t("Nouveau lieu", "New space"), isPresented: $showingNew) {
            TextField(t("Cuisine, Salon, Atelier…", "Kitchen, Living room…"), text: $newName)
            Button(t("Créer", "Create")) {
                let s = store.createSpace(named: newName)
                newName = ""
                path.append(s.id)
            }
            Button(t("Annuler", "Cancel"), role: .cancel) { newName = "" }
        } message: {
            Text(t("Donne un nom à l'espace que tu vas mesurer.",
                   "Name the space you're about to measure."))
        }
    }

    @ViewBuilder private var content: some View {
        if store.spaces.isEmpty {
            emptyState
        } else {
            ScrollView {
                LazyVStack(spacing: 12) {
                    header
                    ForEach(store.spaces) { space in
                        NavigationLink(value: space.id) {
                            SpaceRow(space: space)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(role: .destructive) {
                                store.deleteSpace(space.id)
                            } label: { Label(t("Supprimer", "Delete"), systemImage: "trash") }
                        }
                    }
                }
                .padding(20)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Eyebrow(text: t("Empreinte", "Empreinte"))
            Text(t("Tes lieux", "Your spaces"))
                .font(Theme.display(34))
                .foregroundStyle(Theme.chalk)
            Text(t("Un palais des mesures.", "A memory palace for dimensions."))
                .font(.system(size: 15))
                .foregroundStyle(Theme.textDim)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 8)
    }

    private var emptyState: some View {
        VStack(spacing: 24) {
            ZStack {
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(Theme.cyan.opacity(0.3), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                    .frame(width: 120, height: 120)
                Image(systemName: "ruler.fill")
                    .font(.system(size: 44, weight: .light))
                    .foregroundStyle(Theme.cyan)
            }
            VStack(spacing: 8) {
                Text(t("Aucun lieu encore", "No spaces yet"))
                    .font(Theme.display(24))
                    .foregroundStyle(Theme.chalk)
                Text(t("Crée ton premier espace et commence à mesurer.",
                       "Create your first space and start measuring."))
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.textDim)
                    .multilineTextAlignment(.center)
            }
            BlueprintButton(title: t("Nouveau lieu", "New space"), systemImage: "plus") {
                showingNew = true
            }
            .frame(maxWidth: 260)
        }
        .padding(40)
    }

    @ToolbarContentBuilder private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button { showingNew = true } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(Theme.cyan)
            }
        }
    }
}

private struct SpaceRow: View {
    let space: Space

    var body: some View {
        SheetCard {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Theme.inkRaised)
                        .frame(width: 50, height: 50)
                    Image(systemName: space.hasWorldMap ? "mappin.and.ellipse" : "square.dashed")
                        .font(.system(size: 22))
                        .foregroundStyle(space.hasWorldMap ? Theme.cyan : Theme.textDim)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(space.name)
                        .font(Theme.header(18))
                        .foregroundStyle(Theme.chalk)
                    HStack(spacing: 8) {
                        Text("\(space.measurements.count) " + t("mesure(s)", "measurement(s)"))
                            .font(Theme.mono(12))
                            .foregroundStyle(Theme.cyanDim)
                        Text("·").foregroundStyle(Theme.hairline)
                        Text(t("vu ", "seen ") + space.lastVisited.relative())
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.textDim)
                            .lineLimit(1)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.textDim)
            }
        }
    }
}
