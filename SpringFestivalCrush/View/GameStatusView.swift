import SwiftUI

struct GameStatusView: View {
    @ObservedObject var gameModel: GameModel
    @ObservedObject var feedback: GameFeedback
    let onPause: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .caption) private var labelSize = 9
    @ScaledMetric(relativeTo: .headline) private var scoreSize = 15
    @ScaledMetric(relativeTo: .caption2) private var goalIconSize = 14

    private var usesExpandedLayout: Bool { dynamicTypeSize >= .xxLarge }

    var body: some View {
        VStack(spacing: 6) {
            if usesExpandedLayout {
                VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                    HStack(spacing: AppTheme.Space.md) {
                        Group {
                            if gameModel.currentLevel >= 1 {
                                Text("Level \(gameModel.currentLevel)")
                            } else {
                                Text("DEMO")
                            }
                        }
                        .font(.headline.weight(.black))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        pauseButton
                    }
                    scoreProgress
                    HUDMovesTile(movesLeft: gameModel.movesLeft)
                }
            } else {
                HStack(spacing: 7) {
                    HUDLevelMedallion(level: gameModel.currentLevel)
                    scoreProgress
                        .frame(maxWidth: .infinity)
                    HUDMovesTile(movesLeft: gameModel.movesLeft)
                    pauseButton
                }
            }

            if let encounter = gameModel.bossStatus {
                BossEncounterView(encounter: encounter, event: gameModel.bossEvent)
            } else if gameModel.level.hasSnow {
                Label("Auspicious Snow · 瑞雪兆丰年", systemImage: "snowflake")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
            }

            if usesExpandedLayout {
                VStack(alignment: .leading, spacing: 8) {
                    timer
                    goals
                }
            } else {
                HStack(spacing: 6) {
                    timer
                    goals
                }
            }

            if let bowl = FortuneBowlStatus(level: gameModel.level, zodiac: gameModel.zodiac.zodiacType) {
                FortuneBowlRecipeRow(bowl: bowl)
                    .foregroundStyle(AppTheme.creamHighlight)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.black.opacity(0.22), in: .rect(cornerRadius: 12))
                    .accessibilityIdentifier("fortune-bowl-progress")
            }
        }
        .padding(.vertical, AppTheme.Space.sm)
        .padding(.horizontal, 9)
        .frame(maxWidth: 600)
        .fixedSize(horizontal: false, vertical: true)
        .background {
            let panel = RoundedRectangle(cornerRadius: AppTheme.panelCornerRadius, style: .continuous)
            panel
                .fill(AppTheme.lacquerGradient)
                .overlay(AppTheme.shineOverlay(cornerShape: panel).opacity(0.36))
                .overlay(panel.strokeBorder(AppTheme.goldGradient, lineWidth: 1.5))
                .shadow(color: AppTheme.cardShadowColor, radius: AppTheme.cardShadowRadius, x: 0, y: AppTheme.cardShadowY)
        }
    }

    private var scoreProgress: some View {
        VStack(alignment: .leading, spacing: 3) {
            let layout = usesExpandedLayout
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 3))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 5))
            layout {
                Text("SCORE")
                    .font(.system(size: labelSize, weight: .heavy, design: .rounded))
                    .foregroundStyle(AppTheme.cream.opacity(0.86))
                Text("\(gameModel.score)")
                    .font(.system(size: scoreSize, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            .accessibilityElement(children: .combine)
            StarProgressView(currentScore: gameModel.score, levelGoal: gameModel.level.levelGoal)
                .accessibilityHidden(true)
        }
    }

    private var pauseButton: some View {
        #if targetEnvironment(macCatalyst)
        pauseArtwork
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .overlay {
                NativePauseActivationButton {
                    HapticManager.buttonTap()
                    onPause()
                }
            }
        #else
        Button {
            HapticManager.buttonTap()
            onPause()
        } label: {
            pauseArtwork
        }
        .buttonStyle(HUDButtonPressStyle())
        .accessibilityLabel("Pause")
        .accessibilityIdentifier("game-pause")
        #endif
    }

    private var pauseArtwork: some View {
        Image(systemName: "pause.fill")
            .font(.subheadline.weight(.black))
            .foregroundStyle(AppTheme.ink)
            .frame(minWidth: 36, minHeight: 36)
            .padding(usesExpandedLayout ? 8 : 0)
            .background {
                Circle().fill(AppTheme.goldGradient)
                    .overlay(AppTheme.shineOverlay(cornerShape: Circle()))
                    .overlay(Circle().strokeBorder(AppTheme.creamHighlight.opacity(0.8), lineWidth: 1))
                    .shadow(color: AppTheme.lacquerDeep.opacity(0.7), radius: 3, y: 2)
            }
            // The visible disc is 36pt; the target stays a full 44pt.
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
    }

    @ViewBuilder
    private var timer: some View {
        if let secondsLeft = gameModel.secondsLeft {
            HUDTimerPill(secondsLeft: secondsLeft)
        } else if gameModel.level.timeLimit != nil, gameModel.attemptTimerMode == .untimed {
            Label("Untimed", systemImage: "timer")
                .font(.caption.weight(.bold))
                .foregroundStyle(AppTheme.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .frame(minHeight: 30)
                .background(AppTheme.creamHighlight, in: Capsule())
        }
    }

    private var goals: some View {
        let targets = gameModel.createLevelTargetDatas()
        let layout = usesExpandedLayout
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppTheme.Space.xs))
            : AnyLayout(HStackLayout(spacing: 6))
        return layout {
            if usesExpandedLayout {
                Text("GOALS")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(AppTheme.cream)
                    .accessibilityAddTraits(.isHeader)
            } else {
                Image(systemName: "target")
                    .font(.system(size: goalIconSize, weight: .black))
                    .foregroundStyle(AppTheme.festivalGold)
                    .accessibilityLabel("GOALS")
            }
            LevelTargetView(
                levelTargetDatas: targets,
                pendingAmounts: Dictionary(uniqueKeysWithValues: targets.map {
                    ($0.id, feedback.pendingAmount(for: $0.id))
                }), impacts: feedback.impacts, reportsFrames: true
            )
        }
    }

}

struct FortuneBowlRecipeRow: View {
    let bowl: FortuneBowlStatus
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .caption) private var tileSize: CGFloat = 20

    var body: some View {
        ViewThatFits(in: .horizontal) {
            if !dynamicTypeSize.isAccessibilitySize {
                HStack(spacing: AppTheme.Space.sm) {
                    title
                    Spacer(minLength: AppTheme.Space.xs)
                    HStack(spacing: AppTheme.Space.sm) { ingredients }
                }
                .fixedSize(horizontal: true, vertical: false)
            }
            VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                title
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: AppTheme.Space.sm) { ingredients }
                        .fixedSize(horizontal: true, vertical: false)
                    VStack(alignment: .leading, spacing: AppTheme.Space.xs) { ingredients }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(bowl.title))
        .accessibilityValue(Text(bowl.remainingIngredientsDescription))
    }

    private var title: some View {
        Text(bowl.title)
            .font(.caption.weight(.heavy))
            .fixedSize(horizontal: false, vertical: true)
    }

    private var ingredients: some View {
        ForEach(bowl.ingredients, id: \.type) { ingredient in
            let type = ingredient.type
            let asset = type == .zodiac ? bowl.zodiac.tileAssetName ?? type.spriteName : type.spriteName
            HStack(spacing: 2) {
                PictoTile(asset: asset, size: tileSize)
                if ingredient.remaining > 0 {
                    Text(ingredient.remaining, format: .number)
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                } else {
                    Image(systemName: "checkmark.circle.fill")
                }
            }
            .font(.caption.weight(.heavy))
        }
    }
}

private struct HUDLevelMedallion: View {
    let level: Int
    @ScaledMetric(relativeTo: .caption2) private var labelSize = 7
    @ScaledMetric(relativeTo: .title2) private var valueSize = 18
    @ScaledMetric(relativeTo: .caption) private var demoSize = 13
    @ScaledMetric(relativeTo: .caption) private var diameter = 44

    var body: some View {
        VStack(spacing: -2) {
            // Levels below 1 aren't file-backed levels (the DEBUG demos use -1), so the
            // medallion names them instead of rendering a nonsense "LEVEL -1".
            Text(level >= 1 ? "LEVEL" : "SPRING" as LocalizedStringKey)
                .font(.system(size: labelSize, weight: .black, design: .rounded))
            Text(level >= 1 ? "\(level)" : "DEMO" as LocalizedStringKey)
                .font(.system(size: level >= 1 ? valueSize : demoSize, weight: .black, design: .rounded))
                .contentTransition(.numericText())
        }
        .foregroundStyle(AppTheme.ink)
        .frame(width: diameter, height: diameter)
        .background(Circle().fill(AppTheme.creamHighlight.gradient))
        .overlay(Circle().strokeBorder(AppTheme.goldGradient, lineWidth: 2))
        .shadow(color: .black.opacity(0.22), radius: 3, y: 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(level >= 1 ? Text("Level \(level)") : Text("DEMO"))
    }
}

private struct HUDMovesTile: View {
    let movesLeft: Int
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.gameReducedEffects) private var reducedEffects
    @ScaledMetric(relativeTo: .caption2) private var labelSize = 8
    @ScaledMetric(relativeTo: .title2) private var valueSize = 18

    private var isCritical: Bool { movesLeft <= 5 }
    private var reduceMotion: Bool { systemReduceMotion || reducedEffects }

    var body: some View {
        VStack(spacing: -2) {
            Label("MOVES", systemImage: isCritical ? "exclamationmark.circle.fill" : "arrow.triangle.2.circlepath")
                .font(.system(size: labelSize, weight: .heavy, design: .rounded))
                .opacity(0.84)
            Text("\(movesLeft)")
                .font(.system(size: valueSize, weight: .black, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText(countsDown: true))
        }
        .foregroundStyle(isCritical ? Color.white : AppTheme.ink)
        .padding(.horizontal, 5)
        .padding(.vertical, 3)
        .frame(minWidth: 50, minHeight: 42)
        .background {
            let plaque = RoundedRectangle(cornerRadius: AppTheme.Radius.sm + 1, style: .continuous)
            plaque.fill(isCritical ? AnyShapeStyle(AppTheme.lacquerDeep) : AnyShapeStyle(AppTheme.creamHighlight.gradient))
                .overlay(plaque.strokeBorder(AppTheme.goldGradient, lineWidth: 1.5))
                .shadow(color: .black.opacity(0.24), radius: 3, y: 2)
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: movesLeft)
        .phaseAnimator([false, true, false], trigger: movesLeft) { content, emphasized in
            content.scaleEffect(emphasized && !reduceMotion ? 1.08 : 1)
        } animation: { emphasized in
            guard !reduceMotion else { return nil }
            return emphasized ? .easeOut(duration: 0.08) : .spring(response: 0.22, dampingFraction: 0.58)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("MOVES")
        .accessibilityValue(Text("\(movesLeft)"))
    }
}

private struct HUDTimerPill: View {
    let secondsLeft: Int
    @ScaledMetric(relativeTo: .subheadline) private var textSize = 13

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "clock.fill")
            Text(String(format: "%02d:%02d", max(0, secondsLeft) / 60, max(0, secondsLeft) % 60))
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .font(.system(size: textSize, weight: .black, design: .rounded))
        .foregroundStyle(secondsLeft <= 10 ? Color.white : AppTheme.ink)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .frame(minHeight: 30)
        .background(Capsule().fill(secondsLeft <= 10 ? AnyShapeStyle(AppTheme.dangerGradient) : AnyShapeStyle(AppTheme.creamHighlight)))
        .overlay(Capsule().strokeBorder(.white.opacity(0.55), lineWidth: 1))
    }
}

