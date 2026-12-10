/// A value snapshot of authored starting features. It never creates a Level or deals random tiles.
struct BoardScoutingLayout: Equatable {
    struct FortuneSeal: Equatable {
        let pathNumber: Int
        let stepNumber: Int
        let length: Int
        let nextArrow: String?
    }

    struct Cell: Equatable {
        let column: Int
        /// Board coordinates: row zero is the actual bottom row.
        let row: Int
        let kind: Tile.TileType
        let iceLayers: Int
        let armorLayers: Int
        let blossomLayers: Int
        let meadowLayers: Int
        let morningBellClears: Int
        let fortuneSeal: FortuneSeal?
        let stationGift: DeliveryStationKind?
        let hasPeach: Bool
        let hasPeachBasket: Bool
    }

    let columns: Int
    let rows: Int
    /// Author order, from the top-left across each row.
    let cells: [Cell]
    let exitColumns: Set<Int>
    let stations: [Int: DeliveryStationKind]
    let fortunePathCount: Int

    init?(data: LevelData) {
        guard data.hasValidLayout, let columns = data.tiles.first?.count else { return nil }
        self.columns = columns
        rows = data.tiles.count
        let gifts = Dictionary(uniqueKeysWithValues: (data.stationGifts ?? []).map { gift in
            (gift.row * columns + gift.column, gift.kind)
        })
        let peaches = Set((data.peaches ?? []).map { $0.row * columns + $0.column })
        let baskets = Set((data.peachBaskets ?? []).map { $0.row * columns + $0.column })
        let paths = data.fortunePaths ?? []
        fortunePathCount = paths.count
        var seals: [Int: FortuneSeal] = [:]
        for (pathIndex, path) in paths.enumerated() {
            for (stepIndex, seal) in path.enumerated() {
                let next = path.indices.contains(stepIndex + 1) ? path[stepIndex + 1] : nil
                let arrow = next.map {
                    if $0.column < seal.column { return "arrow.left" }
                    if $0.column > seal.column { return "arrow.right" }
                    return $0.row < seal.row ? "arrow.up" : "arrow.down"
                }
                seals[seal.row * columns + seal.column] = FortuneSeal(
                    pathNumber: pathIndex + 1, stepNumber: stepIndex + 1, length: path.count, nextArrow: arrow
                )
            }
        }
        cells = data.tiles.enumerated().flatMap { authoredRow, values in
            values.enumerated().map { column, value in
                let kind = Tile.TileType(rawValue: value) ?? .normal
                let randomTile = kind == .normal
                let playable = kind != .empty
                let position = authoredRow * columns + column
                return Cell(column: column, row: data.tiles.count - authoredRow - 1, kind: kind,
                            // The engine applies authored ice/armor only to ordinary random tiles.
                            iceLayers: randomTile ? max(0, data.ice?[authoredRow][column] ?? 0) : 0,
                            armorLayers: randomTile ? max(0, data.armor?[authoredRow][column] ?? 0) : 0,
                            blossomLayers: playable ? max(0, data.jelly?[authoredRow][column] ?? 0) : 0,
                            meadowLayers: data.meadow?[authoredRow][column] ?? 0,
                            morningBellClears: data.morningBells?[authoredRow][column] ?? 0,
                            fortuneSeal: seals[position],
                            stationGift: gifts[position],
                            hasPeach: peaches.contains(position),
                            hasPeachBasket: baskets.contains(position))
            }
        }
        exitColumns = (data.levelGoal.levelTarget.ingredient ?? 0) > 0
            ? Set(cells.filter { $0.row == 0 && $0.kind != .empty }.map(\.column)) : []
        stations = Dictionary(uniqueKeysWithValues: (data.deliveryStations ?? []).map { ($0.column, $0.kind) })
    }

    func cell(column: Int, row: Int) -> Cell? {
        guard column >= 0, column < columns, row >= 0, row < rows else { return nil }
        return cells[(rows - row - 1) * columns + column]
    }

    var playableCount: Int { cells.filter { $0.kind != .empty }.count }
    var holeCount: Int { cells.count - playableCount }
    var randomTileCount: Int { cells.filter { $0.kind == .normal }.count }
    var lockCount: Int { cells.filter { [.lock, .doubleLock, .vaultLock].contains($0.kind) }.count }
    var iceCount: Int { cells.filter { $0.iceLayers > 0 }.count }
    var armorCount: Int { cells.filter { $0.armorLayers > 0 }.count }
    var blossomLayerCount: Int { cells.reduce(0) { $0 + $1.blossomLayers } }
    var meadowCount: Int { cells.filter { $0.meadowLayers > 0 }.count }
    var morningBellCount: Int { cells.filter { $0.morningBellClears > 0 }.count }
    var powerUpCount: Int { cells.filter { [.five, .lightning, .enhanced].contains($0.kind) }.count }
    var giftCount: Int { cells.filter { $0.kind == .ingredient && !$0.hasPeach }.count }
    var peachCount: Int { cells.filter(\.hasPeach).count }
    var peachBasketCount: Int { cells.filter(\.hasPeachBasket).count }
    var chocolateCount: Int { cells.filter { $0.kind == .chocolate }.count }
}
