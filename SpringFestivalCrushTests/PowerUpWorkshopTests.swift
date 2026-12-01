import XCTest
@testable import SpringFestivalCrush

@MainActor
final class PowerUpWorkshopTests: XCTestCase {
    func testEachRecipeWinsOnItsExactPairWithoutCampaignRewards() async throws {
        let game = GameModel()
        let coins = game.coins
        let lives = game.lives
        let campaignWins = game.lifetimeLevelWins

        for combination in PowerUpCombination.allCases {
            game.prepareWorkshop(.recipe(combination))
            await game.setupNewGame()

            XCTAssertEqual(game.movesLeft, 1)
            let swap = try XCTUnwrap(game.suggestedIdleSwap())
            XCTAssertEqual(PowerUpCombination(swap.symbolA.type, swap.symbolB.type), combination)
            await game.handleSwipe(swap)

            XCTAssertEqual(game.gameState, .win, combination.title)
            XCTAssertEqual(game.movesLeft, 0)
            XCTAssertNil(game.victorySummary)
            XCTAssertNil(game.continueOffer)
            XCTAssertEqual(game.coins, coins)
            XCTAssertEqual(game.lives, lives)
            XCTAssertEqual(game.lifetimeLevelWins, campaignWins)
        }
    }

    func testSinglePowerUpDoesNotPassPairPracticeAndRetryRestoresTheBoard() async throws {
        let game = GameModel()
        let lives = game.lives
        game.prepareWorkshop(.recipe(.fiveFive))
        await game.setupNewGame()
        let five = try XCTUnwrap(game.level.symbol(atColumn: 1, row: 2))
        let normal = try XCTUnwrap(game.level.symbol(atColumn: 0, row: 2))
        await game.handleSwipe(Swap(symbolA: five, symbolB: normal))

        XCTAssertEqual(game.gameState, .lose)
        XCTAssertNil(game.continueOffer)
        XCTAssertEqual(game.lives, lives)

        await game.onTapRestartLevel()
        XCTAssertEqual(game.gameState, .inProgress)
        XCTAssertEqual(game.movesLeft, 1)
        XCTAssertEqual(game.level.symbol(atColumn: 1, row: 2)?.type, .five)
        XCTAssertEqual(game.level.symbol(atColumn: 2, row: 2)?.type, .five)
    }

    func testLightningPuzzleMakesLightningThenClearsBothLocks() async throws {
        let game = GameModel()
        game.prepareWorkshop(.lightningChallenge)
        await game.setupNewGame()
        XCTAssertEqual(game.movesLeft, 2)

        await game.handleSwipe(try XCTUnwrap(game.suggestedIdleSwap()))

        XCTAssertEqual(game.gameState, .inProgress)
        XCTAssertEqual(game.movesLeft, 1)
        XCTAssertEqual(game.level.levelGoal.levelTarget.lock, 2)
        XCTAssertEqual(game.level.symbol(atColumn: 2, row: 2)?.type, .lightning)
        await game.handleSwipe(try XCTUnwrap(game.suggestedIdleSwap()))

        XCTAssertEqual(game.gameState, .win)
        XCTAssertEqual(game.level.levelGoal.levelTarget.lock, 0)
        XCTAssertEqual(game.level.levelGoal.levelTarget.lightningCombos, 0)
    }
}
