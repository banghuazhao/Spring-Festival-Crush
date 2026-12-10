import XCTest
@testable import SpringFestivalCrush

@MainActor
final class PigMechanicsTests: XCTestCase {
    private typealias Recipe = [LevelData.FortuneIngredient]

    private func board(recipes: [Recipe], boss: Bool = false) -> LevelData {
        let data = LevelData(
            tiles: Array(repeating: Array(repeating: 1, count: 5), count: 5),
            moves: 20,
            levelGoal: .init(firstStarScore: 100, secondStarScore: 200, thirdStarScore: 300,
                             levelTarget: .init()),
            noShuffle: true
        )
        data.fortuneBowls = recipes
        if boss { data.boss = .init(kind: .pig, health: 100) }
        return data
    }

    private func clear(_ types: [SymbolType], resisted: Set<Int> = []) -> Chain {
        let chain = Chain(chainType: .single)
        for (column, type) in types.enumerated() {
            let symbol = Symbol(column: column, row: 0, symbolType: type)
            chain.add(symbol: symbol)
            if resisted.contains(column) { chain.resistedSymbols.insert(ObjectIdentifier(symbol)) }
        }
        return chain
    }

    func testOnlyTheActiveBowlReceivesCreditsAndAnEnhancedTileCountsTowardItsColor() {
        let level = Level(data: board(recipes: [
            [.init(symbol: "redPocket", count: 2), .init(symbol: "dumpling", count: 1)],
            [.init(symbol: "redPocket", count: 1), .init(symbol: "lantern", count: 1)]
        ]))
        XCTAssertEqual(level.currentFortuneBowlNumber, 1)
        XCTAssertEqual(level.levelGoal.levelTarget.fortuneBowls, 2)

        XCTAssertEqual(level.updateFortuneBowls(by: [clear([.dumpling, .redPocket, .lantern], resisted: [1])]), 0)
        XCTAssertEqual(level.currentFortuneBowl?.ingredients.map(\.remaining), [2, 0])
        XCTAssertEqual(level.updateFortuneBowls(by: [clear([.redPocketEnhanced, .redPocket, .redPocket, .lantern])]), 1)
        XCTAssertEqual(level.currentFortuneBowlNumber, 2)
        XCTAssertEqual(level.currentFortuneBowl?.ingredients.map(\.remaining), [1, 1], "Excess clears stay with the active bowl")
        XCTAssertEqual(level.levelGoal.levelTarget.fortuneBowls, 1)
        XCTAssertFalse(level.doesReachLevelTarget())

        let converted = clear([.lightning, .lantern])
        converted.symbols[0].convertedFromType = .redPocket
        XCTAssertEqual(level.updateFortuneBowls(by: [converted]), 1)
        XCTAssertNil(level.currentFortuneBowl)
        XCTAssertNil(level.currentFortuneBowlNumber)
        XCTAssertEqual(level.levelGoal.levelTarget.fortuneBowls, 0)
        XCTAssertEqual(level.updateFortuneBowls(by: [clear([.redPocket, .lantern])]), 0)
        XCTAssertTrue(level.doesReachLevelTarget())
    }

    func testPigShieldNeedsBothIngredientsInOneActionAndAwardsItsBonusOnce() throws {
        let level = Level(data: board(recipes: [
            [.init(symbol: "redPocket", count: 2), .init(symbol: "dumpling", count: 1)]
        ], boss: true))
        var boss = try XCTUnwrap(level.boss)
        XCTAssertEqual(boss.activeFeastMenu, [.redPocket, .dumpling])

        boss.receive(chains: [clear([.redPocket, .dumpling, .zodiac], resisted: [1])], cascadeDepth: 1)
        XCTAssertEqual(boss.creditedFeastIngredients, [.redPocket])
        XCTAssertFalse(boss.isFeastShieldOpen)
        XCTAssertEqual(boss.lastDamage, 1)

        boss.receive(chains: [clear([.dumplingEnhanced, .zodiac])], cascadeDepth: 2)
        XCTAssertTrue(boss.isFeastShieldOpen)
        XCTAssertEqual(boss.lastDamage, 13)
        boss.receive(chains: [clear([.redPocket, .dumpling, .zodiac])], cascadeDepth: 3)
        XCTAssertEqual(boss.lastDamage, 3)

        boss.finishBoardAction()
        XCTAssertFalse(boss.isFeastShieldOpen)
        XCTAssertTrue(boss.creditedFeastIngredients.isEmpty)
        XCTAssertEqual(boss.movesUntilAttack, 3)
        boss.receive(chains: [clear([.dumpling, .zodiac])], cascadeDepth: 1, completedBowls: 1)
        XCTAssertFalse(boss.isFeastShieldOpen)
        XCTAssertEqual(boss.lastDamage, 13, "Serving a bowl damages the Pig while the shield is closed")
    }

    func testMenuRotatesAfterThreePaidMovesWithoutChangingBoardTiles() throws {
        let level = Level(data: board(recipes: [
            [.init(symbol: "redPocket", count: 1), .init(symbol: "dumpling", count: 1)],
            [.init(symbol: "bowl", count: 1), .init(symbol: "lantern", count: 1)]
        ], boss: true))
        let initialMenu = try XCTUnwrap(level.boss).activeFeastMenu
        let symbols = level.shuffle()
        let initialTypes = symbols.map(\.type)
        level.finishBoardAction()
        XCTAssertEqual(level.boss?.movesUntilAttack, 3)

        for countdown in [2, 1] {
            level.finishBoardAction(advancesBellTimer: true)
            XCTAssertFalse(level.advanceBossTurn())
            XCTAssertEqual(level.boss?.movesUntilAttack, countdown)
            XCTAssertEqual(level.boss?.activeFeastMenu, initialMenu)
        }
        level.finishBoardAction(advancesBellTimer: true)
        XCTAssertTrue(level.advanceBossTurn())
        XCTAssertEqual(level.boss?.activeFeastMenu, [.bowl, .lantern])
        XCTAssertEqual(level.boss?.movesUntilAttack, 3)
        XCTAssertEqual(symbols.map(\.type), initialTypes)
        XCTAssertTrue(symbols.allSatisfy { !$0.isFrozen && $0.armorLayers == 0 })
    }

    func testRecipeValidationRejectsUnavailableRepeatedAndNonPositiveIngredients() {
        let red = LevelData.FortuneIngredient(symbol: "redPocket", count: 2)
        let dumpling = LevelData.FortuneIngredient(symbol: "dumpling", count: 1)
        let data = board(recipes: [[red, dumpling]], boss: true)
        data.possibleSymbols = ["redPocket", "dumpling", "lantern"]
        XCTAssertTrue(data.hasValidLayout)
        for recipe in [[red], [red, red],
                       [red, .init(symbol: "lock", count: 1)],
                       [red, .init(symbol: "bowl", count: 1)],
                       [red, .init(symbol: "dumpling", count: 0)]] {
            data.fortuneBowls = [recipe]
            XCTAssertFalse(data.hasValidLayout)
        }
        data.fortuneBowls = []
        XCTAssertFalse(data.hasValidLayout)
    }

    func testHintPrefersTheCurrentBowlOverAnEarlierUnrelatedMatch() throws {
        let level = Level(data: board(recipes: [
            [.init(symbol: "lantern", count: 2), .init(symbol: "redPocket", count: 1)]
        ]))
        _ = level.shuffle()
        let rows: [[SymbolType]] = [
            [.dumpling, .redPocket, .dumpling, .bowl, .lantern],
            [.redPocket, .dumpling, .bowl, .lantern, .bowl],
            [.lantern, .bowl, .lantern, .lantern, .redPocket],
            [.bowl, .redPocket, .dumpling, .bowl, .lantern],
            [.dumpling, .lantern, .bowl, .redPocket, .dumpling]
        ]
        for (row, types) in rows.enumerated() {
            for (column, type) in types.enumerated() {
                level.symbol(atColumn: column, row: row)?.type = type
            }
        }
        let irrelevant = try Swap(symbolA: XCTUnwrap(level.symbol(atColumn: 1, row: 0)),
                                  symbolB: XCTUnwrap(level.symbol(atColumn: 1, row: 1)))
        let helpful = try Swap(symbolA: XCTUnwrap(level.symbol(atColumn: 0, row: 2)),
                               symbolB: XCTUnwrap(level.symbol(atColumn: 1, row: 2)))
        level.possibleSwaps = [irrelevant, helpful]
        XCTAssertEqual(level.goalAwareHintSwap(), helpful)
    }
}
