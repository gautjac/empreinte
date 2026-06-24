import SwiftUI

/// Light, skippable onboarding. Three blueprint cards, then the camera rationale.
struct OnboardingView: View {
    let done: () -> Void
    @State private var page = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let pages: [(icon: String, title: String, body: String)] = []

    var body: some View {
        let cards = OnboardingCard.all
        ZStack {
            InkBackground()
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button(t("Passer", "Skip")) { done() }
                        .font(Theme.header(15))
                        .foregroundStyle(Theme.textDim)
                        .padding()
                }

                TabView(selection: $page) {
                    ForEach(Array(cards.enumerated()), id: \.offset) { i, c in
                        OnboardingPage(card: c).tag(i)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                HStack(spacing: 8) {
                    ForEach(0..<cards.count, id: \.self) { i in
                        Capsule()
                            .fill(i == page ? Theme.cyan : Theme.hairline)
                            .frame(width: i == page ? 22 : 7, height: 7)
                            .animation(reduceMotion ? nil : .spring(duration: 0.3), value: page)
                    }
                }
                .padding(.bottom, 20)

                BlueprintButton(
                    title: page == cards.count - 1 ? t("Commencer", "Get started") : t("Suivant", "Next"),
                    systemImage: page == cards.count - 1 ? "arrow.right" : nil
                ) {
                    if page == cards.count - 1 { done() }
                    else { withAnimation(reduceMotion ? nil : .easeInOut) { page += 1 } }
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 28)
            }
        }
    }
}

private struct OnboardingCard {
    let icon: String
    let title: String
    let body: String

    @MainActor static var all: [OnboardingCard] {
        [
            .init(icon: "ruler",
                  title: t("Mesure ton espace", "Measure your space"),
                  body: t("Pointe la caméra, touche un point puis un autre. Empreinte trace la distance en réalité augmentée — en cm comme en pouces.",
                          "Point the camera, tap one point then another. Empreinte traces the distance in AR — in both cm and inches.")),
            .init(icon: "mappin.and.ellipse",
                  title: t("Tes mesures restent en place", "Your measurements stay put"),
                  body: t("Chaque mesure est épinglée en 3D dans la pièce. Elle flotte exactement là où tu l'as laissée.",
                          "Each measurement is pinned in 3D. It floats exactly where you left it.")),
            .init(icon: "clock.arrow.circlepath",
                  title: t("Reviens des semaines plus tard", "Come back weeks later"),
                  body: t("Rouvre un lieu : l'app retrouve tes repères et ramène tout ton relevé. Idéal pour les rénos, les déménagements, le linge à placer.",
                          "Reopen a space: the app relocates your landmarks and brings back every measurement. Perfect for renos, moves, fitting furniture.")),
            .init(icon: "camera.viewfinder",
                  title: t("La caméra, c'est tout", "Just the camera"),
                  body: t("Empreinte a besoin de la caméra pour mesurer en AR. Aucune photo n'est gardée, rien ne quitte ton appareil.",
                          "Empreinte needs the camera to measure in AR. No photos are kept, nothing leaves your device."))
        ]
    }
}

private struct OnboardingPage: View {
    let card: OnboardingCard
    var body: some View {
        VStack(spacing: 26) {
            Spacer()
            ZStack {
                Circle()
                    .strokeBorder(Theme.cyan.opacity(0.3), lineWidth: 1)
                    .frame(width: 150, height: 150)
                Circle()
                    .strokeBorder(Theme.indigo.opacity(0.25), lineWidth: 1)
                    .frame(width: 110, height: 110)
                Image(systemName: card.icon)
                    .font(.system(size: 54, weight: .light))
                    .foregroundStyle(Theme.cyan)
            }
            VStack(spacing: 14) {
                Text(card.title)
                    .font(Theme.display(28))
                    .foregroundStyle(Theme.chalk)
                    .multilineTextAlignment(.center)
                Text(card.body)
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.chalkDim)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
            }
            .padding(.horizontal, 36)
            Spacer()
        }
    }
}
