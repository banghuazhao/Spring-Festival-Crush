import SwiftUI
#if !targetEnvironment(macCatalyst)
import UIKit
#endif

struct SelectLevelView: View {
    @EnvironmentObject private var gameModel: GameModel
    @EnvironmentObject private var settingModel: SettingModel
    @EnvironmentObject private var themeModel: ThemeModel
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.gameReducedEffects) private var reducedEffects
    private var reduceMotion: Bool { systemReduceMotion || reducedEffects }
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorScheme) private var colorScheme

    @State private var presentLevelIsLocked = false
    @State private var presentOutOfLives = false
    @State private var selectedLevel: LevelRecord?
    @State private var levelToStart: Int?
    @State private var gameDismissalCount = 0
    @State private var celebration: VictorySummary?
    @State private var revealProgress: CGFloat = 1
    @State private var hasFocusedInitialLevel = false
    @State private var claimedChests = Set<Int>()
    @State private var openedChest: StarChestTrack.Chest?

    /// Progression wins over array order, including a fully completed chapter.
    static func initialFocusLevel(in records: [LevelRecord], unlockAll: Bool) -> Int? {
        records.filter { $0.isUnlocked || unlockAll }.map(\.number).max()
    }

    private var theme: ZodiacChapterTheme {
        ZodiacChapterTheme(zodiac: gameModel.zodiac?.zodiacType ?? .rat)
    }

    private var currentLevel: LevelRecord? {
        gameModel.currentLevelRecords.first { !$0.isComplete && ($0.isUnlocked || settingModel.unlockAllLevels) }
    }

    /// After clearing a chapter, recommend an unlocked level with stars still to earn.
    private var recommendedLevel: LevelRecord? {
        currentLevel
            ?? gameModel.currentLevelRecords.first { $0.stars < 3 && ($0.isUnlocked || settingModel.unlockAllLevels) }
            ?? gameModel.currentLevelRecords.first { $0.isUnlocked || settingModel.unlockAllLevels }
    }

    private var completedCount: Int {
        gameModel.currentLevelRecords.filter(\.isComplete).count
    }

    private var chapterStars: Int {
        gameModel.currentLevelRecords.reduce(0) { $0 + $1.stars }
    }

    private var chestTrack: StarChestTrack {
        StarChestTrack(levelCount: gameModel.currentLevelRecords.count)
    }

    private var canGoBack: Bool {
        selectedLevel == nil && openedChest == nil && !gameModel.shouldPresentGame
    }

    var body: some View {
        ZStack {
            ZodiacChapterScenery(theme: theme).ignoresSafeArea()

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        if dynamicTypeSize.isAccessibilitySize {
                            LivesHeaderView(tint: theme.accent)
                                .padding(.horizontal, AppTheme.Space.lg)
                                .padding(.vertical, AppTheme.Space.sm)
                        }
                        VStack(spacing: 10) {
                            ZodiacChapterHeader(
                                theme: theme,
                                completed: completedCount,
                                total: gameModel.currentLevelRecords.count,
                                stars: chapterStars
                            )

                            if !gameModel.currentLevelRecords.isEmpty {
                                Rectangle().fill(AppTheme.hairline).frame(height: 0.75)
                                StarChestTrackView(
                                    theme: theme,
                                    track: chestTrack,
                                    stars: chapterStars,
                                    claimed: claimedChests,
                                    open: openChest
                                )
                            }
                        }
                        .gameInset(padding: AppTheme.Space.md, radius: AppTheme.Radius.lg)
                        .overlay {
                            RoundedRectangle(cornerRadius: AppTheme.Radius.lg)
                                .strokeBorder(AppTheme.goldGradient.opacity(0.7), lineWidth: 1.5)
                        }
                        .shadow(color: theme.accent.opacity(0.2), radius: 7, y: 4)
                        .padding(.horizontal, AppTheme.Space.lg)
                        .padding(.top, AppTheme.Space.xs)
                        .padding(.bottom, AppTheme.Space.sm)

                        if gameModel.currentLevelRecords.isEmpty {
                            ContentUnavailableView("The trail is being built", systemImage: "sparkles", description: Text("New levels are on their way to \(theme.name)."))
                                .foregroundStyle(AppTheme.ink)
                                .padding(.vertical, 40)
                        } else {
                            ZodiacLevelTrail(
                                records: gameModel.currentLevelRecords,
                                currentLevel: currentLevel?.number,
                                unlockAll: settingModel.unlockAllLevels,
                                theme: theme,
                                celebratingLevel: celebration?.mapFocusLevel,
                                newlyUnlockedLevel: celebration?.newlyUnlockedLevel,
                                revealProgress: revealProgress,
                                select: selectLevel
                            )

                            if completedCount == gameModel.currentLevelRecords.count {
                                VStack(spacing: AppTheme.Space.xs) {
                                    Label("Chapter complete!", systemImage: "checkmark.seal.fill")
                                        .font(.subheadline.weight(.bold))
                                    Text("Replay your favorite levels and collect every star.")
                                        .font(.caption)
                                    Button("Back to Zodiac Map", systemImage: "map", action: { dismiss() })
                                        .buttonStyle(.gameSecondary(tint: theme.accent))
                                        .padding(.top, AppTheme.Space.sm)
                                }
                                .foregroundStyle(theme.accent)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, AppTheme.Space.xl)
                                .padding(.vertical, AppTheme.Space.lg)
                            }
                        }
                    }
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .onAppear {
                    // Resolve after the trail IDs have been laid out. Do this once per
                    // map visit, not on sheet dismissals or subsequent manual scrolling.
                    DispatchQueue.main.async {
                        guard !hasFocusedInitialLevel,
                              let number = Self.initialFocusLevel(
                                in: gameModel.currentLevelRecords,
                                unlockAll: settingModel.unlockAllLevels
                              ) else { return }
                        hasFocusedInitialLevel = true
                        // The first level is already within reach below the chapter overview.
                        if number > 1 {
                            proxy.scrollTo(number, anchor: .center)
                        }
                    }
                }
                .safeAreaInset(edge: .top, spacing: 0) {
                    chapterHUD
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if let recommendedLevel {
                        ZodiacChapterDock(
                            theme: theme,
                            levelNumber: recommendedLevel.number,
                            isComplete: recommendedLevel.isComplete,
                            locate: { locate(recommendedLevel.number, using: proxy) },
                            play: { selectLevel(recommendedLevel) }
                        )
                    }
                }
                .onChange(of: gameDismissalCount) { _, _ in
                    revealReturn(using: proxy)
                }
            }
        }
        .overlay {
            if let openedChest {
                StarChestRewardView(chest: openedChest) {
                    withAnimation(.easeOut(duration: 0.2)) { self.openedChest = nil }
                }
                .transition(.opacity)
                .zIndex(20)
            }
        }
        #if targetEnvironment(macCatalyst)
        .disabled(selectedLevel != nil || gameModel.shouldPresentGame)
        .accessibilityHidden(selectedLevel != nil || gameModel.shouldPresentGame)
        .allowsHitTesting(selectedLevel == nil && !gameModel.shouldPresentGame)
        // Keep gameplay in the active Mac window, just like its briefing. A
        // separate full-screen presentation can leave its SpriteKit surface
        // inactive while UIKit is still dispatching accessibility/mouse input.
        .overlay {
            if gameModel.shouldPresentGame {
                GeometryReader { geometry in
                    GameView(screenSize: geometry.size)
                }
                .background(Color.black)
                .ignoresSafeArea()
                .environmentObject(gameModel)
                .environmentObject(settingModel)
                .environmentObject(themeModel)
                .environment(\.gameReducedEffects, settingModel.reducedEffects)
                .accessibilityAddTraits(.isModal)
            }
        }
        .onChange(of: gameModel.shouldPresentGame) { _, isPresented in
            if !isPresented { gameDismissalCount += 1 }
        }
        #else
        .fullScreenCover(isPresented: $gameModel.shouldPresentGame, onDismiss: {
            gameDismissalCount += 1
        }) {
            GeometryReader { geometry in GameView(screenSize: geometry.size) }
                .environmentObject(gameModel)
                .environmentObject(settingModel)
                .environmentObject(themeModel)
                .environment(\.gameReducedEffects, settingModel.reducedEffects)
        }
        #endif
        #if targetEnvironment(macCatalyst)
        // Keep the briefing in the navigation hierarchy on Mac Catalyst so its
        // model and presentation state remain attached to the level map.
        .overlay {
            if let record = selectedLevel {
                PreLevelBoosterView(levelNumber: record.number, onClose: {
                    selectedLevel = nil
                    startPendingLevel()
                }) {
                    levelToStart = record.number
                }
                .environmentObject(gameModel)
                .environment(\.gameReducedEffects, settingModel.reducedEffects)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityAddTraits(.isModal)
            }
        }
        #else
        // Start only after sheet dismissal, avoiding overlapping UIKit presentations.
        .sheet(item: $selectedLevel, onDismiss: startPendingLevel) { record in
            PreLevelBoosterView(levelNumber: record.number, onClose: { selectedLevel = nil }) {
                levelToStart = record.number
            }
            .environmentObject(gameModel)
            .environment(\.gameReducedEffects, settingModel.reducedEffects)
        }
        .background {
            ChapterEdgeSwipe(isAllowed: canGoBack)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        #endif
        .toolbar(.hidden, for: .navigationBar)
        .tint(theme.accent)
        .gameNotice(isPresented: $presentLevelIsLocked, message: "Complete the previous level to unlock this one.", icon: "lock.fill", tint: theme.accent)
        .gameNotice(isPresented: $presentOutOfLives, message: "Out of lives. A new heart is on the way!", icon: "heart.slash.fill", tint: AppTheme.festivalRed)
        .onAppear {
            gameModel.refreshLives()
            claimedChests = StarChestStore.claimed(for: theme.zodiac)
            Task { await BackgroundMusicManager.shared.play(.chapter(theme.zodiac)) }
        }
        .onDisappear {
            // The briefing sheet and the game cover both cover this path without leaving it.
            guard !gameModel.shouldPresentGame, selectedLevel == nil, levelToStart == nil else { return }
            Task { await BackgroundMusicManager.shared.play(.journey) }
        }
    }

    private var chapterHUD: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                backButton
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                let frame = RoundedRectangle(cornerRadius: AppTheme.Radius.lg)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: AppTheme.Space.md) {
                        backButton
                        LivesHeaderView(tint: theme.accent)
                    }
                    VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
                        backButton
                        LivesHeaderView(tint: theme.accent)
                    }
                }
                .padding(AppTheme.Space.sm)
                .background(AppTheme.lacquerGradient, in: frame)
                .overlay(frame.strokeBorder(AppTheme.goldGradient, lineWidth: 1.5))
                .shadow(color: AppTheme.ink.opacity(0.28), radius: 5, y: 3)
            }
        }
        .padding(.horizontal, AppTheme.Space.lg)
        .padding(.vertical, AppTheme.Space.sm)
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
        .background {
            (colorScheme == .dark ? AppTheme.lacquerDeep : theme.sky)
                .ignoresSafeArea(edges: .top)
        }
    }

    private var backButton: some View {
        Button {
            HapticManager.buttonTap()
            dismiss()
        } label: {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    Label("Back to Zodiac Map", systemImage: "chevron.backward")
                        .font(.system(.headline, design: .rounded, weight: .heavy))
                        .padding(.horizontal, AppTheme.Space.md)
                        .padding(.vertical, AppTheme.Space.sm)
                } else {
                    Image(systemName: "chevron.backward")
                        .font(.system(size: 17, weight: .black))
                        .frame(width: 44)
                }
            }
            .foregroundStyle(AppTheme.ink)
            .frame(minHeight: 44)
            .background(AppTheme.goldGradient, in: Capsule())
            .overlay(Capsule().strokeBorder(AppTheme.creamHighlight.opacity(0.75), lineWidth: 1))
            .background(Capsule().fill(AppTheme.festivalGoldDark).offset(y: 3))
            .shadow(color: AppTheme.lacquerDeep.opacity(0.42), radius: 3, y: 2)
        }
        .buttonStyle(.gameIcon)
        .keyboardShortcut(.cancelAction)
        .disabled(!canGoBack)
        .accessibilityLabel("Back to Zodiac Map")
        .accessibilityIdentifier("chapter-back")
    }

    /// Grants the chest once; the store refuses a second claim for the same chest.
    private func openChest(_ chest: StarChestTrack.Chest) {
        guard chapterStars >= chest.threshold,
              StarChestStore.markClaimed(chest.index, for: theme.zodiac) else { return }
        gameModel.grant(chest.reward)
        claimedChests = StarChestStore.claimed(for: theme.zodiac)
        withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.75)) {
            openedChest = chest
        }
    }

    private func selectLevel(_ record: LevelRecord) {
        guard record.isUnlocked || settingModel.unlockAllLevels else {
            HapticManager.locked()
            presentLevelIsLocked = true
            return
        }
        gameModel.refreshLives()
        guard gameModel.canPlay else {
            HapticManager.locked()
            presentOutOfLives = true
            return
        }
        HapticManager.buttonTap()
        celebration = nil
        levelToStart = nil
        gameModel.resetBoostersForNewAttempt()
        selectedLevel = record
    }

    private func startPendingLevel() {
        guard let levelNumber = levelToStart else { return }
        levelToStart = nil
        gameModel.selectLevel(levelNumber)
        gameModel.shouldPresentGame = true
    }

    private func locate(_ number: Int, using proxy: ScrollViewProxy) {
        withAnimation(reduceMotion ? nil : .spring(response: 0.6, dampingFraction: 0.86)) {
            proxy.scrollTo(number, anchor: .center)
        }
    }

    private func revealReturn(using proxy: ScrollViewProxy) {
        guard let receipt = gameModel.takeTrailCelebration(), receipt.level >= 1 else {
            if let recommendedLevel { locate(recommendedLevel.number, using: proxy) }
            return
        }
        celebration = receipt
        revealProgress = reduceMotion ? 1 : 0
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35), completionCriteria: .logicallyComplete) {
            proxy.scrollTo(receipt.mapFocusLevel, anchor: .center)
        } completion: {
            guard celebration?.id == receipt.id, !gameModel.shouldPresentGame else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.65)) {
                revealProgress = 1
            }
            HapticManager.levelWin()
        }
    }
}

#if !targetEnvironment(macCatalyst)
/// Keep the native interactive pop while the chapter's custom HUD hides the system bar.
private struct ChapterEdgeSwipe: UIViewControllerRepresentable {
    let isAllowed: Bool

    func makeUIViewController(context: Context) -> Controller {
        Controller()
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.isAllowed = isAllowed
    }

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        var isAllowed = true
        private weak var popGesture: UIGestureRecognizer?
        private weak var previousDelegate: (any UIGestureRecognizerDelegate)?
        private var wasEnabled = false

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let gesture = navigationController?.interactivePopGestureRecognizer,
                  gesture.delegate !== self else { return }
            popGesture = gesture
            previousDelegate = gesture.delegate
            wasEnabled = gesture.isEnabled
            gesture.delegate = self
            gesture.isEnabled = true
        }

        override func viewDidDisappear(_ animated: Bool) {
            super.viewDidDisappear(animated)
            guard let gesture = popGesture, gesture.delegate === self else { return }
            gesture.delegate = previousDelegate
            gesture.isEnabled = wasEnabled
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard isAllowed, let navigationController,
                  navigationController.viewControllers.count > 1,
                  navigationController.transitionCoordinator == nil,
                  navigationController.presentedViewController == nil else { return false }
            return sequence(first: self as UIViewController, next: { $0.parent })
                .contains { $0 === navigationController.topViewController }
        }
    }
}
#endif
