import XCTest
@testable import SpringFestivalCrush

@MainActor
final class GoatMechanicsTests: XCTestCase {
    private func makeData(tiles: [[Int]] = Array(repeating: [1, 1, 1], count: 3)) -> LevelData {
        LevelData(tiles: tiles, moves: 20,
                  levelGoal: .init(firstStarScore: 100, secondStarScore: 200, thirdStarScore: 300,
                                   levelTarget: .init()), noShuffle: true)
    }

    func testPlotBloomsOnlyAfterSeparateBoardActions() throws {
        let data = makeData()
        data.meadow = [[2, 0, 0], [0, 0, 0], [0, 0, 0]]
        let level = Level(data: data)
        _ = level.shuffle()

        let plot = BlastPreview.Cell(column: 0, row: 2)
        XCTAssertEqual(level.meadowLayersAt(column: 0, row: 2), 2)
        XCTAssertEqual(level.meadowLayersAt(column: 0, row: 0), 0)
        XCTAssertEqual(level.levelGoal.levelTarget.meadow, 1, "The objective counts plots")

        let first = try XCTUnwrap(level.useHammer(atColumn: plot.column, row: plot.row))
        XCTAssertTrue(level.updateLevelTarget(by: [first]).isEmpty)
        XCTAssertEqual(level.meadowLayersAt(column: plot.column, row: plot.row), 1)
        XCTAssertFalse(level.doesReachLevelTarget())

        _ = level.topUpSymbols()
        let sameAction = try XCTUnwrap(level.useHammer(atColumn: plot.column, row: plot.row))
        XCTAssertTrue(level.updateLevelTarget(by: [sameAction]).isEmpty)
        XCTAssertEqual(level.meadowLayersAt(column: plot.column, row: plot.row), 1)

        level.finishBoardAction()
        _ = level.topUpSymbols()
        let nextAction = try XCTUnwrap(level.useHammer(atColumn: plot.column, row: plot.row))
        XCTAssertEqual(level.updateLevelTarget(by: [nextAction]), [plot])
        XCTAssertEqual(level.meadowLayersAt(column: plot.column, row: plot.row), 0)
        XCTAssertTrue(level.updateLevelTarget(by: [nextAction]).isEmpty)
        XCTAssertTrue(level.doesReachLevelTarget())
    }

    func testCrackingArmorDoesNotGrowAPlotUntilTheTileClears() throws {
        let data = makeData()
        data.meadow = [[1, 0, 0], [0, 0, 0], [0, 0, 0]]
        data.armor = [[1, 0, 0], [0, 0, 0], [0, 0, 0]]
        let level = Level(data: data)
        _ = level.shuffle()

        let first = try XCTUnwrap(level.useHammer(atColumn: 0, row: 2))
        XCTAssertTrue(level.updateLevelTarget(by: [first]).isEmpty)
        XCTAssertEqual(level.meadowLayersAt(column: 0, row: 2), 1)

        level.finishBoardAction()
        let second = try XCTUnwrap(level.useHammer(atColumn: 0, row: 2))
        XCTAssertEqual(level.updateLevelTarget(by: [second]), [.init(column: 0, row: 2)])
    }

    func testCloudShieldRotatesAmongUnfinishedRowsAndStaysDownAfterAllFlowers() {
        var guardian = BossEncounter(configuration: .init(kind: .goat, health: 40), meadowPlotRows: [5, 5, 3, 1])
        let goat = Chain(chainType: .single)
        goat.add(symbol: Symbol(column: 1, row: 4, symbolType: .zodiac))
        XCTAssertEqual(guardian.shieldedMeadowRow, 5)
        guardian.receive(chains: [goat], cascadeDepth: 1)
        XCTAssertEqual(guardian.health, 40)

        XCTAssertFalse(guardian.advanceTurn())
        XCTAssertFalse(guardian.advanceTurn())
        XCTAssertTrue(guardian.advanceTurn())
        XCTAssertEqual(guardian.shieldedMeadowRow, 3)

        guardian.receive(chains: [goat], cascadeDepth: 1, meadowBlooms: [.init(column: 0, row: 1)])
        XCTAssertEqual(guardian.health, 34)
        XCTAssertEqual(guardian.shieldedMeadowRow, 3)

        guardian.receive(chains: [goat], cascadeDepth: 2, meadowBlooms: [.init(column: 0, row: 3)])
        XCTAssertEqual(guardian.health, 27)
        XCTAssertNil(guardian.shieldedMeadowRow)

        XCTAssertFalse(guardian.advanceTurn())
        XCTAssertFalse(guardian.advanceTurn())
        XCTAssertTrue(guardian.advanceTurn())
        XCTAssertEqual(guardian.shieldedMeadowRow, 5)

        guardian.receive(chains: [], cascadeDepth: 1, meadowBlooms: [.init(column: 0, row: 5), .init(column: 2, row: 5)])
        XCTAssertEqual(guardian.health, 15)
        XCTAssertNil(guardian.shieldedMeadowRow)
        XCTAssertFalse(guardian.canRaiseMeadowShield)
        for _ in 0..<guardian.configuration.attackInterval { XCTAssertFalse(guardian.advanceTurn()) }
        guardian.receive(chains: [goat], cascadeDepth: 1)
        XCTAssertEqual(guardian.health, 14)
    }

    func testMeadowLayoutRejectsInvalidDepthAndNonNormalCells() {
        let data = makeData(tiles: [[1, 1, 0], [1, 1, 2], [1, 1, 1]])
        data.meadow = [[0, 0, 0], [0, 0, 0], [3, 0, 0]]
        XCTAssertTrue(data.hasValidLayout)

        data.meadow?[0][2] = 1
        XCTAssertFalse(data.hasValidLayout)
        data.meadow?[0][2] = 0
        data.meadow?[1][2] = 1
        XCTAssertFalse(data.hasValidLayout)
        data.meadow?[1][2] = 0
        data.meadow?[2][0] = 4
        XCTAssertFalse(data.hasValidLayout)

        data.meadow = nil
        data.boss = .init(kind: .goat, health: 20)
        XCTAssertFalse(data.hasValidLayout)
    }
}
