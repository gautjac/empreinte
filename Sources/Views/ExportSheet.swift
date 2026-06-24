import SwiftUI

/// Preview + share a space's relevé as Markdown or plain text.
struct ExportSheet: View {
    let space: Space
    @Environment(\.dismiss) private var dismiss
    @State private var asMarkdown = true

    private var text: String {
        asMarkdown ? SpaceExport.markdown(for: space) : SpaceExport.plainText(for: space)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                InkBackground()
                VStack(spacing: 16) {
                    Picker("", selection: $asMarkdown) {
                        Text("Markdown").tag(true)
                        Text(t("Texte", "Plain text")).tag(false)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)

                    ScrollView {
                        Text(text)
                            .font(Theme.mono(13))
                            .foregroundStyle(Theme.chalkDim)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                    }
                    .background(RoundedRectangle(cornerRadius: Theme.corner).fill(Theme.panel))
                    .padding(.horizontal)

                    ShareLink(item: text) {
                        HStack(spacing: 8) {
                            Image(systemName: "square.and.arrow.up")
                            Text(t("Partager", "Share")).font(Theme.header(16))
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 14)
                        .foregroundStyle(Theme.ink)
                        .background(RoundedRectangle(cornerRadius: Theme.corner).fill(Theme.cyan))
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 8)
                }
                .padding(.top, 12)
            }
            .navigationTitle(t("Exporter", "Export"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(t("Fermer", "Close")) { dismiss() }
                        .foregroundStyle(Theme.cyan)
                }
            }
        }
    }
}
