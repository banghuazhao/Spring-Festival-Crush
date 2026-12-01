import SwiftUI

/// The handbook's combination reference with optional links to practice boards.
struct PowerUpRecipeGuide: View {
    @State private var isExpanded: Bool
    private let onPractice: ((PowerUpPractice) -> Void)?

    init(initiallyExpanded: Bool = false, onPractice: ((PowerUpPractice) -> Void)? = nil) {
        _isExpanded = State(initialValue: initiallyExpanded)
        self.onPractice = onPractice
    }

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Swap neighboring power-ups in either order. A regular swap uses one move.")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.ink.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)

                ForEach(PowerUpCombination.allCases) { combination in
                    PowerUpRecipeRow(combination: combination, onPractice: onPractice)
                }

                if let onPractice {
                    Button {
                        HapticManager.buttonTap()
                        onPractice(.lightningChallenge)
                    } label: {
                        Label("Lightning challenge", systemImage: "bolt.fill")
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.gameGold)
                    .accessibilityIdentifier("workshop-lightning-challenge")
                }
            }
            .padding(.top, 8)
        } label: {
            Label(onPractice == nil ? LocalizedStringKey("Combo recipes") : "Power-Up Workshop", systemImage: "sparkles")
                .font(.headline)
                .foregroundStyle(AppTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 44)
        }
        .tint(AppTheme.festivalRed)
        .padding(12)
        .background(AppTheme.creamHighlight, in: .rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(AppTheme.festivalGold, lineWidth: 1.5))
        .transaction { $0.animation = nil }
        .accessibilityIdentifier("combo-recipes-disclosure")
    }
}
