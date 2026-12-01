//
// Pre-level booster purchase sheet, shown before a level starts.
//

import SwiftUI

struct PreLevelBoosterView: View {
    @EnvironmentObject var gameModel: GameModel
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.gameReducedEffects) private var reducedEffects
    private var reduceMotion: Bool { systemReduceMotion || reducedEffects }
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .caption) private var boosterTitleHeight: CGFloat = 30

    let levelNumber: Int
    let onClose: () -> Void
    let onStart: () -> Void

    /// Premium includes +5 moves on every level, so it starts selected; players can still turn it off.
    @State private var buyExtraMoves = PremiumStore.shared.isPremium
    @State private var buyHammer = false
    @State private var buySwap = false
    @State private var previewLevel: Level?
    @State private var showInsufficientCoins = false
    @State private var isStarting = false

    private var theme: ZodiacChapterTheme {
        ZodiacChapterTheme(zodiac: gameModel.zodiac?.zodiacType ?? .rat)
    }

    /// Read only the selected chapter's saved result; uncompleted levels have no best yet.
    private var savedBestStars: Int? {
        guard let zodiac = gameModel.zodiac,
              let record = gameModel.currentLevelRecords.first(where: {
                  $0.number == levelNumber && $0.zodiacRecord.zodiacType == zodiac.zodiacType && $0.isComplete
              }) else { return nil }
        return min(3, max(0, record.stars))
    }

    /// Coins already committed by the current selection. Affordability has to be judged
    /// against this, not against the raw balance: with 30 coins both boosters look
    /// individually affordable, so selecting both used to charge for the first and then
    /// silently drop the second at Start — the player paid and got nothing.
    private var selectedCost: Int {
        guard !gameModel.isPremium else { return 0 }
        return (buyExtraMoves ? GameModel.extraMovesBoosterCost : 0)
            + (buyHammer ? GameModel.hammerBoosterCost : 0)
            + (buySwap ? GameModel.swapBoosterCost : 0)
    }

    private var coinsRemaining: Int {
        gameModel.coins - selectedCost
    }

    private var usesListLayout: Bool { dynamicTypeSize >= .xxLarge }

    var body: some View {
        ZStack {
            ZodiacChapterScenery(theme: theme).ignoresSafeArea()

            ScrollView {
                VStack(spacing: AppTheme.Space.md) {
                    if let previewLevel, let zodiac = gameModel.zodiac {
                        LevelBriefingView(level: previewLevel, levelNumber: levelNumber, zodiac: zodiac,
                                          theme: theme, savedBestStars: savedBestStars)
                    } else {
                        Text("This level is unavailable. Please return to the trail.")
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.ink)
                            .frame(maxWidth: .infinity)
                            .gameInset(padding: AppTheme.Space.lg)
                    }

                    boosters
                }
                .padding(.horizontal, AppTheme.Space.lg)
                .padding(.top, AppTheme.Space.xs)
                .padding(.bottom, AppTheme.Space.md)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .safeAreaInset(edge: .bottom, spacing: 0) { startBar }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(28)
        .task(id: levelNumber) {
            guard let zodiac = gameModel.zodiac else { return }
            previewLevel = Level(filename: "\(zodiac.zodiacType.name)_Level_\(levelNumber)")
        }
        .gameNotice(isPresented: $showInsufficientCoins, message: "Not enough coins for this selection.", icon: "circle.fill", tint: theme.accent)
    }

    private var header: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle().fill(AppTheme.creamHighlight.gradient)
                Circle().strokeBorder(AppTheme.goldGradient, lineWidth: 2)
                ZodiacJourneyPortrait(zodiac: theme.zodiac, size: 30)
            }
            .frame(width: 40, height: 40)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 0) {
                Text(theme.name)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.ink.opacity(0.74))
                    .fixedSize(horizontal: false, vertical: true)
                Text("Level \(levelNumber)")
                    .textCase(dynamicTypeSize.isAccessibilitySize ? nil : .uppercase)
                    .font(.system(dynamicTypeSize.isAccessibilitySize ? .title3 : .title2, design: .rounded, weight: .black))
                    .foregroundStyle(AppTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            .layoutPriority(1)

            Spacer(minLength: 0)

            GameStatPill(systemImage: "circle.inset.filled", value: coinsRemaining.formatted(), tint: AppTheme.festivalGoldDark)
                .fixedSize(horizontal: true, vertical: false)
                .contentTransition(.numericText())
                .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.7), value: coinsRemaining)
                .accessibilityLabel(Text("\(coinsRemaining) coins"))

            Button("Close", systemImage: "xmark", action: onClose)
                .labelStyle(.iconOnly)
                .font(.system(size: 14, weight: .black))
                .foregroundStyle(theme.accent)
                .frame(width: 34, height: 34)
                .background(AppTheme.paper, in: Circle())
                .overlay(Circle().strokeBorder(AppTheme.hairline, lineWidth: 1))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
                .buttonStyle(.gameIcon)
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("level-briefing-close")
        }
        .padding(.leading, AppTheme.Space.lg)
        .padding(.trailing, AppTheme.Space.md)
        .padding(.top, AppTheme.Space.lg)
        .padding(.bottom, AppTheme.Space.xs)
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity)
        .background(theme.sky)
    }

    private var boosters: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            HStack(spacing: AppTheme.Space.sm) {
                GameSectionLabel("CHOOSE YOUR BOOSTERS")
                    .fixedSize(horizontal: false, vertical: true)

                HelpTipButton(size: 17, tint: theme.accent) {
                    HelpTipRow(Text("More room to make a comeback"), systemImage: "plus.circle.fill", tint: theme.accent)
                    HelpTipRow(Text("Clear any one tile"), systemImage: "hammer.fill", tint: theme.accent)
                    HelpTipRow(Text("Swap any two tiles, no match needed"), systemImage: "arrow.left.arrow.right", tint: theme.accent)
                }

                Spacer(minLength: 0)
                if !dynamicTypeSize.isAccessibilitySize {
                    rewardedCoins(compact: true)
                }
            }

            if dynamicTypeSize.isAccessibilitySize {
                rewardedCoins(compact: false)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: AppTheme.Space.sm),
                                     count: usesListLayout ? 1 : 3), spacing: AppTheme.Space.sm) {
                boosterOptions
            }
        }
    }

    private func rewardedCoins(compact: Bool) -> some View {
        RewardedAdButton(title: String(localized: "Watch Ad · +\(GameModel.rewardedCoinsAmount) coins"),
                        systemImage: "play.rectangle.fill", expandsForLargeText: true,
                        compactLabel: compact ? "+\(GameModel.rewardedCoinsAmount)" : nil) {
            gameModel.grantRewardedCoins()
        }
    }

    private var startBar: some View {
        VStack(spacing: AppTheme.Space.xs) {
            if selectedCost > 0 {
                Text("Total: \(selectedCost) coins")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppTheme.ink)
                    .multilineTextAlignment(.center)
                    .contentTransition(.numericText())
            }
            Button(action: startLevel) {
                Label("Let's Play", systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.gameGold)
            .disabled(previewLevel == nil || isStarting)
            .opacity(previewLevel == nil ? 0.5 : 1)
            .keyboardShortcut(.defaultAction)
            .accessibilityIdentifier("level-briefing-start")
        }
        .padding(.horizontal, AppTheme.Space.lg)
        .padding(.top, AppTheme.Space.sm)
        .padding(.bottom, AppTheme.Space.xs)
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity)
        .background {
            Rectangle()
                .fill(AppTheme.creamHighlight)
                .ignoresSafeArea(edges: .bottom)
                .overlay(alignment: .top) { Rectangle().fill(AppTheme.hairline).frame(height: 0.75) }
        }
    }

    private func startLevel() {
        guard previewLevel != nil, !isStarting else { return }
        guard gameModel.coins >= selectedCost else {
            HapticManager.locked()
            showInsufficientCoins = true
            return
        }
        isStarting = true
        HapticManager.buttonTap()
        if buyExtraMoves { gameModel.applyExtraMovesBooster() }
        if buyHammer { gameModel.applyHammerBooster() }
        if buySwap { gameModel.applySwapBooster() }
        onStart()
        onClose()
    }

    @ViewBuilder
    private var boosterOptions: some View {
        boosterOption(icon: "plus.circle.fill",
                      title: String(localized: "+\(GameModel.extraMovesBoosterAmount) Moves"),
                      detail: "More room to make a comeback",
                      cost: gameModel.isPremium ? 0 : GameModel.extraMovesBoosterCost,
                      isSelected: $buyExtraMoves) {
            HStack(spacing: AppTheme.Space.xs) {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.caption2.weight(.black))
                    .foregroundStyle(theme.accent)
                PictoTag(text: "+\(GameModel.extraMovesBoosterAmount)", tint: Color(UIColor(hex: 0x1A7350)), size: 11)
            }
        }
        boosterOption(icon: "hammer.fill", imageName: "HammerBoosterIcon",
                      title: "Festival Hammer", detail: "Clear any one tile",
                      cost: GameModel.hammerBoosterCost, isSelected: $buyHammer, isIncluded: gameModel.isPremium) {
            HStack(spacing: 3) {
                PictoTile(asset: "dumpling", size: 18)
                PictoArrow(size: 9)
                PictoClear(size: 18)
            }
        }
        boosterOption(icon: "arrow.left.arrow.right", imageName: "SwapBoosterIcon",
                      title: "Ruyi Swap", detail: "Swap any two tiles, no match needed",
                      cost: GameModel.swapBoosterCost, isSelected: $buySwap, isIncluded: gameModel.isPremium) {
            HStack(spacing: 3) {
                PictoTile(asset: "redPocket", size: 18)
                PictoArrow(systemName: "arrow.left.arrow.right", size: 9)
                PictoTile(asset: "lantern", size: 18)
            }
        }
    }

    private func boosterOption<Diagram: View>(
        icon: String,
        imageName: String? = nil,
        title: String,
        detail: String,
        cost: Int,
        isSelected: Binding<Bool>,
        isIncluded: Bool = false,
        @ViewBuilder diagram: () -> Diagram
    ) -> some View {
        // Already-selected rows stay tappable so a selection can always be undone.
        let affordable = isIncluded || isSelected.wrappedValue || coinsRemaining >= cost
        let isChosen = isIncluded || isSelected.wrappedValue
        return Button {
            // Premium tools are always on, so there is nothing to choose.
            guard !isIncluded else { return }
            guard affordable else {
                HapticManager.locked()
                showInsufficientCoins = true
                return
            }
            HapticManager.buttonTap()
            isSelected.wrappedValue.toggle()
        } label: {
            let art = boosterArtwork(icon: icon, imageName: imageName, affordable: affordable)
            let price = boosterPrice(cost: cost, isIncluded: isIncluded, affordable: affordable)
            let name = Text(LocalizedStringKey(title))
                .font(.caption.weight(.heavy))
                .fixedSize(horizontal: false, vertical: true)
            Group {
                if usesListLayout {
                    HStack(alignment: .top, spacing: AppTheme.Space.sm) {
                        art
                        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                            name
                            Text(LocalizedStringKey(detail))
                                .font(.caption)
                                .foregroundStyle(AppTheme.ink.opacity(0.8))
                                .fixedSize(horizontal: false, vertical: true)
                            price
                        }
                        Spacer(minLength: 0)
                        boosterStatus(isChosen: isChosen, affordable: affordable, isIncluded: isIncluded)
                    }
                } else {
                    VStack(spacing: AppTheme.Space.xs) {
                        art
                        name
                            .multilineTextAlignment(.center)
                            .frame(minHeight: boosterTitleHeight)
                        diagram()
                            .frame(height: 20)
                            .accessibilityHidden(true)
                        price
                    }
                    .frame(maxWidth: .infinity)
                    .overlay(alignment: .topTrailing) {
                        boosterStatus(isChosen: isChosen, affordable: affordable, isIncluded: isIncluded)
                    }
                }
            }
            .foregroundStyle(AppTheme.ink)
            .padding(AppTheme.Space.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect(cornerRadius: AppTheme.Radius.md))
        }
        .buttonStyle(BoosterButtonStyle(isChosen: isChosen, tint: theme.accent))
        .disabled(isIncluded)
        .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.65), value: isSelected.wrappedValue)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(cost == 0 || isIncluded
            ? Text("\(String(localized: String.LocalizationValue(title))). \(String(localized: String.LocalizationValue(detail)))")
            : Text("\(String(localized: String.LocalizationValue(title))), \(cost) coins. \(String(localized: String.LocalizationValue(detail)))"))
        .accessibilityValue(isIncluded ? Text("Included with Premium")
            : (isSelected.wrappedValue ? Text("Selected") : (affordable ? Text("Not selected") : Text("Not enough coins"))))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private func boosterArtwork(icon: String, imageName: String?, affordable: Bool) -> some View {
        Group {
            if let imageName {
                Image(imageName).resizable().scaledToFit()
            } else {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .black))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(affordable ? theme.gradient : AppTheme.neutralGradient, in: Circle())
            }
        }
        .frame(width: 40, height: 40)
        .accessibilityHidden(true)
    }

    private func boosterPrice(cost: Int, isIncluded: Bool, affordable: Bool) -> some View {
        Group {
            if isIncluded {
                Image(systemName: "infinity")
            } else if cost == 0 {
                Text("FREE")
            } else {
                Label {
                    Text(cost, format: .number).monospacedDigit()
                } icon: {
                    Image(systemName: "circle.inset.filled")
                        .foregroundStyle(AppTheme.festivalGoldDark)
                }
                .labelStyle(.titleAndIcon)
            }
        }
        .font(.system(.caption, design: .rounded, weight: .bold))
        .foregroundStyle(AppTheme.ink.opacity(affordable ? 1 : 0.76))
        .padding(.horizontal, AppTheme.Space.sm)
        .padding(.vertical, AppTheme.Space.xxs)
        .background(AppTheme.cream, in: Capsule())
        .overlay(Capsule().strokeBorder(AppTheme.hairline, lineWidth: 1))
    }

    private func boosterStatus(isChosen: Bool, affordable: Bool, isIncluded: Bool) -> some View {
        Image(systemName: isIncluded ? "checkmark.seal.fill" : isChosen ? "checkmark.circle.fill" : affordable ? "circle" : "lock.fill")
            .font(.caption.weight(.bold))
            .foregroundStyle(isChosen ? theme.accent : AppTheme.ink.opacity(0.48))
            .accessibilityHidden(true)
    }
}

private struct BoosterButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.gameReducedEffects) private var reducedEffects

    let isChosen: Bool
    let tint: Color

    func makeBody(configuration: Configuration) -> some View {
        let reduceMotion = systemReduceMotion || reducedEffects
        let face = RoundedRectangle(cornerRadius: AppTheme.Radius.md)
        let pressed = configuration.isPressed

        return configuration.label
            .background {
                face.fill(.linearGradient(
                    colors: [AppTheme.creamHighlight, isChosen ? AppTheme.festivalGold : AppTheme.cream],
                    startPoint: .top, endPoint: .bottom
                ))
            }
            .overlay(face.strokeBorder(isChosen ? tint : AppTheme.hairline, lineWidth: isChosen ? 2 : 1))
            .brightness(pressed ? -0.06 : 0)
            .offset(y: pressed && !reduceMotion ? 3 : 0)
            .background(face.fill(tint.opacity(isChosen ? 0.68 : 0.32)).offset(y: 4))
            .padding(.bottom, 4)
            .animation(reduceMotion ? nil : .spring(response: 0.21, dampingFraction: 0.7), value: pressed)
    }
}
