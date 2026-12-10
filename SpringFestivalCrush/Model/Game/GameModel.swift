//
// Created by Banghua Zhao on 18/08/2024
// Copyright Apps Bay Limited. All rights reserved.
//

import Combine
import SwiftData
import SwiftUI

@MainActor
class GameModel: ObservableObject {
    @Published var zodiacRecords: [ZodiacRecord] = []
    @AppStorage("firstLaunch") var firstLaunch = true
    @AppStorage("hasSeenTutorial") var hasSeenTutorial = false
    @Published var isTutorialHintActive: Bool = false
    @Published private(set) var bossStatus: BossEncounter?
    private var bossTurnPending = false
    private var modelContext: ModelContext?
    private var premiumObserver: AnyCancellable?

    init() {
        // Lives, tools and result screens all read Premium through this model.
        premiumObserver = PremiumStore.shared.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }
    }

    // MARK: - Premium
    var isPremium: Bool { PremiumStore.shared.isPremium }
    var canPlay: Bool { isPremium || lives > 0 }
    var canUseShuffle: Bool { isPremium || shuffleCharges > 0 }
    var canUseHammer: Bool { isPremium || hammerCharges > 0 }
    var canUseSwap: Bool { isPremium || swapCharges > 0 }

    // MARK: - Lives / energy
    static let maxLives = 10
    static let lifeRegenInterval: TimeInterval = 30 * 60 // 30 minutes per life
    @AppStorage("lives") var lives: Int = GameModel.maxLives
    @AppStorage("lastLifeLostTimestamp") private var lastLifeLostTimestamp: Double = 0
    @Published var livesRefreshTick: Int = 0 // bumped every second while a lives countdown is on screen

    /// Recomputes how many lives should have regenerated since lives last dropped below max.
    /// Call on app foreground and whenever the level-select screen appears.
    func refreshLives() {
        guard lives < Self.maxLives, lastLifeLostTimestamp > 0 else { return }
        let now = Date().timeIntervalSince1970
        let elapsed = now - lastLifeLostTimestamp
        let regenerated = Int(elapsed / Self.lifeRegenInterval)
        guard regenerated > 0 else { return }
        lives = min(Self.maxLives, lives + regenerated)
        if lives >= Self.maxLives {
            lastLifeLostTimestamp = 0
        } else {
            lastLifeLostTimestamp += Double(regenerated) * Self.lifeRegenInterval
        }
    }

    /// Called once per second while a lives countdown is on screen. `timeUntilNextLife` is a
    /// computed property, so bumping this @Published counter is what makes SwiftUI re-render
    /// the countdown text every second instead of only when `lives` itself changes.
    func tickLivesCountdown() {
        livesRefreshTick += 1
        refreshLives()
    }

    /// Spends one life when a level attempt is lost (out of moves). Starting or replaying a
    /// level does NOT cost a life — only failing one does. Safe to call unconditionally.
    private func loseLifeOnFailure() {
        guard !isPremium, lives > 0 else { return }
        lives -= 1
        if lastLifeLostTimestamp == 0 {
            lastLifeLostTimestamp = Date().timeIntervalSince1970
        }
    }

    /// Seconds until the next life regenerates, or 0 if lives are already full.
    var timeUntilNextLife: TimeInterval {
        guard lives < Self.maxLives, lastLifeLostTimestamp > 0 else { return 0 }
        let elapsed = Date().timeIntervalSince1970 - lastLifeLostTimestamp
        let remainder = Self.lifeRegenInterval - elapsed.truncatingRemainder(dividingBy: Self.lifeRegenInterval)
        return max(0, remainder)
    }

    // MARK: - Rewarded video grants
    static let rewardedCoinsAmount = 40

    /// Grants the reward for watching a rewarded video to refill one life.
    func grantRewardedLife() {
        guard lives < Self.maxLives else { return }
        lives += 1
        if lives >= Self.maxLives {
            lastLifeLostTimestamp = 0
        }
    }

    /// Grants the reward for watching a rewarded video for coins.
    func grantRewardedCoins() {
        coins += Self.rewardedCoinsAmount
    }

    enum Command {
        case setupLayers
        case setupTiles
        case setUserInteraction(Bool)
        case showTutorialHint(Swap)
        case hideTutorialHint
        // Apply board overlays after a batch of clears or a guardian turn.
        case refreshOverlays
        case onChocolateSpread(Symbol)
        case onGoalProgress([GoalProgress])
        case onCascade(Int)
        case onBossHit(Int)
        case onBossAttack(BossConfiguration.Kind)
        case onFinaleBegin(Int)
    }

    enum CommandAsync {
        case setupSymbols(Set<Symbol>)
        case onValidSwap(Swap)
        case onInvalidSwap(Swap)
        case onMatchedSymbols(Set<Chain>)
        case onCreatingSpecialSymbols([Symbol])
        case onFallingSymbols([[Symbol]])
        case onNewSprites([[Symbol]])
        case onEnhanceSymbols([Symbol])
        case onIngredientsCollected([Symbol])
        case onGameBegin
        case onGameOver
        case shuffle(Set<Symbol>)
        case onHammerImpact(Symbol)
        case onFreeSwap(Swap)
    }

    enum GameState {
        case notStart
        case loading
        case inProgress
        case finishing
        /// Out of moves or time, waiting for the player to accept or decline a continue.
        case offeringContinue
        case lose
        case win
    }

    /// Why the current attempt ended, so the failure screen can name the actual cause
    /// instead of always claiming the player ran out of moves.
    enum LoseReason {
        case outOfMoves
        case outOfTime

        var title: String {
            switch self {
            case .outOfMoves: String(localized: "OUT OF MOVES")
            case .outOfTime: String(localized: "TIME'S UP")
            }
        }

        var icon: String {
            switch self {
            case .outOfMoves: "flag.checkered"
            case .outOfTime: "clock.badge.exclamationmark.fill"
            }
        }
    }

    @Published var gameState: GameState = .notStart
    @Published private(set) var loseReason: LoseReason = .outOfMoves
    @Published private(set) var continueOffer: ContinueOffer?
    private var continuesUsed = 0
    private var deferredBossAdvance = false
    private var initialGoalPieces = 0
    /// Latest boss reaction for the HUD avatar; the id changes on every event.
    @Published private(set) var bossEvent: BossEvent?
    @AppStorage("lifetimeLevelWins") private(set) var lifetimeLevelWins = 0

    @Published var shouldPresentGame: Bool = false
    var isWorkshopPresented = false
    private(set) var workshopPractice: PowerUpPractice?
    private var activatedWorkshopCombination: PowerUpCombination?
    #if DEBUG
    @Published var shouldPresentDebugDemo: Bool = false
    private var debugDemoFilename: String?
    private var debugDemoCombination: PowerUpCombination?
    #endif

    @Published var currentLevel: Int = 0
    @Published var movesLeft: Int = 0
    @Published var score: Int = 0
    // Sample the saved timer preference at setup. It stays fixed until a new attempt.
    @Published private(set) var attemptTimerMode: TimedLevelTimerMode = .standard
    // Nil for ordinary moves-only levels and attempts started with the Untimed setting.
    @Published var secondsLeft: Int?

    // MARK: - Boosters & currency
    @AppStorage("coins") var coins: Int = 100
    @Published var pendingExtraMoves: Int = 0
    @Published private(set) var hammerCharges = UserDefaults.standard.integer(forKey: "hammerCharges") {
        didSet { UserDefaults.standard.set(hammerCharges, forKey: "hammerCharges") }
    }
    @Published private(set) var shuffleCharges = UserDefaults.standard.object(forKey: "shuffleCharges") as? Int ?? 3 {
        didSet { UserDefaults.standard.set(shuffleCharges, forKey: "shuffleCharges") }
    }
    /// Ruyi Swap charges. New players start with two so they discover the tool naturally.
    @Published private(set) var swapCharges = UserDefaults.standard.object(forKey: "swapCharges") as? Int ?? 2 {
        didSet { UserDefaults.standard.set(swapCharges, forKey: "swapCharges") }
    }
    @Published private(set) var isResolvingBoard = false
    @Published var toolNotice: String?
    @Published private(set) var victorySummary: VictorySummary?
    private var pendingTrailCelebration: VictorySummary?
    private var pendingCardReveal: ChineseZodiac?
    private var attemptID = UUID()

    private func isCurrentAttempt(_ id: UUID) -> Bool {
        attemptID == id && !Task.isCancelled
    }
    @Published var hammerModeActive: Bool = false {
        didSet { if hammerModeActive { swapModeActive = false } }
    }
    @Published var swapModeActive: Bool = false {
        didSet { if swapModeActive { hammerModeActive = false } }
    }
    static let extraMovesBoosterCost = 20
    static let extraMovesBoosterAmount = 5
    static let hammerBoosterCost = 30
    static let swapBoosterCost = 25
    private static let levelWinCoinReward = 15

    var level: Level!
    private(set) var cascadeDepth = 0
    var zodiac: Zodiac!
    var currentZodiacRecord: ZodiacRecord?
    var currentLevelRecords = [LevelRecord]()
    var currentLevelRecord: LevelRecord?
    var screenSize = UIScreen.main.bounds.size

    var invokeCommand: ((Command) -> Void)?
    var invokeCommandAsync: (@MainActor (CommandAsync) async -> Void)?

    var numColumns: Int {
        level.numColumns
    }

    var numRows: Int {
        level.numRows
    }

    var gameBackground: String {
        zodiac.gameBackground
    }

    var tileSize: CGSize {
        calculateTileSize(screenSize: screenSize)
    }

    @MainActor
    func initializeRecords(modelContext: ModelContext) {
        self.modelContext = modelContext
        var newZodiacRecords = [ZodiacRecord]()
        var savedRecords: [ZodiacRecord]?
        if !firstLaunch {
            do {
                savedRecords = try modelContext.fetch(FetchDescriptor<ZodiacRecord>())
            } catch {
                print("Failed to fetch ZodiacRecords: \(error)")
            }
        }
        // A later launch with an empty store (saved progress could not be opened, so the game
        // runs in memory) is set up like a first launch, so the map always has a level to play.
        // A failed fetch is not, so saved records are never duplicated.
        if firstLaunch || savedRecords?.isEmpty == true {
            for zodiac in Zodiac.all {
                let zodiacRecord = ZodiacRecord(
                    zodiacType: zodiac.zodiacType,
                    isUnlocked: zodiac.zodiacType == .rat
                )

                modelContext.insert(zodiacRecord)
                newZodiacRecords.append(zodiacRecord)

                if zodiac.numLevels > 0 {
                    for i in 1 ... zodiac.numLevels {
                        let levelRecord = LevelRecord(
                            number: i,
                            isUnlocked: i == 1,
                            zodiacRecord: zodiacRecord
                        )
                        modelContext.insert(levelRecord)
                        zodiacRecord.levelRecords.append(levelRecord)
                    }
                }
            }
            do {
                try modelContext.save()
            } catch {
                print(error)
            }
            firstLaunch = false
            zodiacRecords = newZodiacRecords
        } else {
            if let savedRecords { zodiacRecords = savedRecords }
            reconcileNewLevels(modelContext: modelContext)
        }
        zodiacRecords.sort { $0.zodiacType.rawValue < $1.zodiacType.rawValue }
    }

    func selectZodiac(_ zodiacRecord: ZodiacRecord) {
        zodiac = Zodiac.all.first { $0.zodiacType == zodiacRecord.zodiacType }
        currentZodiacRecord = zodiacRecord
        currentLevelRecords = zodiacRecord.levelRecords.sorted { $0.number < $1.number }
    }

    /// Whether the player has reached this level on the trail, i.e. it's open to play.
    func hasReached(_ level: LevelRef) -> Bool {
        guard let zodiacRecord = zodiacRecords.first(where: { $0.zodiacType == level.zodiac }),
              zodiacRecord.isUnlocked else { return false }
        return zodiacRecord.levelRecords.contains { $0.number == level.number && $0.isUnlocked }
    }

    func createLevelTargetDatas() -> [LevelTargetData] {
        level.levelGoal.levelTarget.getLevelTargetDatas(gameZodiac: zodiac)
    }

    private func calculateTileSize(screenSize: CGSize) -> CGSize {
        // Let the board be the focal point, while reserving room for the HUD/dock.
        let size: CGFloat = Constants.isIPhone ? 48 : 64
        let playgroundWidth = screenSize.width - 20 * 2
        let hudReserve: CGFloat = level.boss == nil ? 360 : 390
        let stationReserve: CGFloat = level.boss != nil && !level.deliveryStations.isEmpty ? 32 : 0
        let playgroundHeight = max(120, screenSize.height - hudReserve - stationReserve)
        let minSymbolWidth = playgroundWidth / CGFloat(numColumns)
        let minSymbolHeight = playgroundHeight / CGFloat(numRows)
        let minSymbolSize = min(minSymbolWidth, minSymbolHeight)

        let minSize = min(size, minSymbolSize)

        return CGSize(width: minSize, height: minSize)
    }

    @MainActor
    func selectLevel(_ selectedLevel: Int) {
        attemptID = UUID()
        cascadeDepth = 0
        gameState = .loading
        victorySummary = nil
        pendingTrailCelebration = nil
        currentLevel = selectedLevel
        level = Level(filename: "\(zodiac.zodiacType.name)_Level_\(selectedLevel)")
        currentLevelRecord = currentZodiacRecord?.levelRecords.first { $0.number == selectedLevel }
    }

    func prepareWorkshop(_ practice: PowerUpPractice) {
        attemptID = UUID()
        workshopPractice = practice
        activatedWorkshopCombination = nil
        resetBoostersForNewAttempt()
        zodiac = Zodiac.all[ChineseZodiac.rat.rawValue]
        currentLevel = -1
        level = practice.makeLevel()
        gameState = .loading
    }

    /// Extra moves and targeting are per-attempt; earned tool inventory carries over.
    func resetBoostersForNewAttempt() {
        pendingExtraMoves = 0
        hammerModeActive = false
        swapModeActive = false
        isResolvingBoard = false
        toolNotice = nil
        isTutorialHintActive = false
        cascadeDepth = 0
    }

    /// Applies a purchased "+moves" booster to the level about to start. Call before `selectLevel`.
    func applyExtraMovesBooster() {
        guard isPremium || coins >= Self.extraMovesBoosterCost else { return }
        if !isPremium { coins -= Self.extraMovesBoosterCost }
        pendingExtraMoves += Self.extraMovesBoosterAmount
    }

    /// Applies a purchased hammer charge to the level about to start. Call before `selectLevel`.
    func applyHammerBooster() {
        guard !isPremium, coins >= Self.hammerBoosterCost else { return }
        coins -= Self.hammerBoosterCost
        hammerCharges += 1
    }

    /// Applies a purchased Ruyi Swap charge to the level about to start. Call before `selectLevel`.
    func applySwapBooster() {
        guard !isPremium, coins >= Self.swapBoosterCost else { return }
        coins -= Self.swapBoosterCost
        swapCharges += 1
    }

    func grantRewardedShuffle() { shuffleCharges += 1 }
    func grantRewardedHammer() { hammerCharges += 1 }
    func grantRewardedSwap() { swapCharges += 1 }

    /// Adds a daily envelope, star chest or other reward bundle to the saved inventory.
    func grant(_ reward: RewardBundle) {
        coins += reward.coins
        shuffleCharges += reward.shuffles
        hammerCharges += reward.hammers
        swapCharges += reward.swaps
        if reward.lives > 0 {
            for _ in 0 ..< reward.lives { grantRewardedLife() }
        }
    }

    @MainActor
    func setupNewGame() async {
        guard gameState == .loading else { return }
        let attempt = attemptID
        loseReason = .outOfMoves
        continueOffer = nil
        continuesUsed = 0
        deferredBossAdvance = false
        bossEvent = nil
        movesLeft = level.maximumMoves + pendingExtraMoves
        pendingExtraMoves = 0
        score = 0
        attemptTimerMode = .saved
        secondsLeft = attemptTimerMode.seconds(for: level.timeLimit)
        bossStatus = level.boss
        bossTurnPending = false
        initialGoalPieces = remainingGoalPieces
        invokeCommand?(.setupLayers)
        invokeCommand?(.setupTiles)
        let newSymbols = workshopPractice.map { level.dealWorkshopOpening($0) } ?? level.shuffle()
        await invokeCommandAsync?(.setupSymbols(newSymbols))
        guard isCurrentAttempt(attempt) else { return }
        invokeCommand?(.refreshOverlays)
        await invokeCommandAsync?(.onGameBegin)
        guard isCurrentAttempt(attempt) else { return }
        gameState = .inProgress
        maybeShowTutorial()
        invokeCommand?(.setUserInteraction(true))
    }

    /// Called once per second by the UI while a timed level is in progress.
    @MainActor
    func tickTimer() {
        guard gameState == .inProgress, var remaining = secondsLeft, remaining > 0 else { return }
        remaining -= 1
        secondsLeft = remaining
        // Let a move already in flight settle before deciding win versus timeout.
        if remaining == 0 && !isResolvingBoard {
            let attempt = attemptID
            Task { @MainActor in
                guard isCurrentAttempt(attempt) else { return }
                await handleGameLose(reason: .outOfTime)
            }
        }
    }

    /// Clears the tapped tile after a short impact cue, at no move cost.
    @MainActor
    func useHammer(atColumn column: Int, row: Int) async {
        guard gameState == .inProgress, !isResolvingBoard,
              hammerModeActive, canUseHammer else { return }
        guard let chain = level.useHammer(atColumn: column, row: row) else {
            if (0..<level.numColumns).contains(column), (0..<level.numRows).contains(row),
               let piece = level.symbol(atColumn: column, row: row) {
                if piece.isPeach {
                    toolNotice = String(localized: "Peaches can only fall into a basket.")
                } else if piece.deliveryStation != nil {
                    toolNotice = String(localized: "Guide marked gifts to their matching station.")
                }
            }
            return
        }
        let attempt = attemptID
        isResolvingBoard = true
        defer { if isCurrentAttempt(attempt) { isResolvingBoard = false } }
        if !isPremium { hammerCharges -= 1 }
        hammerModeActive = false
        cascadeDepth = 0
        isTutorialHintActive = false
        invokeCommand?(.hideTutorialHint)
        invokeCommand?(.setUserInteraction(false))
        if let symbol = chain.symbols.first {
            await invokeCommandAsync?(.onHammerImpact(symbol))
            guard isCurrentAttempt(attempt) else { return }
        }
        await handleMatches(for: [chain])
        guard isCurrentAttempt(attempt) else { return }
        await handleRemoveAndMatches()
        guard isCurrentAttempt(attempt), gameState == .inProgress else { return }
        invokeCommand?(.setUserInteraction(true))
    }

    /// Ruyi Swap: exchanges any two adjacent movable tiles, even without a match, at no
    /// move cost. Swapping a power-up still fires it, exactly like a paid move would.
    @MainActor
    func useRuyiSwap(_ swap: Swap) async {
        guard gameState == .inProgress, !isResolvingBoard,
              swapModeActive, canUseSwap,
              swap.symbolA.isSwappable, swap.symbolB.isSwappable,
              abs(swap.symbolA.column - swap.symbolB.column) + abs(swap.symbolA.row - swap.symbolB.row) == 1
        else { return }
        let attempt = attemptID
        isResolvingBoard = true
        defer { if isCurrentAttempt(attempt) { isResolvingBoard = false } }
        if !isPremium { swapCharges -= 1 }
        swapModeActive = false
        cascadeDepth = 0
        toolNotice = nil
        isTutorialHintActive = false
        invokeCommand?(.hideTutorialHint)
        invokeCommand?(.setUserInteraction(false))
        level.performSwap(swap)
        await invokeCommandAsync?(.onFreeSwap(swap))
        guard isCurrentAttempt(attempt) else { return }
        if let powerUpChains = level.tryActivateSpecialSwap(swap) {
            await handleMatches(for: powerUpChains)
            guard isCurrentAttempt(attempt) else { return }
        }
        await handleRemoveAndMatches()
        guard isCurrentAttempt(attempt), gameState == .inProgress else { return }
        invokeCommand?(.setUserInteraction(true))
    }

    // Shows a one-time swipe hint on the very first level a new player ever opens.
    private func maybeShowTutorial() {
        guard !hasSeenTutorial, currentLevel == 1, zodiac.zodiacType == .rat else { return }
        guard let hintSwap = level.possibleSwaps.first else { return }
        hasSeenTutorial = true
        isTutorialHintActive = true
        invokeCommand?(.showTutorialHint(hintSwap))
    }

    func decreaseMove() {
        movesLeft -= 1
    }

    func onTapShuffle() {
        guard gameState == .inProgress, !isResolvingBoard, canUseShuffle else { return }
        guard let newSymbols = level.reshuffleExistingSymbols() else {
            toolNotice = String(localized: "No safe shuffle available. Your charge was kept.")
            return
        }
        let attempt = attemptID
        toolNotice = nil
        cascadeDepth = 0
        isTutorialHintActive = false
        invokeCommand?(.hideTutorialHint)
        // Reserve a charge synchronously so rapid taps cannot launch overlapping shuffles.
        isResolvingBoard = true
        if !isPremium { shuffleCharges -= 1 }
        hammerModeActive = false
        invokeCommand?(.setUserInteraction(false))
        Task { @MainActor in
            guard isCurrentAttempt(attempt) else { return }
            defer {
                if isCurrentAttempt(attempt) {
                    isResolvingBoard = false
                    if gameState == .inProgress { invokeCommand?(.setUserInteraction(true)) }
                }
            }
            await invokeCommandAsync?(.shuffle(newSymbols))
            guard isCurrentAttempt(attempt) else { return }
            if secondsLeft == 0 { await handleGameLose(reason: .outOfTime) }
        }
    }

    private func hasGameWin() -> Bool {
        if case let .recipe(combination) = workshopPractice {
            return activatedWorkshopCombination == combination
        }
        return level.doesReachLevelTarget()
    }

    @MainActor
    private func handleGameWin() async {
        // Guards against double-processing: a timed level's countdown (tickTimer) and the
        // moves-exhausted path (beginNextTurn) both call into handleGameWin/handleGameLose
        // without checking each other, so if one already ended the level while the other's
        // async chain was still in flight (e.g. mid match-cascade animation), it would
        // otherwise run a second time — double-awarding coins or double-deducting a life.
        guard gameState == .inProgress else { return }
        if workshopPractice != nil {
            invokeCommand?(.setUserInteraction(false))
            gameState = .win
            HapticManager.levelWin()
            return
        }
        let attempt = attemptID
        gameState = .finishing
        invokeCommand?(.setUserInteraction(false))
        await handleRemainingSpecialSymbol()
        guard isCurrentAttempt(attempt) else { return }
        await handleExtraStepsBonus()
        guard isCurrentAttempt(attempt) else { return }
        let next = currentZodiacRecord?.levelRecords.first { $0.number == currentLevel + 1 }
        let newlyUnlockedLevel = next?.isUnlocked == false ? next?.number : nil
        // Only a first win over the chapter's guardian earns its card.
        let earnedCard: ChineseZodiac? = currentLevelRecord?.isComplete == false
            && currentLevel == ZodiacCollection.guardianLevel(for: zodiac.zodiacType) ? zodiac.zodiacType : nil
        updateRecord()
        if let earnedCard { pendingCardReveal = earnedCard }
        coins += Self.levelWinCoinReward
        // The DEBUG demo (level -1) is not a real level, so it keeps no best score.
        let previousBest = currentLevel >= 1
            ? BestScoreStore.record(score, for: zodiac.zodiacType, level: currentLevel) : 0
        if currentLevel >= 1 { lifetimeLevelWins += 1 }
        victorySummary = VictorySummary(
            zodiac: zodiac.zodiacType, level: currentLevel, score: score,
            stars: level.levelGoal.stars(forWinningScore: score),
            coins: Self.levelWinCoinReward, newlyUnlockedLevel: newlyUnlockedLevel,
            defeatedBoss: level.boss != nil,
            usedContinue: continuesUsed > 0,
            previousBest: previousBest,
            earnedCard: earnedCard
        )
        gameState = .win
        HapticManager.levelWin()
        invokeCommand?(.setUserInteraction(true))
    }

    private func handleRemainingSpecialSymbol() async {
        let attempt = attemptID
        let matchChains = level.removeMatches()
        let specialChains = level.removeSpecialSymbols()
        var chains = specialChains.union(matchChains)
        if let lockChain = level.resolveBlockers() {
            chains.insert(lockChain)
        }
        if chains.count == 0 {
            return
        }

        await handleMatches(for: chains)
        guard isCurrentAttempt(attempt) else { return }

        await handleRemainingSpecialSymbol()
    }

    private func handleExtraStepsBonus() async {
        let attempt = attemptID
        // The finale runs even with zero moves left, so every win ends on fireworks.
        invokeCommand?(.onFinaleBegin(max(0, movesLeft)))
        let enhancedSymbols = level.enhanceSymbols(num: movesLeft)
        await invokeCommandAsync?(.onEnhanceSymbols(enhancedSymbols))
        guard isCurrentAttempt(attempt) else { return }
        await handleRemainingSpecialSymbol()
    }

    private func hasGameLose() -> Bool {
        movesLeft <= 0
    }

    /// Goal pieces still missing across every collection goal.
    var remainingGoalPieces: Int {
        guard level != nil, zodiac != nil else { return 0 }
        return createLevelTargetDatas().reduce(0) { $0 + max(0, $1.targetNum) }
    }

    /// 0...1 progress toward winning, from goals or, on boss levels, the guardian's health.
    var goalProgress: Double {
        if let boss = level?.boss {
            let total = max(1, boss.configuration.health)
            let bossProgress = 1 - Double(boss.health) / Double(total)
            guard initialGoalPieces > 0 else { return bossProgress }
            let goals = 1 - Double(remainingGoalPieces) / Double(initialGoalPieces)
            return min(bossProgress, goals)
        }
        guard initialGoalPieces > 0 else { return 0 }
        return 1 - Double(remainingGoalPieces) / Double(initialGoalPieces)
    }

    @MainActor
    private func handleGameLose(reason: LoseReason = .outOfMoves, deferredBossAdvance: Bool = false) async {
        guard gameState == .inProgress else { return }
        if workshopPractice == nil, let offer = ContinueOffer.make(
            reason: reason, continuesUsed: continuesUsed,
            movesLeft: movesLeft, secondsLeft: secondsLeft,
            piecesRemaining: remainingGoalPieces, progress: goalProgress,
            isPremium: isPremium
        ) {
            loseReason = reason
            self.deferredBossAdvance = deferredBossAdvance
            continueOffer = offer
            gameState = .offeringContinue
            isTutorialHintActive = false
            hammerModeActive = false
            swapModeActive = false
            invokeCommand?(.hideTutorialHint)
            invokeCommand?(.setUserInteraction(false))
            HapticManager.nearMiss()
            return
        }
        await finalizeLoss(reason: reason)
    }

    @MainActor
    private func finalizeLoss(reason: LoseReason) async {
        beginLoss(reason: reason)
        await invokeCommandAsync?(.onGameOver)
    }

    /// The synchronous half of a loss, so a double tap can never deduct two lives.
    private func beginLoss(reason: LoseReason) {
        loseReason = reason
        continueOffer = nil
        deferredBossAdvance = false
        gameState = .lose
        if workshopPractice == nil { loseLifeOnFailure() }
        HapticManager.levelLose()
    }

    /// Buys the pending continue with coins. Returns false when the balance is too low.
    @MainActor
    @discardableResult
    func acceptContinueWithCoins() -> Bool {
        guard gameState == .offeringContinue, let offer = continueOffer, coins >= offer.coinCost else { return false }
        coins -= offer.coinCost
        resumeAfterContinue(offer)
        return true
    }

    /// Grants the pending continue after a completed rewarded video.
    @MainActor
    func acceptContinueFromRewardedAd() {
        guard gameState == .offeringContinue, let offer = continueOffer, offer.allowsRewardedAd else { return }
        resumeAfterContinue(offer)
    }

    /// The player gave up: the attempt now fails normally and costs a life.
    @MainActor
    func declineContinue() {
        guard gameState == .offeringContinue else { return }
        beginLoss(reason: loseReason)
        let attempt = attemptID
        Task { @MainActor in
            guard isCurrentAttempt(attempt) else { return }
            await invokeCommandAsync?(.onGameOver)
        }
    }

    private func resumeAfterContinue(_ offer: ContinueOffer) {
        continuesUsed += 1
        if offer.grantsMoves { movesLeft = max(0, movesLeft) + ContinueOffer.extraMoves }
        if offer.grantsSeconds { secondsLeft = (secondsLeft ?? 0) + ContinueOffer.extraSeconds }
        continueOffer = nil
        gameState = .inProgress
        toolNotice = offer.grantsMoves
            ? String(localized: "+\(ContinueOffer.extraMoves) moves — you've got this!")
            : String(localized: "+\(ContinueOffer.extraSeconds) seconds — you've got this!")
        HapticManager.rewardOpen()
        let advancesBoss = deferredBossAdvance
        deferredBossAdvance = false
        let attempt = attemptID
        isResolvingBoard = true
        Task { @MainActor in
            guard isCurrentAttempt(attempt) else { return }
            await advanceWorld(advancesBoss: advancesBoss)
            guard isCurrentAttempt(attempt) else { return }
            isResolvingBoard = false
            if gameState == .inProgress { invokeCommand?(.setUserInteraction(true)) }
        }
    }

    /// Dismisses whichever full-screen game presentation is currently active — the normal
    /// level flow (shouldPresentGame) or, in DEBUG builds, the special-effects demo
    /// (shouldPresentDebugDemo). Both flags exist because GameView is reused for both.
    @MainActor
    private func exitToMenu() {
        // Leaving from the continue offer is still a failed attempt.
        if gameState == .offeringContinue { loseLifeOnFailure() }
        attemptID = UUID()
        gameState = .notStart
        continueOffer = nil
        // Clear temporary extra moves and armed targeting, but retain tool inventory.
        resetBoostersForNewAttempt()
        if workshopPractice != nil {
            workshopPractice = nil
            return
        }
        shouldPresentGame = false
        #if DEBUG
        let backToJourney = shouldPresentDebugDemo
        shouldPresentDebugDemo = false
        #else
        let backToJourney = false
        #endif
        // A level returns to its chapter path, which keeps that animal's theme.
        // The debug demo opens over the journey map, so it hands the street song back.
        let scene: FestivalMusicScene = backToJourney ? .journey : FestivalSoundtrack.scene(for: zodiac?.zodiacType)
        Task { await BackgroundMusicManager.shared.play(scene) }
    }

    @MainActor
    func onTapBack() {
        exitToMenu()
    }

    @MainActor
    func handleSwipe(_ swap: Swap) async {
        guard gameState == .inProgress, !isResolvingBoard else { return }
        let attempt = attemptID
        cascadeDepth = 0
        isResolvingBoard = true
        defer { if isCurrentAttempt(attempt) { isResolvingBoard = false } }
        toolNotice = nil
        if isTutorialHintActive {
            isTutorialHintActive = false
            invokeCommand?(.hideTutorialHint)
        }
        if level.isPossibleSwap(swap) {
            decreaseMove()
            bossTurnPending = true
            level.performSwap(swap)
            await invokeCommandAsync?(.onValidSwap(swap))
            guard isCurrentAttempt(attempt) else { return }
            invokeCommand?(.setUserInteraction(false))
            if let powerUpChains = level.tryActivateSpecialSwap(swap) {
                if workshopPractice != nil {
                    activatedWorkshopCombination = powerUpChains.compactMap(\.combination).first
                }
                await handleMatches(for: powerUpChains)
                guard isCurrentAttempt(attempt) else { return }
            }
            await handleRemoveAndMatches()
            guard isCurrentAttempt(attempt), gameState == .inProgress else { return }
            invokeCommand?(.setUserInteraction(true))
        } else {
            await invokeCommandAsync?(.onInvalidSwap(swap))
            guard isCurrentAttempt(attempt) else { return }
            if secondsLeft == 0 { await handleGameLose(reason: .outOfTime) }
        }
    }

    @MainActor
    func handleRemoveAndMatches() async {
        let attempt = attemptID
        var chains = level.removeMatches()
        if let lockChain = level.resolveBlockers() {
            chains.insert(lockChain)
        }
        if chains.isEmpty {
            // A Ruyi Swap can put a parcel on its station without triggering a match.
            guard level.hasStationDeliveryAtBottom else {
                await beginNextTurn()
                return
            }
            await settleGiftsAndRefill()
        } else {
            await handleMatches(for: chains)
        }
        guard isCurrentAttempt(attempt) else { return }

        await handleRemoveAndMatches()
    }

    private func handleMatches(for chains: Set<Chain>) async {
        let attempt = attemptID
        let goalsBefore = createLevelTargetDatas()
        if chains.contains(where: { $0.chainType != .locks && !$0.symbols.isEmpty }) {
            if gameState == .inProgress { cascadeDepth += 1 }
            // Bonus cleanup keeps a quiet base cue, without pretending it is a player cascade.
            invokeCommand?(.onCascade(gameState == .inProgress ? cascadeDepth : 1))
        }
        let explodeChains = level.explodeSpecialSymbols(for: chains)
        let allChains = chains.union(explodeChains)
        // One presentation batch owns conversions, simultaneous blasts, and their reactions.
        await invokeCommandAsync?(.onMatchedSymbols(allChains))
        guard isCurrentAttempt(attempt) else { return }

        let specialSymbols = level.createSpecialSymbols(for: chains)
        await invokeCommandAsync?(.onCreatingSpecialSymbols(specialSymbols))
        guard isCurrentAttempt(attempt) else { return }

        let bowlIngredients = level.currentFortuneBowl?.ingredients.filter { $0.remaining > 0 }.map(\.type) ?? []
        let completedBowls = level.updateFortuneBowls(by: allChains)
        updateScores(from: allChains)
        let meadowBlooms = level.updateLevelTarget(by: allChains)
        let rungBells = level.updateMorningBells(by: allChains)
        let completedPaths = level.updateFortunePaths(by: allChains)
        if gameState == .inProgress, let bossBefore = level.boss {
            level.boss?.receive(chains: allChains, cascadeDepth: cascadeDepth,
                                meadowBlooms: meadowBlooms, rungBells: rungBells.count,
                                completedPaths: completedPaths.count, completedBowls: completedBowls)
            bossStatus = level.boss
            if let boss = level.boss, boss.health < bossBefore.health {
                let damage = bossBefore.health - boss.health
                if boss.health == 0 {
                    bossEvent = BossEvent(kind: .defeated)
                } else if (bossBefore.shieldedMeadowRow != nil && boss.shieldedMeadowRow == nil)
                            || (!bossBefore.crowInterrupted && boss.crowInterrupted)
                            || (!bossBefore.isGateOpen && boss.isGateOpen)
                            || (!bossBefore.isFeastShieldOpen && boss.isFeastShieldOpen) {
                    bossEvent = BossEvent(kind: .intercepted)
                } else {
                    bossEvent = BossEvent(kind: .hit(damage))
                }
                invokeCommand?(.onBossHit(damage))
            }
        }
        invokeCommand?(.onGoalProgress(GoalProgress.changes(
            before: goalsBefore, after: createLevelTargetDatas(), symbols: allChains.flatMap(\.clearedSymbols),
            meadowBlooms: meadowBlooms, rungBells: rungBells, completedPaths: completedPaths,
            bowlIngredients: bowlIngredients
        )))
        invokeCommand?(.refreshOverlays)

        let columns = level.fillHoles()
        await invokeCommandAsync?(.onFallingSymbols(columns))
        guard isCurrentAttempt(attempt) else { return }

        await settleGiftsAndRefill()
    }

    private func settleGiftsAndRefill() async {
        let attempt = attemptID
        // Exit collection opens new holes. Settle again before refilling so stacked
        // gifts can leave in the same turn and no empty bottom cells are stranded.
        while true {
            let goalsBeforeIngredients = createLevelTargetDatas()
            let beforeDelivery = level.boss
            let collectedIngredients = level.collectDeliveries()
            guard !collectedIngredients.isEmpty else { break }
            let collectedPeach = collectedIngredients.contains(where: \.isPeach)
            if let beforeDelivery, let afterDelivery = level.boss {
                if afterDelivery.health < beforeDelivery.health {
                    publishDeliveryHit(before: beforeDelivery, after: afterDelivery)
                } else if collectedPeach {
                    bossStatus = afterDelivery
                }
            }
            score += Self.ingredientCollectedScore * collectedIngredients.count
            invokeCommand?(.onGoalProgress(GoalProgress.changes(
                before: goalsBeforeIngredients, after: createLevelTargetDatas(), symbols: collectedIngredients
            )))
            await invokeCommandAsync?(.onIngredientsCollected(collectedIngredients))
            guard isCurrentAttempt(attempt) else { return }
            if collectedPeach { invokeCommand?(.refreshOverlays) }

            let deliveryColumns = level.fillHoles()
            await invokeCommandAsync?(.onFallingSymbols(deliveryColumns))
            guard isCurrentAttempt(attempt) else { return }
        }

        let topUpColumns = level.topUpSymbols()

        await invokeCommandAsync?(.onNewSprites(topUpColumns))
    }

    private static let ingredientCollectedScore = 50

    private func publishDeliveryHit(before: BossEncounter, after: BossEncounter) {
        bossStatus = after
        if after.health == 0 {
            bossEvent = BossEvent(kind: .defeated)
        } else if !before.chargeInterrupted, after.chargeInterrupted {
            bossEvent = BossEvent(kind: .intercepted)
        } else {
            bossEvent = BossEvent(kind: .hit(before.health - after.health))
        }
        invokeCommand?(.onBossHit(before.health - after.health))
    }

    func updateScores(from chains: Set<Chain>) {
        for chain in chains {
            score += chain.score
        }
    }

    @MainActor
    func beginNextTurn() async {
        guard gameState == .inProgress else { return }
        let attempt = attemptID
        level.finishBoardAction(advancesBellTimer: bossTurnPending)
        if bossStatus?.revealsPeachBaskets == true || bossStatus?.creditedFeastIngredients.isEmpty == false {
            bossStatus = level.boss
        }
        invokeCommand?(.refreshOverlays)
        let advancesBoss = bossTurnPending
        bossTurnPending = false
        if hasGameWin() {
            await handleGameWin()
        } else if secondsLeft == 0 {
            await handleGameLose(reason: .outOfTime, deferredBossAdvance: advancesBoss)
        } else if hasGameLose() {
            await handleGameLose(reason: .outOfMoves, deferredBossAdvance: advancesBoss)
        } else {
            guard isCurrentAttempt(attempt) else { return }
            await advanceWorld(advancesBoss: advancesBoss)
        }
    }

    /// The between-turn world step: boss hazards, spreading chocolate and dead-board repair.
    /// A continue replays it for the paid move that ran out; free tools only repair dead boards.
    private func advanceWorld(advancesBoss: Bool) async {
        let attempt = attemptID
        if advancesBoss {
            let attacked = level.advanceBossTurn()
            bossStatus = level.boss
            invokeCommand?(.refreshOverlays)
            if attacked, let kind = level.boss?.configuration.kind {
                bossEvent = BossEvent(kind: .attack)
                invokeCommand?(.onBossAttack(kind))
            } else if let boss = level.boss, boss.health > 0, boss.movesUntilAttack == 1,
                      !boss.chargeInterrupted, !boss.isGateOpen,
                      boss.configuration.kind != .goat || boss.canRaiseMeadowShield,
                      boss.configuration.kind != .monkey || boss.markedPeachBasket != nil {
                bossEvent = BossEvent(kind: .windUp)
            }
        }
        if advancesBoss, let spread = level.spreadChocolateIfNeeded() {
            invokeCommand?(.onChocolateSpread(spread))
        }
        level.detectPossibleSwaps()
        if level.possibleSwaps.isEmpty, !level.noShuffle {
            if let rearranged = level.reshuffleExistingSymbols() {
                toolNotice = String(localized: "No swaps left — reshuffled for free!")
                await invokeCommandAsync?(.shuffle(rearranged))
                guard isCurrentAttempt(attempt) else { return }
                if secondsLeft == 0 { await handleGameLose(reason: .outOfTime) }
            } else {
                toolNotice = String(localized: "No swaps available. Try a Hammer to open the board.")
            }
        }
    }

    @MainActor
    func onTapNextLevel() {
        guard gameState == .win else { return }
        // currentLevel < 1 means this isn't a real, file-backed level (e.g. the DEBUG
        // special-effects demo uses -1) — there's no "next level" to load in that case.
        guard currentLevel >= 1, currentLevel < zodiac.numLevels else {
            exitToMenu()
            return
        }
        guard canPlay else {
            // Out of lives — bounce to level select, which shows the lives countdown.
            exitToMenu()
            return
        }
        resetBoostersForNewAttempt()
        selectLevel(currentLevel + 1)
        Task { @MainActor in
            await setupNewGame()
        }
    }

    func onTapVictoryMap() {
        guard gameState == .win else { return }
        pendingTrailCelebration = victorySummary
        exitToMenu()
    }

    /// Consume exactly once, after the full-screen game has finished dismissing.
    func takeTrailCelebration() -> VictorySummary? {
        defer { pendingTrailCelebration = nil }
        guard pendingTrailCelebration?.zodiac == zodiac.zodiacType else { return nil }
        return pendingTrailCelebration
    }

    /// The card to celebrate once the player is back on the map. Consumed exactly once.
    func takeCardReveal() -> ChineseZodiac? {
        defer { pendingCardReveal = nil }
        return pendingCardReveal
    }

    func suggestedIdleSwap() -> Swap? {
        guard gameState == .inProgress, !isResolvingBoard,
              !hammerModeActive, !swapModeActive, !isTutorialHintActive else { return nil }
        return suggestedBoardSwap()
    }

    func suggestedBoardSwap() -> Swap? {
        guard let level else { return nil }
        if let workshopPractice {
            return workshopPractice.suggestedSwap(on: level, movesLeft: movesLeft)
        }
        return level.goalAwareHintSwap()
    }

    @MainActor
    func onTapRestartLevel() async {
        if let workshopPractice {
            guard gameState == .inProgress || gameState == .win || gameState == .lose else { return }
            prepareWorkshop(workshopPractice)
        } else if gameState != .inProgress {
            return
        } else if currentLevel >= 1 {
            resetBoostersForNewAttempt()
            selectLevel(currentLevel)
        } else {
            #if DEBUG
            guard let debugDemoFilename else { return }
            debugLaunchDemo(filename: debugDemoFilename, combination: debugDemoCombination)
            #else
            return
            #endif
        }
        await setupNewGame()
    }

    @MainActor
    func onTapTryAgainLevel() {
        guard gameState == .lose else { return }
        guard currentLevel >= 1, canPlay else {
            exitToMenu()
            return
        }
        resetBoostersForNewAttempt()
        selectLevel(currentLevel)
        Task { @MainActor in
            await setupNewGame()
        }
    }

    @MainActor
    func updateRecord() {
        updateCurrentLevel()
        updateNextLevelIfNeeded()
        unlockNextZodiacIfNeeded()
        do {
            try modelContext?.save()
        } catch {
            print("Failed to save context: \(error)")
        }
    }

    private func updateCurrentLevel() {
        currentLevelRecord?.isComplete = true
        let currentStars = level.levelGoal.stars(forWinningScore: score)
        let previousStars = currentLevelRecord?.stars ?? 0
        currentLevelRecord?.stars = max(currentStars, previousStars)
    }

    private func updateNextLevelIfNeeded() {
        guard currentLevel < zodiac.numLevels else { return }
        let nextLevelRecord = currentZodiacRecord?.levelRecords.first {
            $0.number == currentLevel + 1
        }
        nextLevelRecord?.isUnlocked = true
    }

    @MainActor
    private func unlockNextZodiacIfNeeded() {
        guard let currentZodiacRecord else { return }
        guard let currentZodiacIndex = Zodiac.all.firstIndex(where: { $0.zodiacType == currentZodiacRecord.zodiacType }),
              currentZodiacIndex + 1 < Zodiac.all.count else {
            return
        }

        guard let nextZodiac = zodiacRecords.first(where: {
            $0.zodiacType == Zodiac.all[currentZodiacIndex + 1].zodiacType
        }) else { return }

        if currentZodiacRecord.levelRecords.allSatisfy({ $0.isComplete }) {
            nextZodiac.isUnlocked = true
        }
    }

    // Adds missing LevelRecords when new levels are bundled into an existing install.
    private func reconcileNewLevels(modelContext: ModelContext) {
        var didChange = false
        for zodiac in Zodiac.all {
            guard zodiac.numLevels > 0,
                  let zodiacRecord = zodiacRecords.first(where: { $0.zodiacType == zodiac.zodiacType })
            else { continue }

            let existingMax = zodiacRecord.levelRecords.map { $0.number }.max() ?? 0
            guard zodiac.numLevels > existingMax else { continue }
            // A player who already beat the old last level goes straight on to the first new one.
            let finishedOldLevels = zodiacRecord.levelRecords.first { $0.number == existingMax }?.isComplete ?? false

            for i in (existingMax + 1) ... zodiac.numLevels {
                let levelRecord = LevelRecord(
                    number: i,
                    isUnlocked: i == existingMax + 1 && (existingMax == 0 || finishedOldLevels),
                    zodiacRecord: zodiacRecord
                )
                modelContext.insert(levelRecord)
                zodiacRecord.levelRecords.append(levelRecord)
                didChange = true
            }
        }
        if didChange {
            try? modelContext.save()
        }
    }

    #if DEBUG
    @MainActor
    func debugUnlockAll() {
        for zodiacRecord in zodiacRecords {
            zodiacRecord.isUnlocked = true
            for levelRecord in zodiacRecord.levelRecords {
                levelRecord.isUnlocked = true
                levelRecord.isComplete = true
                if levelRecord.stars == 0 { levelRecord.stars = 1 }
            }
        }
        try? modelContext?.save()
    }

    @MainActor
    func debugResetAll() {
        for zodiacRecord in zodiacRecords {
            modelContext?.delete(zodiacRecord)
        }
        try? modelContext?.save()
        firstLaunch = true
        zodiacRecords = []
        guard let modelContext else { return }
        initializeRecords(modelContext: modelContext)
    }

    @MainActor
    func debugLaunchSpecialDemo() {
        debugLaunchDemo(filename: "Debug_Special")
    }

    @MainActor
    func debugLaunchElementsDemo() {
        debugLaunchDemo(filename: "Debug_Elements")
    }

    @MainActor
    func debugLaunchCombinationDemo(_ combination: PowerUpCombination) {
        debugLaunchDemo(filename: "Debug_Special", combination: combination)
    }

    @MainActor
    private func debugLaunchDemo(filename: String, combination: PowerUpCombination? = nil) {
        guard let demoLevel = Level(filename: filename) else { return }
        debugDemoFilename = filename
        debugDemoCombination = combination
        if let combination { demoLevel.configureCombinationDemo(combination) }
        attemptID = UUID()
        resetBoostersForNewAttempt()
        gameState = .loading
        victorySummary = nil
        pendingTrailCelebration = nil
        zodiac = Zodiac.all.first(where: { $0.zodiacType == .rat }) ?? Zodiac.all.first!
        level = demoLevel
        currentLevel = -1
        currentLevelRecord = nil
        shouldPresentDebugDemo = true
    }
    #endif
}
