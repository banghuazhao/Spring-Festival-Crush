import XCTest
@testable import SpringFestivalCrush

/// Continue offers, Ruyi Swap, daily envelopes, star chests, review timing and localization.
@MainActor
final class FestivalFeaturesTests: XCTestCase {
    private func makeGame() -> GameModel {
        let keys = ["coins", "lives", "lastLifeLostTimestamp", "shuffleCharges", "hammerCharges", "swapCharges",
                    "hasSeenTutorial", "lifetimeLevelWins"]
        let saved = keys.map { ($0, UserDefaults.standard.object(forKey: $0)) }
        addTeardownBlock {
            for (key, value) in saved {
                if let value { UserDefaults.standard.set(value, forKey: key) }
                else { UserDefaults.standard.removeObject(forKey: key) }
            }
        }
        let game = GameModel()
        game.zodiac = Zodiac.all[0]
        game.selectLevel(1)
        game.hasSeenTutorial = true
        return game
    }

    private func makeDefaults() -> UserDefaults {
        let name = "FestivalFeaturesTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        addTeardownBlock { defaults.removePersistentDomain(forName: name) }
        return defaults
    }

    private func settle(_ game: GameModel) async {
        for _ in 0 ..< 500 where game.isResolvingBoard { await Task.yield() }
    }

    /// Plays until the moves run out without reaching the (unreachable) goal.
    private func runOutOfMoves(_ game: GameModel) async {
        game.movesLeft = 0
        await game.beginNextTurn()
    }

    // MARK: - Continue offer

    func testContinuePricingEscalatesAndEnds() throws {
        let first = try XCTUnwrap(ContinueOffer.make(reason: .outOfMoves, continuesUsed: 0, movesLeft: 0,
                                                     secondsLeft: nil, piecesRemaining: 3, progress: 0.9))
        XCTAssertEqual(first.coinCost, 30)
        XCTAssertTrue(first.allowsRewardedAd)
        XCTAssertTrue(first.grantsMoves)
        XCTAssertFalse(first.grantsSeconds)
        let third = try XCTUnwrap(ContinueOffer.make(reason: .outOfMoves, continuesUsed: 2, movesLeft: 0,
                                                     secondsLeft: nil, piecesRemaining: 3, progress: 2))
        XCTAssertEqual(third.coinCost, 90)
        XCTAssertFalse(third.allowsRewardedAd)
        XCTAssertEqual(third.progress, 1)
        XCTAssertNil(ContinueOffer.make(reason: .outOfMoves, continuesUsed: ContinueOffer.maxPerAttempt, movesLeft: 0,
                                        secondsLeft: nil, piecesRemaining: 3, progress: 0.5))
        let both = try XCTUnwrap(ContinueOffer.make(reason: .outOfTime, continuesUsed: 0, movesLeft: 0,
                                                    secondsLeft: 0, piecesRemaining: 1, progress: 0.5))
        XCTAssertTrue(both.grantsMoves)
        XCTAssertTrue(both.grantsSeconds)
    }

    func testRunningOutOffersContinueBeforeCostingALife() async {
        let game = makeGame()
        await game.setupNewGame()
        game.level.levelGoal.levelTarget.zodiac = 10000
        game.lives = 10
        game.coins = 200
        await runOutOfMoves(game)
        XCTAssertEqual(game.gameState, .offeringContinue)
        XCTAssertEqual(game.lives, 10)
        XCTAssertEqual(game.continueOffer?.coinCost, 30)

        XCTAssertTrue(game.acceptContinueWithCoins())
        await settle(game)
        XCTAssertEqual(game.gameState, .inProgress)
        XCTAssertEqual(game.movesLeft, ContinueOffer.extraMoves)
        XCTAssertEqual(game.coins, 170)
        XCTAssertFalse(game.acceptContinueWithCoins(), "No offer is pending once play resumes")

        await runOutOfMoves(game)
        XCTAssertEqual(game.continueOffer?.coinCost, 60)
        XCTAssertFalse(game.continueOffer?.allowsRewardedAd ?? true)
        game.acceptContinueFromRewardedAd()
        XCTAssertEqual(game.gameState, .offeringContinue, "Only the first continue can be paid with an ad")
        XCTAssertTrue(game.acceptContinueWithCoins())
        await settle(game)

        await runOutOfMoves(game)
        XCTAssertTrue(game.acceptContinueWithCoins())
        await settle(game)
        XCTAssertEqual(game.coins, 200 - 30 - 60 - 90)

        // The fourth time there is nothing left to offer: the attempt fails normally.
        await runOutOfMoves(game)
        XCTAssertEqual(game.gameState, .lose)
        XCTAssertNil(game.continueOffer)
        XCTAssertEqual(game.lives, 9)
    }

    func testContinueNeedsEnoughCoinsAndAdContinueIsFree() async {
        let game = makeGame()
        await game.setupNewGame()
        game.level.levelGoal.levelTarget.zodiac = 10000
        game.coins = 10
        await runOutOfMoves(game)
        XCTAssertFalse(game.acceptContinueWithCoins())
        XCTAssertEqual(game.gameState, .offeringContinue)
        XCTAssertEqual(game.coins, 10)
        game.acceptContinueFromRewardedAd()
        await settle(game)
        XCTAssertEqual(game.gameState, .inProgress)
        XCTAssertEqual(game.coins, 10)
        XCTAssertEqual(game.movesLeft, ContinueOffer.extraMoves)
    }

    func testLeavingFromTheOfferStillCostsALifeAndDeclineIsSingleShot() async {
        let game = makeGame()
        await game.setupNewGame()
        game.level.levelGoal.levelTarget.zodiac = 10000
        game.lives = 10
        await runOutOfMoves(game)
        game.onTapBack()
        XCTAssertEqual(game.lives, 9)
        XCTAssertEqual(game.gameState, .notStart)

        game.selectLevel(1)
        await game.setupNewGame()
        game.level.levelGoal.levelTarget.zodiac = 10000
        await runOutOfMoves(game)
        game.declineContinue()
        game.declineContinue()
        XCTAssertEqual(game.gameState, .lose)
        XCTAssertEqual(game.lives, 8)
        game.onTapBack()
    }

    // MARK: - Ruyi Swap

    func testRuyiSwapTradesAnyNeighboursWithoutSpendingAMove() async throws {
        let game = makeGame()
        await game.setupNewGame()
        game.level.levelGoal.levelTarget.zodiac = 10000
        game.grantRewardedSwap()
        let charges = game.swapCharges
        let moves = game.movesLeft
        var pair: Swap?
        search: for row in 0 ..< game.numRows {
            for column in 0 ..< game.numColumns - 1 {
                guard let a = game.level.symbol(atColumn: column, row: row),
                      let b = game.level.symbol(atColumn: column + 1, row: row),
                      a.isMovable(), b.isMovable(), !a.isSpecialPowerUp, !b.isSpecialPowerUp,
                      a.type != b.type else { continue }
                let swap = Swap(symbolA: a, symbolB: b)
                if !game.level.isPossibleSwap(swap) { pair = swap; break search }
            }
        }
        let swap = try XCTUnwrap(pair, "Level 1 should have a non-matching neighbour pair")
        let before = (swap.symbolA.column, swap.symbolB.column)

        await game.useRuyiSwap(swap)
        XCTAssertEqual(game.swapCharges, charges, "Nothing happens until the tool is armed")

        game.swapModeActive = true
        await game.useRuyiSwap(swap)
        XCTAssertEqual(game.swapCharges, charges - 1)
        XCTAssertEqual(game.movesLeft, moves)
        XCTAssertFalse(game.swapModeActive)
        XCTAssertEqual(game.gameState, .inProgress)
        XCTAssertEqual(swap.symbolA.column, before.1)
        XCTAssertEqual(swap.symbolB.column, before.0)
        XCTAssertFalse(game.isResolvingBoard)
    }

    func testToolModesAreExclusiveAndSuppressIdleHints() async {
        let game = makeGame()
        await game.setupNewGame()
        game.level.levelGoal.levelTarget.zodiac = 10000
        game.hammerModeActive = true
        game.swapModeActive = true
        XCTAssertFalse(game.hammerModeActive)
        XCTAssertNil(game.suggestedIdleSwap())
        game.hammerModeActive = true
        XCTAssertFalse(game.swapModeActive)
        game.resetBoostersForNewAttempt()
        XCTAssertFalse(game.hammerModeActive)
        XCTAssertFalse(game.swapModeActive)
    }

    func testRewardBundlesLandInTheSavedInventory() {
        let game = makeGame()
        let before = (game.coins, game.shuffleCharges, game.hammerCharges, game.swapCharges)
        game.grant(RewardBundle(coins: 25, shuffles: 1, hammers: 2, swaps: 3))
        XCTAssertEqual(game.coins, before.0 + 25)
        XCTAssertEqual(game.shuffleCharges, before.1 + 1)
        XCTAssertEqual(game.hammerCharges, before.2 + 2)
        XCTAssertEqual(game.swapCharges, before.3 + 3)
        XCTAssertEqual(GameModel().swapCharges, before.3 + 3)
    }

    // MARK: - Daily red envelope

    func testDailyEnvelopeStreakRules() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let monday = Date(timeIntervalSince1970: 1_800_000_000)
        let day: TimeInterval = 24 * 60 * 60
        XCTAssertEqual(DailyEnvelopeRules.status(lastClaim: nil, lastDay: 0, now: monday, calendar: calendar), .ready(day: 1))
        XCTAssertEqual(DailyEnvelopeRules.status(lastClaim: monday, lastDay: 3, now: monday + 60, calendar: calendar),
                       .claimed(nextDay: 4))
        XCTAssertEqual(DailyEnvelopeRules.status(lastClaim: monday, lastDay: 3, now: monday + day, calendar: calendar),
                       .ready(day: 4))
        XCTAssertEqual(DailyEnvelopeRules.status(lastClaim: monday, lastDay: 3, now: monday + 2 * day, calendar: calendar),
                       .ready(day: 1), "Missing a whole day restarts the streak")
        XCTAssertEqual(DailyEnvelopeRules.status(lastClaim: monday, lastDay: 7, now: monday + day, calendar: calendar),
                       .ready(day: 1), "The cycle starts over after the big day-7 envelope")
        XCTAssertEqual(DailyEnvelopeRules.status(lastClaim: monday, lastDay: 2, now: monday - day, calendar: calendar),
                       .claimed(nextDay: 3), "Winding the clock back never unlocks an envelope")
        XCTAssertGreaterThan(DailyEnvelopeRules.reward(forDay: 7).coins, DailyEnvelopeRules.reward(forDay: 5).coins)
        for streakDay in 1 ... DailyEnvelopeRules.cycleLength {
            XCTAssertFalse(DailyEnvelopeRules.reward(forDay: streakDay).isEmpty)
        }
    }

    func testDailyEnvelopeClaimsOncePerDayAndDoublesOnce() {
        let game = makeGame()
        let defaults = makeDefaults()
        var now = Date(timeIntervalSince1970: 1_800_000_000)
        let envelope = DailyEnvelopeModel(defaults: defaults, now: { now })
        XCTAssertTrue(envelope.isReady)
        let coins = game.coins
        XCTAssertEqual(envelope.claim(into: game), DailyEnvelopeRules.reward(forDay: 1))
        XCTAssertEqual(game.coins, coins + DailyEnvelopeRules.reward(forDay: 1).coins)
        XCTAssertNil(envelope.claim(into: game))
        XCTAssertFalse(envelope.isReady)
        envelope.doubleLastReward(into: game)
        envelope.doubleLastReward(into: game)
        XCTAssertEqual(game.coins, coins + 2 * DailyEnvelopeRules.reward(forDay: 1).coins)

        now += 24 * 60 * 60
        envelope.refresh()
        XCTAssertEqual(envelope.status, .ready(day: 2))
        let shuffles = game.shuffleCharges
        envelope.claim(into: game)
        XCTAssertEqual(game.shuffleCharges, shuffles + 1)
        XCTAssertEqual(DailyEnvelopeModel(defaults: defaults, now: { now }).status, .claimed(nextDay: 3))
    }

    // MARK: - Star chests

    func testStarChestThresholdsAndSingleClaim() {
        let rat = StarChestTrack(levelCount: 15)
        XCTAssertEqual(rat.chests.map(\.threshold), [15, 30, 45])
        XCTAssertEqual(rat.maxStars, 45)
        XCTAssertEqual(StarChestTrack(levelCount: 10).chests.map(\.threshold), [10, 20, 30])
        XCTAssertEqual(rat.state(of: rat.chests[0], stars: 14, claimed: []), .locked)
        XCTAssertEqual(rat.state(of: rat.chests[0], stars: 15, claimed: []), .ready)
        XCTAssertEqual(rat.state(of: rat.chests[0], stars: 45, claimed: [0]), .opened)
        XCTAssertEqual(rat.readyChests(stars: 31, claimed: [0]).map(\.index), [1])

        let defaults = makeDefaults()
        XCTAssertTrue(StarChestStore.markClaimed(1, for: .ox, defaults: defaults))
        XCTAssertFalse(StarChestStore.markClaimed(1, for: .ox, defaults: defaults))
        XCTAssertEqual(StarChestStore.claimed(for: .ox, defaults: defaults), [1])
        XCTAssertTrue(StarChestStore.claimed(for: .rat, defaults: defaults).isEmpty)
    }

    // MARK: - Review prompt

    func testReviewPromptOnlyAtHighPoints() {
        let perfect = VictorySummary(zodiac: .rat, level: 4, score: 9000, stars: 3, coins: 15, newlyUnlockedLevel: 5)
        let plain = VictorySummary(zodiac: .rat, level: 4, score: 900, stars: 1, coins: 15, newlyUnlockedLevel: 5)
        let boss = VictorySummary(zodiac: .tiger, level: 10, score: 900, stars: 1, coins: 15, newlyUnlockedLevel: nil,
                                  defeatedBoss: true)
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        func ask(_ summary: VictorySummary, wins: Int = 10, last: Date? = nil, version: String? = nil) -> Bool {
            ReviewPromptPolicy.shouldAsk(summary: summary, lifetimeWins: wins, lastPromptDate: last,
                                         lastPromptVersion: version, currentVersion: "3.3.0", now: now)
        }
        XCTAssertTrue(ask(perfect))
        XCTAssertTrue(ask(boss))
        XCTAssertFalse(ask(plain))
        XCTAssertFalse(ask(perfect, wins: 2))
        XCTAssertFalse(ask(perfect, version: "3.3.0"))
        XCTAssertFalse(ask(perfect, last: now - 10 * 24 * 60 * 60, version: "3.2.0"))
        XCTAssertTrue(ask(perfect, last: now - 90 * 24 * 60 * 60, version: "3.2.0"))
    }

    // MARK: - Game feel

    func testCascadesClimbThePentatonicLadder() {
        XCTAssertEqual(CascadeFeedback(depth: 1).noteStep, 0)
        XCTAssertEqual(CascadeFeedback(depth: 3).noteStep, 2)
        XCTAssertEqual(CascadeFeedback(depth: 99).noteStep, 7)
        XCTAssertEqual(GameSound.note(-4), .pluck1)
        XCTAssertEqual(GameSound.note(50), .pluck8)
        for sound in GameSound.allCases {
            XCTAssertNotNil(Bundle.main.url(forResource: sound.rawValue, withExtension: nil), sound.rawValue)
        }
    }

    func testEachZodiacHasItsOwnThemeAndTheJourneyKeepsTheStreetSong() {
        let themes = ChineseZodiac.allCases.map { FestivalMusicScene.chapter($0).filename }
        XCTAssertEqual(Set(themes).count, ChineseZodiac.allCases.count)
        XCTAssertEqual(FestivalMusicScene.journey.filename, "Chinatown.mp3")
        XCTAssertFalse(themes.contains(FestivalMusicScene.journey.filename))
        XCTAssertEqual(FestivalSoundtrack.scene(for: nil), .journey)
        XCTAssertEqual(FestivalSoundtrack.scene(for: .dragon), .chapter(.dragon))
        for name in themes + [FestivalMusicScene.journey.filename] {
            XCTAssertNotNil(Bundle.main.url(forResource: name, withExtension: nil), name)
        }
    }

    func testGuardiansAttackOnTheirIntervalAndAlwaysHaveALine() throws {
        let level = try XCTUnwrap(Level(filename: "Tiger_Level_15"))
        _ = level.shuffle()
        let interval = try XCTUnwrap(level.boss).configuration.attackInterval
        let attacks = (0 ..< interval * 2).filter { _ in level.advanceBossTurn() }.count
        XCTAssertEqual(attacks, 2)
        for kind in [BossConfiguration.Kind.rat, .ox, .tiger, .rabbit, .dragon, .snake,
                     .horse, .goat, .monkey, .rooster, .dog, .pig] {
            for event in [BossEvent.Kind.hit(3), .windUp, .attack, .defeated] {
                XCTAssertFalse(kind.taunt(for: event).isEmpty)
            }
        }
    }

    func testSunriseHorseRewardsTheMarkedDeliveryAndRotatesAfterTheStoppedCharge() {
        var horse = BossEncounter(configuration: BossConfiguration(kind: .horse, health: 60), stationColumns: [1, 5])
        XCTAssertEqual(horse.nextStationColumn, 1)
        horse.receiveStationDelivery(at: 5)
        XCTAssertEqual(horse.health, 48)
        XCTAssertFalse(horse.chargeInterrupted)
        horse.receiveStationDelivery(at: 1)
        XCTAssertEqual(horse.health, 26)
        XCTAssertTrue(horse.chargeInterrupted)
        XCTAssertFalse(horse.advanceTurn())
        XCTAssertFalse(horse.advanceTurn())
        XCTAssertFalse(horse.advanceTurn())
        XCTAssertEqual(horse.nextStationColumn, 5)
        XCTAssertFalse(horse.chargeInterrupted)
        XCTAssertEqual(horse.movesUntilAttack, 3)
        XCTAssertFalse(horse.advanceTurn())
        XCTAssertFalse(horse.advanceTurn())
        XCTAssertTrue(horse.advanceTurn())
        XCTAssertEqual(horse.attackLane, 5)
        XCTAssertEqual(horse.nextStationColumn, 1)
    }

    func testSunriseHorseChargeLocksOnlyAboveItsMarkedStation() throws {
        let level = try XCTUnwrap(Level(filename: "Horse_Level_15"))
        _ = level.shuffle()
        let lane = try XCTUnwrap(level.boss?.nextStationColumn)
        let station = try XCTUnwrap(level.symbol(atColumn: lane, row: 0))
        let originalLocks = Set((0..<level.numRows).flatMap { row in
            (0..<level.numColumns).compactMap { column -> ObjectIdentifier? in
                guard let symbol = level.symbol(atColumn: column, row: row), symbol.type == .lock else { return nil }
                return ObjectIdentifier(symbol)
            }
        })
        XCTAssertFalse(level.advanceBossTurn())
        XCTAssertFalse(level.advanceBossTurn())
        XCTAssertTrue(level.advanceBossTurn())
        let newLocks = (0..<level.numRows).flatMap { row in
            (0..<level.numColumns).compactMap { column -> Symbol? in
                guard let symbol = level.symbol(atColumn: column, row: row), symbol.type == .lock,
                      !originalLocks.contains(ObjectIdentifier(symbol)) else { return nil }
                return symbol
            }
        }
        XCTAssertGreaterThan(newLocks.count, 0)
        XCTAssertLessThanOrEqual(newLocks.count, 2)
        XCTAssertTrue(newLocks.allSatisfy { $0.column == lane && $0.row > 0 })
        XCTAssertTrue(level.symbol(atColumn: lane, row: 0) === station)
    }

    func testGuardianRecapDistinguishesHealthyNearlyBeatenAndDefeated() throws {
        let cases: [(health: Int, maximum: Int, almostBeaten: Bool, defeated: Bool)] = [
            (24, 24, false, false),
            (19, 24, false, false),
            (7, 24, false, false),
            (6, 24, true, false),
            (1, 24, true, false),
            (0, 24, false, true),
            (7, 25, false, false),
            (6, 25, true, false)
        ]
        for testCase in cases {
            let recap = try XCTUnwrap(GuardianRecap(health: testCase.health, maximumHealth: testCase.maximum))
            XCTAssertEqual(recap.health, testCase.health)
            XCTAssertEqual(recap.maximumHealth, testCase.maximum)
            XCTAssertEqual(recap.isAlmostBeaten, testCase.almostBeaten,
                           "Guardian has \(testCase.health) of \(testCase.maximum) health")
            XCTAssertEqual(recap.isDefeated, testCase.defeated)
        }
    }

    func testGuardianRecapRejectsInvalidMaximumAndClampsHealth() throws {
        XCTAssertNil(GuardianRecap(health: 1, maximumHealth: 0))
        XCTAssertNil(GuardianRecap(health: 1, maximumHealth: -1))
        XCTAssertNil(GuardianRecap(health: 1, maximumHealth: .min))

        let negative = try XCTUnwrap(GuardianRecap(health: .min, maximumHealth: 24))
        XCTAssertEqual(negative, GuardianRecap(health: 0, maximumHealth: 24))
        XCTAssertTrue(negative.isDefeated)
        XCTAssertFalse(negative.isAlmostBeaten)

        let aboveMaximum = try XCTUnwrap(GuardianRecap(health: .max, maximumHealth: 24))
        XCTAssertEqual(aboveMaximum, GuardianRecap(health: 24, maximumHealth: 24))
        XCTAssertFalse(aboveMaximum.isDefeated)
        XCTAssertFalse(aboveMaximum.isAlmostBeaten)
    }

    func testGuardianRecapKeepsOneHealthAtFullOrAboveQuarterNeutral() throws {
        for maximum in 1...3 {
            let recap = try XCTUnwrap(GuardianRecap(health: 1, maximumHealth: maximum))
            XCTAssertFalse(recap.isAlmostBeaten, "One health is not low when the maximum is \(maximum)")
            XCTAssertFalse(recap.isDefeated)
        }
        XCTAssertTrue(try XCTUnwrap(GuardianRecap(health: 1, maximumHealth: 4)).isAlmostBeaten)
    }

    func testGuardianRecapQuarterBoundaryDoesNotOverflowAtLargestMaximum() throws {
        let quarter = Int.max / 4
        let low = try XCTUnwrap(GuardianRecap(health: quarter, maximumHealth: .max))
        let aboveQuarter = try XCTUnwrap(GuardianRecap(health: quarter + 1, maximumHealth: .max))
        let full = try XCTUnwrap(GuardianRecap(health: .max, maximumHealth: .max))
        XCTAssertTrue(low.isAlmostBeaten)
        XCTAssertFalse(low.isDefeated)
        XCTAssertFalse(aboveQuarter.isAlmostBeaten)
        XCTAssertFalse(full.isAlmostBeaten)
        XCTAssertEqual(full.health, Int.max)
    }

    // MARK: - Read-only blast preview

    private func blastPreviewFixture(holes: Set<BlastPreview.Cell> = []) throws -> Level {
        let level = try XCTUnwrap(Level(filename: "Rat_Level_1"))
        for cell in holes { level.tileAt(column: cell.column, row: cell.row)?.type = .empty }
        level.noShuffle = true
        _ = level.shuffle()
        let types: [SymbolType] = [.firecracker, .redPocket, .dumpling, .bowl, .lantern, .zodiac]
        for row in 0..<level.numRows {
            for column in 0..<level.numColumns {
                guard let symbol = level.symbol(atColumn: column, row: row) else { continue }
                symbol.type = types[(column + row * 2) % types.count]
                symbol.iceLayer = 0
                symbol.armorLayers = 0
                symbol.armorHitThisTurn = false
            }
        }
        return level
    }

    private func previewBoardState(_ level: Level) -> [String] {
        (0..<level.numRows).flatMap { row in
            (0..<level.numColumns).map { column in
                let tile = level.tileAt(column: column, row: row)
                guard let piece = level.symbol(atColumn: column, row: row) else {
                    return "\(column),\(row):empty:\(tile?.type.rawValue ?? -1):\(tile?.jellyCount ?? 0)"
                }
                return "\(column),\(row):\(ObjectIdentifier(piece)):\(piece.column),\(piece.row):\(piece.type.rawValue):"
                    + "\(piece.convertedFromType?.rawValue ?? "none"):\(piece.iceLayer):\(piece.armorLayers):\(piece.armorHitThisTurn):"
                    + "\(tile?.type.rawValue ?? -1):\(tile?.jellyCount ?? 0)"
            }
        }
    }

    func testBlastPreviewMatchesEveryCombinationAfterTheVirtualSwapWithoutMutatingState() throws {
        typealias Cell = BlastPreview.Cell
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        for combination in PowerUpCombination.allCases {
            for vertical in [false, true] {
                for edge in [false, true] {
                    let level = try blastPreviewFixture(holes: [Cell(column: 6, row: 6)])
                    let coordinate = edge ? 0 : 3
                    let a = try XCTUnwrap(level.symbol(atColumn: coordinate, row: coordinate))
                    let b = try XCTUnwrap(level.symbol(atColumn: coordinate + (vertical ? 0 : 1),
                                                      row: coordinate + (vertical ? 1 : 0)))
                    a.type = combination.demoTypes.0
                    b.type = combination.demoTypes.1
                    level.symbol(atColumn: 6, row: 5)?.armorLayers = 1
                    level.symbol(atColumn: 5, row: 6)?.iceLayer = 1
                    level.tileAt(column: 2, row: 2)?.jellyCount = 2
                    level.levelGoal.levelTarget = LevelTarget(zodiac: 7, jelly: 2, lightningCombos: 3)
                    level.detectPossibleSwaps()
                    let before = previewBoardState(level)
                    let goals = try encoder.encode(level.levelGoal)
                    let possibleSwaps = level.possibleSwaps
                    let swap = Swap(symbolA: a, symbolB: b)

                    let preview = try XCTUnwrap(level.blastPreview(for: swap), combination.title)
                    XCTAssertEqual(level.blastPreview(for: swap), preview, "Repeated reads must agree")
                    XCTAssertEqual(level.blastPreview(for: Swap(symbolA: b, symbolB: a)), preview,
                                   "Reversing the same swap must preserve its footprint")
                    XCTAssertEqual(preview.combination, combination)
                    XCTAssertEqual(previewBoardState(level), before)
                    XCTAssertEqual(try encoder.encode(level.levelGoal), goals)
                    XCTAssertEqual(level.possibleSwaps, possibleSwaps)
                    XCTAssertNil(level.lastSwappedSymbols)
                    XCTAssertFalse(preview.affectedCells.contains(Cell(column: 6, row: 6)))

                    // Only the test commits the swap, to compare with the gameplay planner.
                    level.performSwap(swap)
                    let chain = level.makeCombinationChain(combination, for: swap)
                    XCTAssertEqual(preview.affectedCells, Set(chain.symbols.map { Cell(column: $0.column, row: $0.row) }),
                                   "\(combination.title), vertical \(vertical), edge \(edge)")
                    XCTAssertEqual(preview.sourceCells, Set(chain.combinationSources.map { Cell(column: $0.column, row: $0.row) }))
                }
            }
        }
    }

    func testSingleLightningAndFivePreviewUsePostSwapPositionsAndIncludeProtectedHits() throws {
        typealias Cell = BlastPreview.Cell
        let hole = Cell(column: 4, row: 6)
        let level = try blastPreviewFixture(holes: [hole])
        let a = try XCTUnwrap(level.symbol(atColumn: 3, row: 3))
        let b = try XCTUnwrap(level.symbol(atColumn: 4, row: 3))
        let armored = try XCTUnwrap(level.symbol(atColumn: 4, row: 0))
        let frozen = try XCTUnwrap(level.symbol(atColumn: 0, row: 3))
        armored.armorLayers = 1
        frozen.iceLayer = 2
        a.type = .lightning
        b.type = .bowl
        let swap = Swap(symbolA: a, symbolB: b)
        let before = previewBoardState(level)
        let lightning = try XCTUnwrap(level.blastPreview(for: swap))
        let expectedCross = Set((0..<level.numRows).flatMap { row in
            (0..<level.numColumns).compactMap { column -> Cell? in
                guard level.symbol(atColumn: column, row: row) != nil, row == 3 || column == 4 else { return nil }
                return Cell(column: column, row: row)
            }
        })
        XCTAssertEqual(lightning.affectedCells, expectedCross)
        XCTAssertEqual(lightning.sourceCells, [Cell(column: 4, row: 3)])
        XCTAssertNil(lightning.combination)
        XCTAssertTrue(lightning.affectedCells.contains(Cell(column: 4, row: 0)))
        XCTAssertTrue(lightning.affectedCells.contains(Cell(column: 0, row: 3)))
        XCTAssertFalse(lightning.affectedCells.contains(hole))
        XCTAssertEqual(previewBoardState(level), before)

        a.type = .five
        armored.type = .bowlEnhanced
        frozen.type = .bowl
        let fiveBefore = previewBoardState(level)
        let five = try XCTUnwrap(level.blastPreview(for: swap))
        var expectedFive = Set((0..<level.numRows).flatMap { row in
            (0..<level.numColumns).compactMap { column -> Cell? in
                guard let piece = level.symbol(atColumn: column, row: row),
                      piece !== a, piece.type.isMatchableTo(.bowl) else { return nil }
                return piece === b ? Cell(column: 3, row: 3) : Cell(column: column, row: row)
            }
        })
        expectedFive.insert(Cell(column: 4, row: 3))
        XCTAssertEqual(five.affectedCells, expectedFive)
        XCTAssertEqual(five.sourceCells, [Cell(column: 4, row: 3)])
        XCTAssertEqual(level.blastPreview(for: Swap(symbolA: b, symbolB: a)), five)
        XCTAssertEqual(previewBoardState(level), fiveBefore)
    }

    func testEnhancedPreviewRequiresItsOwnMatchAndUsesClippedThreeByThreeAreas() throws {
        typealias Cell = BlastPreview.Cell
        let level = try blastPreviewFixture(holes: [Cell(column: 1, row: 1)])
        let enhanced = try XCTUnwrap(level.symbol(atColumn: 1, row: 0))
        let partner = try XCTUnwrap(level.symbol(atColumn: 0, row: 0))
        enhanced.type = .bowlEnhanced
        partner.type = .redPocket
        let swap = Swap(symbolA: enhanced, symbolB: partner)
        XCTAssertNil(level.blastPreview(for: swap), "Swapping an enhanced tile without matching it does not fire it")
        level.symbol(atColumn: 0, row: 1)?.type = .bowl
        level.symbol(atColumn: 0, row: 2)?.type = .bowl
        let before = previewBoardState(level)
        let preview = try XCTUnwrap(level.blastPreview(for: swap))
        XCTAssertEqual(preview.sourceCells, [Cell(column: 0, row: 0)])
        XCTAssertEqual(preview.affectedCells, [Cell(column: 0, row: 0), Cell(column: 1, row: 0), Cell(column: 0, row: 1)])
        XCTAssertEqual(previewBoardState(level), before)

        let otherLevel = try blastPreviewFixture()
        let a = try XCTUnwrap(otherLevel.symbol(atColumn: 3, row: 3))
        let b = try XCTUnwrap(otherLevel.symbol(atColumn: 4, row: 3))
        a.type = .bowlEnhanced
        b.type = .redPocket
        otherLevel.symbol(atColumn: 3, row: 2)?.type = .redPocket
        otherLevel.symbol(atColumn: 3, row: 4)?.type = .redPocket
        otherLevel.symbol(atColumn: 4, row: 2)?.type = .lantern
        otherLevel.symbol(atColumn: 4, row: 4)?.type = .lantern
        XCTAssertNil(otherLevel.blastPreview(for: Swap(symbolA: a, symbolB: b)),
                     "Matching only the normal partner must not forecast an enhanced blast")
    }

    func testTwoEnhancedPreviewsUnionOnlyTheSourcesThatActuallyMatch() throws {
        typealias Cell = BlastPreview.Cell
        let level = try blastPreviewFixture()
        let a = try XCTUnwrap(level.symbol(atColumn: 3, row: 3))
        let b = try XCTUnwrap(level.symbol(atColumn: 4, row: 3))
        a.type = .bowlEnhanced
        b.type = .redPocketEnhanced
        for row in [2, 4] {
            level.symbol(atColumn: 4, row: row)?.type = .bowl
            level.symbol(atColumn: 3, row: row)?.type = .redPocket
        }
        let swap = Swap(symbolA: a, symbolB: b)
        let preview = try XCTUnwrap(level.blastPreview(for: swap))
        XCTAssertEqual(preview.sourceCells, [Cell(column: 3, row: 3), Cell(column: 4, row: 3)])
        XCTAssertEqual(preview.affectedCells, Set((2...4).flatMap { row in (2...5).map { Cell(column: $0, row: row) } }))
        XCTAssertEqual(level.blastPreview(for: Swap(symbolA: b, symbolB: a)), preview)

        level.symbol(atColumn: 3, row: 2)?.type = .lantern
        level.symbol(atColumn: 3, row: 4)?.type = .lantern
        let onlyBowl = try XCTUnwrap(level.blastPreview(for: swap))
        XCTAssertEqual(onlyBowl.sourceCells, [Cell(column: 4, row: 3)])
        XCTAssertEqual(onlyBowl.affectedCells, Set((2...4).flatMap { row in (3...5).map { Cell(column: $0, row: row) } }))
    }

    func testBlastPreviewRejectsInvalidStaleAndProtectedInputs() throws {
        let level = try blastPreviewFixture()
        let a = try XCTUnwrap(level.symbol(atColumn: 3, row: 3))
        let b = try XCTUnwrap(level.symbol(atColumn: 4, row: 3))
        let swap = Swap(symbolA: a, symbolB: b)
        XCTAssertNil(level.blastPreview(for: swap))
        a.type = .lightning
        XCTAssertNotNil(level.blastPreview(for: swap))
        for protection in 0..<4 {
            a.armorLayers = protection == 0 ? 1 : 0
            a.armorHitThisTurn = protection == 1
            a.iceLayer = protection == 2 ? 1 : 0
            b.iceLayer = protection == 3 ? 1 : 0
            XCTAssertNil(level.blastPreview(for: swap))
        }
        a.armorLayers = 0
        a.armorHitThisTurn = false
        a.iceLayer = 0
        b.iceLayer = 0
        b.type = .lock
        XCTAssertNil(level.blastPreview(for: swap))
        b.type = .bowlEnhanced
        b.armorLayers = 1
        XCTAssertNil(level.blastPreview(for: swap), "A protected combination source does not get a preview")
        b.armorLayers = 0
        XCTAssertNil(level.blastPreview(for: Swap(symbolA: a, symbolB: a)))
        let far = try XCTUnwrap(level.symbol(atColumn: 6, row: 6))
        XCTAssertNil(level.blastPreview(for: Swap(symbolA: a, symbolB: far)))
        let stale = Symbol(column: a.column, row: a.row, symbolType: .lightning)
        XCTAssertNil(level.blastPreview(for: Swap(symbolA: stale, symbolB: b)))
        stale.column = .max
        stale.row = .min
        XCTAssertNil(level.blastPreview(for: Swap(symbolA: stale, symbolB: b)))
        a.column = 2
        XCTAssertNil(level.blastPreview(for: swap), "Coordinates must still identify the live source")
        a.column = 3
        XCTAssertNotNil(level.blastPreview(for: swap))
    }

    // MARK: - Localization

    func testChineseStringsCoverNewFeaturesWithMatchingPlaceholders() throws {
        for language in ["zh-Hans", "zh-Hant"] {
            let path = try XCTUnwrap(Bundle.main.path(forResource: "Localizable", ofType: "strings",
                                                      inDirectory: nil, forLocalization: language))
            let table = try XCTUnwrap(NSDictionary(contentsOfFile: path) as? [String: String])
            for key in ["KEEP GOING?", "Ruyi Swap", "DAILY RED ENVELOPE", "STAR CHESTS", "FESTIVAL FINALE!",
                        "Only %lld more pieces to go!", "LEVEL COMPLETE!", "OUT OF MOVES", "Lantern Harbor",
                        "Firecrackers + cascades · row %lld freezes in %lld moves",
                        "Lanterns + locks · column %lld locks in %lld moves", "🐰 Jade Rabbit", "Moon Blossom",
                        "Vault Lock", "moon blossoms"] {
                XCTAssertNotNil(table[key], "\(language) is missing \(key)")
            }
            let specifier = try NSRegularExpression(pattern: "%(?:\\d\\$)?(?:lld|@|lf|d)")
            func specifiers(_ text: String) -> [String] {
                specifier.matches(in: text, range: NSRange(text.startIndex..., in: text))
                    .map { (text as NSString).substring(with: $0.range) }.sorted()
            }
            for (key, value) in table {
                XCTAssertEqual(specifiers(key), specifiers(value), "\(language): \(key)")
            }
        }
    }

    func testRulesAreTaughtGraduallyAndNeverRepeated() {
        let curriculum = RuleCurriculum.shared
        func lessons(_ zodiac: ChineseZodiac, _ number: Int) -> [GameRule] {
            curriculum.lessons(for: LevelRef(zodiac: zodiac, number: number))
        }
        XCTAssertEqual(lessons(.rat, 1), [.goals, .swapMatch])
        XCTAssertEqual(curriculum.introductions[.lock], LevelRef(zodiac: .rat, number: 2))
        XCTAssertEqual(curriculum.introductions[.armor], LevelRef(zodiac: .rat, number: 5))
        XCTAssertEqual(curriculum.introductions[.ice], LevelRef(zodiac: .rat, number: 8))
        XCTAssertEqual(curriculum.introductions[.tigerGuardian], LevelRef(zodiac: .tiger, number: 15))
        XCTAssertEqual(curriculum.introductions[.blossom], LevelRef(zodiac: .rabbit, number: 1))
        XCTAssertEqual(curriculum.introductions[.vaultLock], LevelRef(zodiac: .rabbit, number: 6))
        XCTAssertEqual(curriculum.introductions[.rabbitGuardian], LevelRef(zodiac: .rabbit, number: 15))
        // The gold frame is on almost every board, but only its first two levels teach it.
        let armorLessons = curriculum.order.filter { lessons($0.zodiac, $0.number).contains(.armor) }
        XCTAssertEqual(armorLessons, [LevelRef(zodiac: .rat, number: 5), LevelRef(zodiac: .rat, number: 6)])

        var taught: [GameRule: Int] = [:]
        for level in curriculum.order {
            let rules = lessons(level.zodiac, level.number)
            XCTAssertLessThanOrEqual(rules.filter { $0.guardian == nil }.count, 3, "\(level) teaches too much at once")
            for rule in rules { taught[rule, default: 0] += 1 }
        }
        XCTAssertEqual(Set(taught.keys), Set(curriculum.rules), "every handbook rule is taught somewhere")
        for (rule, count) in taught { XCTAssertLessThanOrEqual(count, 2, "\(rule)") }
        XCTAssertTrue(curriculum.rules.contains(.doubleLock))
        XCTAssertEqual(curriculum.rules.first, .goals)
    }

    func testHandbookUnlocksRulesAsLevelsAreReached() {
        let curriculum = RuleCurriculum.shared
        let reached: Set<LevelRef> = [LevelRef(zodiac: .rat, number: 1), LevelRef(zodiac: .rat, number: 2)]
        let unlocked = curriculum.rules.filter { curriculum.isUnlocked($0, reached: reached.contains) }
        XCTAssertEqual(Set(unlocked), [.goals, .swapMatch, .lock, .lightning])

        let defaults = makeDefaults()
        XCTAssertTrue(RuleHandbookStore.seen(in: defaults).isEmpty)
        RuleHandbookStore.markSeen([.goals, .lock], in: defaults)
        RuleHandbookStore.markSeen([.lock, .ice], in: defaults)
        XCTAssertEqual(RuleHandbookStore.seen(in: defaults), [.goals, .lock, .ice])
    }
}
