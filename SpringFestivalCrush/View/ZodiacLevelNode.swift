import SwiftUI

struct ZodiacLevelNode: View {
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.gameReducedEffects) private var reducedEffects
    private var reduceMotion: Bool { systemReduceMotion || reducedEffects }
    @State private var focusLanded = false
    @ScaledMetric(relativeTo: .title) private var numberSize = 23
    @ScaledMetric(relativeTo: .caption2) private var badgeSize = 9

    let number: Int
    let isUnlocked: Bool
    let isComplete: Bool
    let isCurrent: Bool
    let isBoss: Bool
    let stars: Int
    let theme: ZodiacChapterTheme
    var celebrationProgress: CGFloat? = nil
    var isNewUnlock = false
    let action: () -> Void

    private var face: LinearGradient {
        if isCurrent { return theme.gradient }
        return LinearGradient(
            colors: isUnlocked
                ? [AppTheme.creamHighlight, AppTheme.cream]
                : [Color(white: 0.84), Color(white: 0.59)],
            startPoint: .top,
            endPoint: .bottom
        )
    }
    private var ink: Color { isUnlocked ? (isCurrent ? .white : theme.accent) : Color(white: 0.26) }

    private var status: LocalizedStringKey? {
        if isNewUnlock { return "UNLOCKED!" }
        if isBoss { return "BOSS" }
        return isCurrent ? "PLAY NEXT" : nil
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                statusLabel

                ZStack {
                    if let progress = celebrationProgress, !reduceMotion {
                        Circle()
                            .stroke(AppTheme.festivalGold, lineWidth: 5)
                            .frame(width: 80, height: 80)
                            .scaleEffect(0.8 + 0.7 * progress)
                            .opacity(1 - progress)
                            .accessibilityHidden(true)
                    }
                    if isCurrent {
                        focusHalo
                    }
                    Circle().fill(isUnlocked ? theme.accent.opacity(0.78) : Color(white: 0.44))
                        .frame(width: 66, height: 66).offset(y: 4)
                    Circle().fill(face)
                        .frame(width: 66, height: 66)
                        .overlay(Circle().strokeBorder(isUnlocked ? AppTheme.festivalGold : Color.white.opacity(0.58), lineWidth: 2.5))
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.36), lineWidth: 1).padding(5))
                        .shadow(color: AppTheme.ink.opacity(0.2), radius: 3, y: 3)
                    VStack(spacing: 0) {
                        if isBoss {
                            Image(systemName: "crown.fill")
                                .font(.system(size: min(badgeSize + 2, 16), weight: .black))
                        }
                        Text(number, format: .number)
                            .font(.system(size: min(numberSize, 32), weight: .black, design: .rounded))
                    }
                    .foregroundStyle(ink)

                    if !isUnlocked || isComplete {
                        Image(systemName: isComplete ? "checkmark" : "lock.fill")
                            .font(.system(size: min(badgeSize + 1, 13), weight: .black))
                            .foregroundStyle(.white)
                            .frame(width: 21, height: 21)
                            .background(isComplete ? theme.accent : Color(white: 0.39), in: Circle())
                            .overlay(Circle().stroke(AppTheme.creamHighlight, lineWidth: 1.5))
                            .offset(x: 26, y: 23)
                    }
                }
                .frame(width: 88, height: 80)

                HStack(spacing: 2) {
                    ForEach(0..<3) { index in
                        Image(systemName: index < stars ? "star.fill" : "star")
                            .foregroundStyle(index < stars ? AppTheme.festivalGoldDark : theme.accent.opacity(isUnlocked ? 0.48 : 0.37))
                            .offset(y: index == 1 ? -1.5 : 0)
                    }
                }
                .font(.system(size: 11, weight: .bold))
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(AppTheme.paper.opacity(0.92), in: Capsule())
            }
            .frame(width: 104)
            .contentShape(Rectangle())
        }
        .buttonStyle(.gameNode)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(isBoss ? Text("Level \(number), zodiac boss") : Text("Level \(number)"))
        .accessibilityValue(isUnlocked
            ? Text("\(isCurrent ? String(localized: "Next level. ") : "")\(isComplete ? String(localized: "Complete. ") : "")\(String(localized: "\(stars) of 3 stars"))")
            : Text("Locked"))
        .accessibilityHint(isUnlocked ? Text("Opens goals and optional boosters") : Text("Complete the previous level to unlock"))
        .accessibilityIdentifier("chapter-level-\(number)")
        .onChange(of: isCurrent, initial: true) { _, focused in
            withAnimation(focused && !reduceMotion ? .spring(response: 0.36, dampingFraction: 0.68) : nil) {
                focusLanded = focused
            }
        }
    }

    private var focusHalo: some View {
        Circle()
            .strokeBorder(AppTheme.festivalGoldDark.opacity(0.46), lineWidth: 2)
            .frame(width: 80, height: 80)
            .shadow(color: AppTheme.festivalGold.opacity(0.72), radius: 5)
            .scaleEffect(focusLanded || reduceMotion ? 1 : 0.84)
            .opacity(focusLanded || reduceMotion ? 1 : 0.3)
    }

    private var statusLabel: some View {
        Color.clear
            .frame(height: min(badgeSize, 14) + 8)
            .overlay {
                if let status {
                    Text(status)
                        .font(.system(size: min(badgeSize, 14), weight: .black, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .foregroundStyle(isCurrent ? .white : theme.accent)
                        .padding(.horizontal, AppTheme.Space.sm)
                        .padding(.vertical, 3)
                        .background {
                            if isCurrent {
                                Capsule()
                                    .fill(AppTheme.lacquerGradient)
                                    .overlay(Capsule().strokeBorder(AppTheme.festivalGold.opacity(0.65), lineWidth: 1))
                            }
                        }
                }
            }
    }
}
