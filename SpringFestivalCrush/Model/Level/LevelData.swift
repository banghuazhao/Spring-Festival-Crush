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

    let tiles: [[Int]]
    var possibleSymbols: [String]?
    let moves: Int
    let levelGoal: LevelGoal
    var bgMusic: String?
    var noShuffle: Bool?
    // Same shape as `tiles`. Value = jelly layers to place under that cell (0/omitted = none).
    var jelly: [[Int]]?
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
            && hasValidStations(width: width)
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
