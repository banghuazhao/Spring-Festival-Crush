import XCTest
@testable import SpringFestivalCrush

@MainActor
final class RoosterMechanicsTests: XCTestCase {
    private let bell = BlastPreview.Cell(column: 2, row: 3)

    private func makeData(hits: Int = 2) -> LevelData {
        let tiles = Array(repeating: Array(repeating: 1, count: 5), count: 5)
        let data = LevelData(
            tiles: tiles, moves: 20,
            levelGoal: .init(firstStarScore: 100, secondStarScore: 200, thirdStarScore: 300,
                             levelTarget: .init()), noShuffle: true
        )
        var bells = Array(repeating: Array(repeating: 0, count: 5), count: 5)
        bells[1][2] = hits
        data.morningBells = bells
        return data
    }

    private func status(in level: Level) -> Level.MorningBell? {
        level.morningBell(atColumn: bell.column, row: bell.row)
    }

    func testBellChargesOnlyFromOrthogonalClearsAndOncePerAction() throws {
        let level = Level(data: makeData())
        _ = level.shuffle()
        XCTAssertEqual(level.levelGoal.levelTarget.morningBells, 1)
        XCTAssertEqual(status(in: level)?.clearsRemaining, 2)

        let onBell = try XCTUnwrap(level.useHammer(atColumn: 2, row: 3))
        let diagonal = try XCTUnwrap(level.useHammer(atColumn: 1, row: 4))
        XCTAssertTrue(level.updateMorningBells(by: [onBell, diagonal]).isEmpty)
        XCTAssertEqual(status(in: level)?.clearsRemaining, 2)

        let above = try XCTUnwrap(level.useHammer(atColumn: 2, row: 4))
        let below = try XCTUnwrap(level.useHammer(atColumn: 2, row: 2))
        XCTAssertTrue(level.updateMorningBells(by: [above]).isEmpty)
        XCTAssertTrue(level.updateMorningBells(by: [below]).isEmpty)
        XCTAssertEqual(status(in: level)?.clearsRemaining, 1)
        level.finishBoardAction(advancesBellTimer: true)
        XCTAssertEqual(status(in: level)?.movesRemaining, 3)

        level.finishBoardAction(advancesBellTimer: true)
        level.finishBoardAction(advancesBellTimer: true)
        XCTAssertEqual(status(in: level)?.movesRemaining, 1)
        let beside = try XCTUnwrap(level.useHammer(atColumn: 3, row: 3))
        XCTAssertEqual(level.updateMorningBells(by: [beside]), [bell])
        level.finishBoardAction(advancesBellTimer: true)
        XCTAssertNil(status(in: level))
        XCTAssertEqual(level.levelGoal.levelTarget.morningBells, 0)
        XCTAssertTrue(level.doesReachLevelTarget())
    }

    func testBellExpiresOnThirdMissAndFreeActionsDoNotTick() throws {
        let level = Level(data: makeData())
        _ = level.shuffle()
        let first = try XCTUnwrap(level.useHammer(atColumn: 2, row: 2))
        XCTAssertTrue(level.updateMorningBells(by: [first]).isEmpty)
        level.finishBoardAction()
        level.finishBoardAction()
        XCTAssertEqual(status(in: level)?.movesRemaining, 3)

        for expected in [2, 1] {
            level.finishBoardAction(advancesBellTimer: true)
            XCTAssertEqual(status(in: level)?.movesRemaining, expected)
        }
        level.finishBoardAction(advancesBellTimer: true)
        XCTAssertNil(status(in: level)?.movesRemaining)
        XCTAssertEqual(status(in: level)?.clearsRemaining, 2)
        XCTAssertEqual(level.levelGoal.levelTarget.morningBells, 1)
    }

    func testRoosterDamageInterruptAndMarkedColumnFrost() throws {
        let data = makeData(hits: 1)
        data.boss = .init(kind: .rooster, health: 50)
        let level = Level(data: data)
        _ = level.shuffle()
        let ordinary = Chain(chainType: .single)
        ordinary.add(symbol: Symbol(column: 0, row: 0, symbolType: .zodiac))
        level.boss?.receive(chains: [ordinary], cascadeDepth: 1, rungBells: 1)
        XCTAssertEqual(level.boss?.health, 41)
        XCTAssertFalse(level.boss?.crowInterrupted == true)

        let pair = Chain(chainType: .combination)
        pair.combination = .fiveLightning
        level.boss?.receive(chains: [pair], cascadeDepth: 1)
        XCTAssertEqual(level.boss?.health, 35)
        XCTAssertTrue(level.boss?.crowInterrupted == true)
        for _ in 0..<3 { XCTAssertFalse(level.advanceBossTurn()) }
        XCTAssertFalse(level.boss?.crowInterrupted == true)
        let markedColumn = try XCTUnwrap(level.boss).nextAttackLane % level.numColumns
        XCTAssertFalse(level.advanceBossTurn())
        XCTAssertFalse(level.advanceBossTurn())
        XCTAssertTrue(level.advanceBossTurn())
        for column in 0..<level.numColumns {
            let frozen = (0..<level.numRows).filter { level.symbol(atColumn: column, row: $0)?.isFrozen == true }
            XCTAssertEqual(frozen.count, column == markedColumn ? 2 : 0)
        }
    }

    func testBellLayoutRequiresPlayableNonoverlappingTiles() {
        let data = makeData()
        XCTAssertTrue(data.hasValidLayout)
        data.morningBells?[1][2] = 3
        XCTAssertFalse(data.hasValidLayout)
        data.morningBells?[1][2] = 2
        var jelly = Array(repeating: Array(repeating: 0, count: 5), count: 5)
        jelly[1][2] = 1
        data.jelly = jelly
        XCTAssertFalse(data.hasValidLayout)
    }
}
