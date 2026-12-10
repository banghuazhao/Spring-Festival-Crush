import XCTest
@testable import SpringFestivalCrush

@MainActor
final class MonkeyMechanicsTests: XCTestCase {
    private func makeData(withPowerUps: Bool = false) -> LevelData {
        let data = LevelData(
            tiles: [
                [withPowerUps ? 4 : 1, withPowerUps ? 4 : 1, 9, 1, 1],
                [1, 1, 1, 1, 1],
                [1, 1, 1, 1, 1],
                [1, 1, 1, 1, 9],
                [1, 1, 1, 1, 1]
            ],
            moves: 20,
            levelGoal: .init(firstStarScore: 100, secondStarScore: 200, thirdStarScore: 300,
                             levelTarget: .init(ingredient: 1)),
            noShuffle: true
        )
        data.peaches = [.init(column: 2, row: 0)]
        data.peachBaskets = [.init(column: 2, row: 2), .init(column: 2, row: 4)]
        return data
    }

    func testGravityStopsAtTheFirstBasketEvenWhenSeveralCellsAreOpen() throws {
        let data = makeData()
        XCTAssertTrue(data.hasValidLayout)
        let level = Level(data: data)
        _ = level.shuffle()
        let peach = try XCTUnwrap(level.symbol(atColumn: 2, row: 4))
        XCTAssertTrue(peach.isPeach)
        XCTAssertEqual(level.levelGoal.levelTarget.peachDelivery, 1)

        // The higher basket catches the peach before it reaches the bottom.
        for row in 0..<4 {
            _ = try XCTUnwrap(level.useHammer(atColumn: 2, row: row))
        }
        _ = level.fillHoles()
        XCTAssertTrue(level.symbol(atColumn: 2, row: 2) === peach)
        XCTAssertFalse(level.symbol(atColumn: 2, row: 0)?.isPeach == true)

        let collected = level.collectDeliveries()
        XCTAssertEqual(collected.count, 1)
        XCTAssertTrue(collected.first === peach)
        XCTAssertNil(level.symbol(atColumn: 2, row: 2))
        XCTAssertEqual(level.levelGoal.levelTarget.peachDelivery, 0)
        XCTAssertEqual(level.levelGoal.levelTarget.ingredient, 1)
        XCTAssertTrue(level.collectDeliveries().isEmpty)
    }

    func testPeachRemainsWhenToolsAndPowerUpsTargetIt() throws {
        let level = Level(data: makeData(withPowerUps: true))
        _ = level.shuffle()
        let peach = try XCTUnwrap(level.symbol(atColumn: 2, row: 4))
        let firstFive = try XCTUnwrap(level.symbol(atColumn: 0, row: 4))
        let secondFive = try XCTUnwrap(level.symbol(atColumn: 1, row: 4))
        XCTAssertFalse(peach.isSwappable)
        XCTAssertFalse(level.isPossibleSwap(.init(symbolA: secondFive, symbolB: peach)))
        XCTAssertNil(level.useHammer(atColumn: peach.column, row: peach.row))

        let swap = Swap(symbolA: firstFive, symbolB: secondFive)
        let preview = try XCTUnwrap(level.blastPreview(for: swap))
        XCTAssertFalse(preview.affectedCells.contains(.init(column: peach.column, row: peach.row)))
        level.performSwap(swap)
        let chains = try XCTUnwrap(level.tryActivateSpecialSwap(swap))
        XCTAssertFalse(chains.flatMap(\.clearedSymbols).contains { $0 === peach })
        XCTAssertTrue(level.symbol(atColumn: 2, row: 4) === peach)
        level.updateLevelTarget(by: chains)
        XCTAssertEqual(level.levelGoal.levelTarget.peachDelivery, 1)
    }

    func testGuardianMarkRotatesAndSecondCascadeRevealsEveryBasketForTheAction() {
        let left = BlastPreview.Cell(column: 1, row: 2)
        let right = BlastPreview.Cell(column: 4, row: 1)
        var boss = BossEncounter(configuration: .init(kind: .monkey, health: 50), peachBaskets: [right, left], peachCount: 4)
        XCTAssertEqual(boss.markedPeachBasket, left)
        boss.receivePeachDeliveries(at: [right])
        XCTAssertEqual(boss.health, 50)

        XCTAssertFalse(boss.advanceTurn())
        XCTAssertFalse(boss.advanceTurn())
        XCTAssertTrue(boss.advanceTurn())
        XCTAssertEqual(boss.markedPeachBasket, right)
        boss.receivePeachDeliveries(at: [right])
        XCTAssertEqual(boss.health, 38)

        let match = Chain(chainType: .single)
        match.add(symbol: Symbol(column: 0, row: 0, symbolType: .zodiac))
        boss.receive(chains: [match], cascadeDepth: 2)
        XCTAssertEqual(boss.health, 37)
        XCTAssertTrue(boss.revealsPeachBaskets)
        boss.receivePeachDeliveries(at: [left])
        XCTAssertEqual(boss.health, 25)
        boss.finishBoardAction()
        XCTAssertFalse(boss.revealsPeachBaskets)
        boss.receivePeachDeliveries(at: [left])
        XCTAssertEqual(boss.health, 25)
        XCTAssertNil(boss.markedPeachBasket)
    }

    func testPeachRoutesRejectInvalidAndAmbiguousPositions() {
        let data = makeData()
        data.peachBaskets = [.init(column: 0, row: 2)]
        XCTAssertFalse(data.hasValidLayout, "Every peach needs a basket below it in the same column")
        data.peachBaskets = [.init(column: 2, row: -1)]
        XCTAssertFalse(data.hasValidLayout)
        data.peachBaskets = [.init(column: 2, row: 2)]
        XCTAssertTrue(data.hasValidLayout)
        data.stationGifts = [.init(kind: .sun, column: 2, row: 0)]
        data.deliveryStations = [.init(kind: .sun, column: 0)]
        XCTAssertFalse(data.hasValidLayout, "A station gift cannot also be a peach")
    }
}
