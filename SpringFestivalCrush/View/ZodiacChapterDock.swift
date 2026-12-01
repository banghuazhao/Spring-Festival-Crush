import SwiftUI

struct ZodiacChapterDock: View {
    let theme: ZodiacChapterTheme
    let levelNumber: Int
    let isComplete: Bool
    let locate: () -> Void
    let play: () -> Void

    var body: some View {
        let frame = RoundedRectangle(cornerRadius: AppTheme.Radius.lg)
        HStack(spacing: 10) {
            Button(action: locate) {
                Label("Find level", systemImage: "location.fill")
                    .labelStyle(.iconOnly)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(theme.accent)
                    .frame(width: 46, height: 46)
                    .background(AppTheme.creamHighlight.gradient, in: .rect(cornerRadius: AppTheme.Radius.md, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: AppTheme.Radius.md, style: .continuous)
                            .strokeBorder(AppTheme.goldGradient, lineWidth: 1.25)
                    )
                    .shadow(color: AppTheme.lacquerDeep.opacity(0.6), radius: 2, y: 2)
            }
            .buttonStyle(.gameIcon)
            .accessibilityHint("Scrolls to the recommended level")

            Button(action: play) {
                Label(isComplete ? String(localized: "Replay Level \(levelNumber)") : String(localized: "Play Level \(levelNumber)"), systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.gameGold)
            .keyboardShortcut(.defaultAction)
            .accessibilityIdentifier("chapter-play")
        }
        .padding(AppTheme.Space.sm)
        .background(AppTheme.lacquerGradient, in: frame)
        .overlay(frame.strokeBorder(AppTheme.goldGradient, lineWidth: 1.5))
        .shadow(color: AppTheme.ink.opacity(0.28), radius: 5, y: 3)
        .padding(.horizontal, AppTheme.Space.lg)
        .padding(.vertical, AppTheme.Space.sm)
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
        .background {
            Rectangle()
                .fill(AppTheme.cream.opacity(0.96))
                .ignoresSafeArea(edges: .bottom)
                .overlay(alignment: .top) { Rectangle().fill(AppTheme.hairline).frame(height: 0.75) }
        }
    }
}
