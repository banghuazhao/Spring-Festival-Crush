import Foundation

enum DeliveryStationKind: String, Codable {
    case sun, moon, cloud
}

class LevelData: Codable {
    struct DeliveryStation: Codable {
        let kind: DeliveryStationKind
        let column: Int
    }

    struct StationGift: Codable {
        let kind: DeliveryStationKind
        let column: Int
        /// Zero-based row counted from the top, like the tiles grid.
        let row: Int
    }

    struct PeachPosition: Codable, Hashable {
        let column: Int
        /// Zero-based row counted from the top, like the tiles grid.
        let row: Int
    }

    struct FortuneSeal: Codable, Hashable {
        let column: Int
        /// Zero-based row counted from the top, like the tiles grid.
        let row: Int
    }

    struct FortuneIngredient: Codable {
        let symbol: String
        let count: Int
    }

    let tiles: [[Int]]
    var possibleSymbols: [String]?
    let moves: Int
    let levelGoal: LevelGoal
    var bgMusic: String?
    var noShuffle: Bool?
    // Same shape as `tiles`. Value = jelly layers to place under that cell (0/omitted = none).
    var jelly: [[Int]]?
    // Same shape as `tiles`. Each positive value is the clears needed to bloom one plot.
    var meadow: [[Int]]?
    // Same shape as `tiles`. A positive value counts adjacent clearing actions needed to ring a bell.
    var morningBells: [[Int]]?
    // Same shape as `tiles`. Value = ice layers wrapping the symbol spawned there (0/omitted = none).
    var ice: [[Int]]?
    // Optional countdown timer, in seconds. When set, running out of time loses the level
    // in addition to running out of moves.
    var timeLimit: Int?
    var armor: [[Int]]?
    var snow: Bool?
    // Author's note only. Briefings teach from RuleCurriculum, so a rule isn't repeated on every level.
    var mechanicHint: String?
    var difficulty: Int?
    var boss: BossConfiguration?
    var deliveryStations: [DeliveryStation]?
    var stationGifts: [StationGift]?
    var peachBaskets: [PeachPosition]?
    var peaches: [PeachPosition]?
    // Each path lists its seals from the starting seal to the fortune pouch.
    var fortunePaths: [[FortuneSeal]]?
    // Each recipe lists the ingredients in one bowl. Bowls are filled in order.
    var fortuneBowls: [[FortuneIngredient]]?

    var normalSymbolPalette: [SymbolType] {
        guard let possibleSymbols else { return SymbolType.normalMatchableTypes }
        let allowed = Set(possibleSymbols.compactMap(SymbolType.init(rawValue:)))
        return SymbolType.normalMatchableTypes.filter(allowed.contains)
    }

    init(tiles: [[Int]], moves: Int, levelGoal: LevelGoal, noShuffle: Bool) {
        self.tiles = tiles
        self.moves = moves
        self.levelGoal = levelGoal
        self.noShuffle = noShuffle
    }

    var hasValidLayout: Bool {
        guard let width = tiles.first?.count, width >= 3, tiles.count >= 3,
              tiles.allSatisfy({ $0.count == width }), moves > 0 else { return false }
        for grid in [armor, ice, jelly].compactMap({ $0 }) {
            guard grid.count == tiles.count, grid.allSatisfy({ $0.count == width }) else { return false }
            for (r, row) in grid.enumerated() {
                for (c, value) in row.enumerated() where value > 0 {
                    guard tiles[r][c] != 0 else { return false }
                }
            }
        }
        if let armor {
            for (r, row) in armor.enumerated() {
                for (c, value) in row.enumerated() {
                    guard (0...1).contains(value) else { return false }
                    if value > 0, tiles[r][c] != 1 || (ice?[r][c] ?? 0) > 0 { return false }
                }
            }
        }
        return (boss?.health ?? 1) > 0 && (1...5).contains(difficulty ?? 1)
            && hasValidStations(width: width) && hasValidMeadow(width: width)
            && hasValidPeachRoutes(width: width) && hasValidMorningBells(width: width)
            && hasValidFortunePaths(width: width) && hasValidFortuneBowls
    }

    private var hasValidFortuneBowls: Bool {
        let recipes = fortuneBowls ?? []
        guard (boss?.kind != .pig || !recipes.isEmpty),
              (levelGoal.levelTarget.fortuneBowls ?? recipes.count) == recipes.count else { return false }
        guard !recipes.isEmpty else { return true }
        let palette = Set(normalSymbolPalette.map(\.rawValue))
        return recipes.allSatisfy { recipe in
            (2...4).contains(recipe.count) && Set(recipe.map(\.symbol)).count == recipe.count
                && recipe.allSatisfy { $0.count > 0 && palette.contains($0.symbol) }
        }
    }

    private func hasValidFortunePaths(width: Int) -> Bool {
        let paths = fortunePaths ?? []
        guard (boss?.kind != .dog || !paths.isEmpty),
              (levelGoal.levelTarget.fortunePaths ?? paths.count) == paths.count else { return false }
        var occupied = Set<FortuneSeal>()
        for path in paths {
            guard path.count >= 2 else { return false }
            var previous: FortuneSeal?
            for seal in path {
                let (row, column) = (seal.row, seal.column)
                guard tiles.indices.contains(row), (0..<width).contains(column),
                      tiles[row][column] == Tile.TileType.normal.rawValue,
                      (jelly?[row][column] ?? 0) == 0, (meadow?[row][column] ?? 0) == 0,
                      (morningBells?[row][column] ?? 0) == 0,
                      peachBaskets?.contains(where: { $0.row == row && $0.column == column }) != true,
                      occupied.insert(seal).inserted else { return false }
                if let previous, abs(previous.row - row) + abs(previous.column - column) != 1 { return false }
                previous = seal
            }
        }
        return true
    }

    private func hasValidPeachRoutes(width: Int) -> Bool {
        let baskets = peachBaskets ?? []
        let fruit = peaches ?? []
        guard baskets.isEmpty == fruit.isEmpty,
              boss?.kind != .monkey || baskets.count >= 2,
              Set(baskets).count == baskets.count,
              Set(fruit).count == fruit.count,
              (levelGoal.levelTarget.peachDelivery ?? fruit.count) == fruit.count else { return false }
        func hasTile(_ type: Tile.TileType, at position: PeachPosition) -> Bool {
            (0..<width).contains(position.column) && tiles.indices.contains(position.row)
                && tiles[position.row][position.column] == type.rawValue
        }
        guard baskets.allSatisfy({ hasTile(.normal, at: $0) }) else { return false }
        return fruit.allSatisfy { peach in
            hasTile(.ingredient, at: peach)
                && stationGifts?.contains { $0.column == peach.column && $0.row == peach.row } != true
                && baskets.contains { $0.column == peach.column && $0.row > peach.row }
        }
    }

    private func hasValidMeadow(width: Int) -> Bool {
        guard let meadow else { return boss?.kind != .goat && (levelGoal.levelTarget.meadow ?? 0) == 0 }
        guard meadow.count == tiles.count, meadow.allSatisfy({ $0.count == width }) else { return false }
        var plots = 0
        for (row, values) in meadow.enumerated() {
            for (column, layers) in values.enumerated() {
                guard (0...3).contains(layers) else { return false }
                if layers > 0 {
                    guard tiles[row][column] == Tile.TileType.normal.rawValue,
                          (jelly?[row][column] ?? 0) == 0 else { return false }
                    plots += 1
                }
            }
        }
        return (boss?.kind != .goat || plots > 0) && (levelGoal.levelTarget.meadow ?? plots) == plots
    }

    private func hasValidMorningBells(width: Int) -> Bool {
        guard let morningBells else {
            return boss?.kind != .rooster && (levelGoal.levelTarget.morningBells ?? 0) == 0
        }
        guard morningBells.count == tiles.count,
              morningBells.allSatisfy({ $0.count == width }) else { return false }
        let neighbors = [(-1, 0), (1, 0), (0, -1), (0, 1)]
        var count = 0
        for (row, values) in morningBells.enumerated() {
            for (column, hits) in values.enumerated() {
                guard (0...2).contains(hits) else { return false }
                guard hits > 0 else { continue }
                guard tiles[row][column] == Tile.TileType.normal.rawValue,
                      (jelly?[row][column] ?? 0) == 0,
                      (meadow?[row][column] ?? 0) == 0,
                      neighbors.contains(where: { dr, dc in
                          let adjacentRow = row + dr
                          let adjacentColumn = column + dc
                          return tiles.indices.contains(adjacentRow) && (0..<width).contains(adjacentColumn)
                              && tiles[adjacentRow][adjacentColumn] != Tile.TileType.empty.rawValue
                      }) else { return false }
                count += 1
            }
        }
        return (boss?.kind != .rooster || count > 0) && (levelGoal.levelTarget.morningBells ?? count) == count
    }

    private func hasValidStations(width: Int) -> Bool {
        let stations = deliveryStations ?? []
        let gifts = stationGifts ?? []
        let stationKinds = Set(stations.map(\.kind))
        let columns = 0..<width
        let rows = tiles.indices
        guard let bottom = tiles.last,
              boss?.kind != .horse || !stations.isEmpty,
              stationKinds.count == stations.count,
              Set(stations.map(\.column)).count == stations.count,
              stationKinds == Set(gifts.map(\.kind)),
              (levelGoal.levelTarget.stationDelivery ?? gifts.count) == gifts.count,
              stations.allSatisfy({ columns.contains($0.column) && bottom[$0.column] != Tile.TileType.empty.rawValue })
        else { return false }

        var giftCells = Set<Int>()
        return gifts.allSatisfy { gift in
            columns.contains(gift.column) && rows.contains(gift.row)
                && tiles[gift.row][gift.column] == Tile.TileType.ingredient.rawValue
                && giftCells.insert(gift.row * width + gift.column).inserted
        }
    }

    static func loadFrom(file filename: String) -> LevelData? {
        var data: Data
        var levelData: LevelData?

        if let path = Bundle.main.url(forResource: filename, withExtension: "json") {
            do {
                data = try Data(contentsOf: path)
            } catch {
                print("Could not load level file: \(filename), error: \(error)")
                return nil
            }
            do {
                let decoder = JSONDecoder()
                let decoded = try decoder.decode(LevelData.self, from: data)
                guard decoded.hasValidLayout else {
                    print("Invalid board or protection grid in \(filename)")
                    return nil
                }
                levelData = decoded
            } catch {
                print("Level file '\(filename)' is not valid JSON: \(error)")
                return nil
            }
        }
        return levelData
    }
}
