import Foundation

enum PowerUpPractice: Identifiable, Equatable {
    case recipe(PowerUpCombination)
    case lightningChallenge

    var id: String {
        switch self {
        case let .recipe(combination): combination.id
        case .lightningChallenge: "lightning-challenge"
        }
    }

    var title: String {
        switch self {
        case let .recipe(combination):
            let recipe = String(localized: String.LocalizationValue(combination.title))
            return String(localized: "Practice \(recipe)")
        case .lightningChallenge:
            return String(localized: "Lightning challenge")
        }
    }

    var instructions: String {
        switch self {
        case .recipe:
            String(localized: "Swap the two power-ups in the middle to try the recipe.")
        case .lightningChallenge:
            String(localized: "Make a T-shaped match to create Lightning. Then swap Lightning up to blast both locks.")
        }
    }

    // Authored from top to bottom, just like campaign boards.
    var opening: [[SymbolType]] {
        switch self {
        case let .recipe(combination):
            let pair = combination.demoTypes
            return [
                [.bowl, .redPocket, .dumpling, .firecracker, .lantern],
                [.redPocket, .dumpling, .firecracker, .lantern, .bowl],
                [.dumpling, pair.0, pair.1, .bowl, .redPocket],
                [.firecracker, .lantern, .bowl, .redPocket, .dumpling],
                [.lantern, .bowl, .redPocket, .dumpling, .firecracker],
            ]
        case .lightningChallenge:
            return [
                [.bowl, .lantern, .firecracker, .dumpling, .redPocket],
                [.lock, .bowl, .firecracker, .lantern, .lock],
                [.lantern, .firecracker, .dumpling, .firecracker, .bowl],
                [.dumpling, .redPocket, .firecracker, .bowl, .lantern],
                [.bowl, .lantern, .redPocket, .dumpling, .bowl],
            ]
        }
    }

    // These four refills settle the T match without a cascade, leaving Lightning below the locks.
    var scriptedRefills: [SymbolType] {
        self == .lightningChallenge ? [.redPocket, .bowl, .firecracker, .lantern] : []
    }

    func makeLevel() -> Level {
        let target: LevelTarget
        switch self {
        case let .recipe(combination):
            target = LevelTarget(
                lightningCombos: combination.lightningCount > 0 ? combination.lightningCount : nil,
                fiveCombos: combination.fiveCount > 0 ? combination.fiveCount : nil,
                enhancedCombos: combination.enhancedCount > 0 ? combination.enhancedCount : nil
            )
        case .lightningChallenge:
            target = LevelTarget(lock: 2, lightningCombos: 1)
        }
        let tiles = opening.map { row in
            row.map { $0 == .lock ? Tile.TileType.lock.rawValue : Tile.TileType.normal.rawValue }
        }
        return Level(data: LevelData(tiles: tiles, moves: self == .lightningChallenge ? 2 : 1,
                                     levelGoal: LevelGoal(firstStarScore: 0, secondStarScore: 0,
                                                          thirdStarScore: 0, levelTarget: target), noShuffle: true))
    }

    func suggestedSwap(on level: Level, movesLeft: Int) -> Swap? {
        let positions: (column: Int, row: Int, neighborColumn: Int, neighborRow: Int)
        switch self {
        case .recipe:
            positions = (1, 2, 2, 2)
        case .lightningChallenge:
            positions = movesLeft == 2 ? (2, 1, 2, 2) : (2, 2, 2, 3)
        }
        guard let first = level.symbol(atColumn: positions.column, row: positions.row),
              let second = level.symbol(atColumn: positions.neighborColumn, row: positions.neighborRow) else { return nil }
        if self == .lightningChallenge, movesLeft == 1, first.type != .lightning { return nil }
        let swap = Swap(symbolA: first, symbolB: second)
        return level.isPossibleSwap(swap) ? swap : nil
    }
}
