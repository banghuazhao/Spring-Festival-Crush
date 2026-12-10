import XCTest
@testable import SpringFestivalCrush

@MainActor
final class DogMechanicsTests: XCTestCase {
    private typealias Cell = BlastPreview.Cell
    private typealias Seal = LevelData.FortuneSeal

    private func board(paths: [[Seal]]) -> LevelData {
        let data = LevelData(
            tiles: Array(repeating: Array(repeating: 1, count: 5), count: 5),
            moves: 20,
            levelGoal: .init(firstStarScore: 100, secondStarScore: 200, thirdStarScore: 300,
                             levelTarget: .init()),
            noShuffle: true
        )
        data.fortunePaths = paths
        return data
    }

    private func clear(_ cells: [Cell], resisted: Set<Cell> = []) -> Chain {
        let chain = Chain(chainType: .single)
        for cell in cells {
            let symbol = Symbol(column: cell.column, row: cell.row, symbolType: .lantern)
            chain.add(symbol: symbol)
            if resisted.contains(cell) { chain.resistedSymbols.insert(ObjectIdentifier(symbol)) }
        }
        return chain
    }

    func testPathOnlyAdvancesFromTheNextSealWithoutRememberingEarlierClears() {
        let level = Level(data: board(paths: [[
            .init(column: 1, row: 1), .init(column: 2, row: 1),
            .init(column: 2, row: 2), .init(column: 3, row: 2)
        ]]))
        let start = Cell(column: 1, row: 3)
        let second = Cell(column: 2, row: 3)
        let third = Cell(column: 2, row: 2)
        let endpoint = Cell(column: 3, row: 2)
        XCTAssertEqual(level.fortunePaths[0].cells, [start, second, third, endpoint])
        XCTAssertEqual(level.levelGoal.levelTarget.fortunePaths, 1)

        XCTAssertTrue(level.updateFortunePaths(by: [clear([start, endpoint], resisted: [start])]).isEmpty)
        XCTAssertEqual(level.fortunePaths[0].clearedCount, 0)
        XCTAssertTrue(level.updateFortunePaths(by: [clear([start, second, endpoint])]).isEmpty)
        XCTAssertEqual(level.fortunePaths[0].clearedCount, 2)
        XCTAssertTrue(level.updateFortunePaths(by: [clear([third])]).isEmpty)
        XCTAssertEqual(level.fortunePaths[0].clearedCount, 3)
        XCTAssertFalse(level.doesReachLevelTarget())
        XCTAssertEqual(level.updateFortunePaths(by: [clear([endpoint])]), [endpoint])
        XCTAssertTrue(level.updateFortunePaths(by: [clear([endpoint])]).isEmpty)
        XCTAssertEqual(level.levelGoal.levelTarget.fortunePaths, 0)
        XCTAssertTrue(level.doesReachLevelTarget())
    }

    func testOneBlastCanCompleteTwoDisjointPaths() {
        let level = Level(data: board(paths: [
            [.init(column: 0, row: 4), .init(column: 1, row: 4)],
            [.init(column: 3, row: 4), .init(column: 4, row: 4)]
        ]))
        let endpoints = level.updateFortunePaths(by: [clear((0..<5).map { Cell(column: $0, row: 0) })])
        XCTAssertEqual(endpoints, [Cell(column: 1, row: 0), Cell(column: 4, row: 0)])
        XCTAssertTrue(level.fortunePaths.allSatisfy(\.isComplete))
        XCTAssertEqual(level.levelGoal.levelTarget.fortunePaths, 0)
    }

    func testDogBoostsDamageForTwoPaidMovesAndDoesNotLockUnfinishedSeals() throws {
        let data = board(paths: [
            [.init(column: 0, row: 4), .init(column: 1, row: 4)],
            [.init(column: 4, row: 0), .init(column: 4, row: 1)]
        ])
        data.boss = .init(kind: .dog, health: 70)
        let level = Level(data: data)
        _ = level.shuffle()
        let match = Chain(chainType: .single)
        match.add(symbol: Symbol(column: 0, row: 0, symbolType: .zodiac))
        level.boss?.receive(chains: [match], cascadeDepth: 1)
        XCTAssertEqual(level.boss?.health, 69)

        let completed = level.updateFortunePaths(by: [clear([.init(column: 0, row: 0), .init(column: 1, row: 0)])])
        level.boss?.receive(chains: [match], cascadeDepth: 1, completedPaths: completed.count)
        XCTAssertEqual(level.boss?.health, 54)
        XCTAssertFalse(level.advanceBossTurn())
        XCTAssertEqual(level.boss?.gateOpenMovesRemaining, 2)
        XCTAssertFalse(level.advanceBossTurn())
        XCTAssertEqual(level.boss?.gateOpenMovesRemaining, 1)
        XCTAssertFalse(level.advanceBossTurn(), "The last open move still skips the scheduled lock")
        XCTAssertFalse(level.boss?.isGateOpen == true)

        let lane = try XCTUnwrap(level.boss).nextAttackLane % level.numColumns
        XCTAssertEqual(lane, 4)
        XCTAssertFalse(level.advanceBossTurn())
        XCTAssertFalse(level.advanceBossTurn())
        XCTAssertTrue(level.advanceBossTurn())
        XCTAssertEqual(level.symbol(atColumn: lane, row: 2)?.type, .lock)
        XCTAssertEqual(level.symbol(atColumn: lane, row: 1)?.type, .lock)
        XCTAssertNotEqual(level.symbol(atColumn: lane, row: 4)?.type, .lock)
        XCTAssertNotEqual(level.symbol(atColumn: lane, row: 3)?.type, .lock)
    }

    func testFreePathCompletionGrantsTwoPaidMovesAndLastPathOpensGatePermanently() {
        var encounter = BossEncounter(configuration: .init(kind: .dog, health: 72), fortunePathCount: 2)
        encounter.receive(chains: [], cascadeDepth: 1, completedPaths: 1)
        encounter.finishBoardAction()
        encounter.finishBoardAction()
        XCTAssertEqual(encounter.gateOpenMovesRemaining, 2)
        XCTAssertFalse(encounter.advanceTurn())
        XCTAssertEqual(encounter.gateOpenMovesRemaining, 1)
        XCTAssertFalse(encounter.advanceTurn())
        XCTAssertFalse(encounter.isGateOpen)

        encounter.receive(chains: [], cascadeDepth: 1, completedPaths: 1)
        for _ in 0..<6 { XCTAssertFalse(encounter.advanceTurn()) }
        XCTAssertTrue(encounter.isGateOpen)
        XCTAssertNil(encounter.gateOpenMovesRemaining)
        XCTAssertEqual(encounter.health, 48)
    }

    func testLayoutRejectsDisconnectedPathsOverlapAndUnplayableCells() {
        let a = Seal(column: 0, row: 0)
        let b = Seal(column: 1, row: 0)
        let c = Seal(column: 1, row: 1)
        let data = board(paths: [[a, b, c]])
        XCTAssertTrue(data.hasValidLayout)
        data.fortunePaths = [[a, c]]
        XCTAssertFalse(data.hasValidLayout)
        data.fortunePaths = [[a, b], [b, c]]
        XCTAssertFalse(data.hasValidLayout)
        data.fortunePaths = [[a, b, a]]
        XCTAssertFalse(data.hasValidLayout)
        data.fortunePaths = [[a, b]]
        var bells = Array(repeating: Array(repeating: 0, count: 5), count: 5)
        bells[0][1] = 1
        data.morningBells = bells
        XCTAssertFalse(data.hasValidLayout)
    }
}
