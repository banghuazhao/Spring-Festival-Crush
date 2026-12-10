extension Level {
    /// Ranks existing legal hints by observed direct progress, without forecasting cascades.
    /// Equal or unhelpful candidates retain the original coordinate-first choice.
    func goalAwareHintSwap() -> Swap? {
        typealias Cell = BlastPreview.Cell
        var original: [Cell: HintPiece] = [:]
        for row in 0..<numRows {
            for column in 0..<numColumns {
                guard let piece = symbol(atColumn: column, row: row) else { continue }
                guard piece.column == column, piece.row == row,
                      tileAt(column: column, row: row) != nil else { return nil }
                original[Cell(column: column, row: row)] = HintPiece(piece)
            }
        }
        func key(_ swap: Swap) -> (Int, Int, Int, Int) {
            let a = (swap.symbolA.row, swap.symbolA.column)
            let b = (swap.symbolB.row, swap.symbolB.column)
            return a < b ? (a.0, a.1, b.0, b.1) : (b.0, b.1, a.0, a.1)
        }
        let goal = levelGoal.levelTarget
        let colors: [(SymbolType, Int?)] = [(.firecracker, goal.firecracker), (.redPocket, goal.redPocket),
            (.dumpling, goal.dumpling), (.bowl, goal.bowl), (.lantern, goal.lantern), (.zodiac, goal.zodiac)]
        func capped(_ amount: Double, by remaining: Int?) -> Double {
            min(max(0, amount), Double(max(0, remaining ?? 0)))
        }
        let routes = Dictionary(uniqueKeysWithValues: deliveryStations.map { ($0.value, $0.key) })
        let hasMeadowPlots = (goal.meadow ?? 0) > 0
        let hasBells = (goal.morningBells ?? 0) > 0
        let hasFortunePaths = (goal.fortunePaths ?? 0) > 0
        let bowl = currentFortuneBowl
        let hasGoldenRooster = boss?.configuration.kind == .rooster && (boss?.health ?? 0) > 0
        let hasFortunePig = boss?.configuration.kind == .pig && (boss?.health ?? 0) > 0
        let peachRoutes = (goal.peachDelivery ?? 0) > 0 ? Dictionary(grouping: peachBaskets, by: \.column) : [:]
        let wantsPowerUpHints = (goal.stationDelivery ?? 0) > 0 || hasMeadowPlots || !peachBaskets.isEmpty
            || hasBells || hasGoldenRooster || !fortunePaths.isEmpty || bowl != nil || hasFortunePig
        let candidates = wantsPowerUpHints ? possibleSwaps.union(swapsActivatingPowerUps()) : possibleSwaps
        let hasGoals = colors.contains { ($0.1 ?? 0) > 0 }
            || [goal.lock, goal.jelly, goal.meadow, goal.morningBells, goal.fortunePaths, goal.fortuneBowls,
                goal.ingredient, goal.stationDelivery, goal.peachDelivery,
                goal.lightningCombos, goal.fiveCombos, goal.enhancedCombos]
                .contains { ($0 ?? 0) > 0 }
            || (boss?.health ?? 0) > 0
        var best: Swap?
        var bestBenefit = -Double.infinity
        for swap in candidates.sorted(by: { key($0) < key($1) }) {
            let a = Cell(column: swap.symbolA.column, row: swap.symbolA.row)
            let b = Cell(column: swap.symbolB.column, row: swap.symbolB.row)
            guard let first = original[a], let second = original[b],
                  first.identity == ObjectIdentifier(swap.symbolA), second.identity == ObjectIdentifier(swap.symbolB),
                  first.movable, second.movable, !first.frozen, !second.frozen,
                  abs(a.column - b.column) + abs(a.row - b.row) == 1 else { continue }
            var board = original
            board[a] = second
            board[b] = first
            func matched(at cell: Cell) -> Set<Cell> {
                guard let source = board[cell], source.matchable else { return [] }
                func run(_ dc: Int, _ dr: Int) -> [Cell] {
                    var result: [Cell] = []
                    var next = Cell(column: cell.column + dc, row: cell.row + dr)
                    while let piece = board[next], piece.matchable, piece.type.isMatchableTo(source.type) {
                        result.append(next)
                        next = Cell(column: next.column + dc, row: next.row + dr)
                    }
                    return result
                }
                let horizontal = run(-1, 0) + [cell] + run(1, 0)
                let vertical = run(0, -1) + [cell] + run(0, 1)
                return Set((horizontal.count >= 3 ? horizontal : []) + (vertical.count >= 3 ? vertical : []))
            }
            let matches = matched(at: a).union(matched(at: b))
            let preview = blastPreview(for: swap)
            let instant = first.special || second.special
            // Protected power-ups have no reliable direct preview, so keep another legal hint.
            guard !instant || preview != nil, !matches.isEmpty || preview != nil else { continue }
            let impacted = instant ? (preview?.affectedCells ?? []) : matches.union(preview?.affectedCells ?? [])
            let fullClear = preview?.combination == .fiveFive
            let cleared = Set(impacted.filter { cell in
                guard let piece = board[cell], !piece.isPeach, piece.deliveryStation == nil else { return false }
                return fullClear || (piece.armor == 0 && !piece.armorHit)
            })
            var benefit = 0.0
            for (color, remaining) in colors {
                benefit += 100 * capped(Double(cleared.filter { board[$0]?.collectionType.isMatchableTo(color) == true }.count), by: remaining)
            }
            let blossoms = cleared.reduce(0.0) { total, cell in
                let layers = max(0, tileAt(column: cell.column, row: cell.row)?.jellyCount ?? 0)
                return total + (fullClear ? Double(layers) : (layers > 0 ? 1 : 0))
            }
            benefit += 100 * capped(blossoms, by: goal.jelly)

            let meadowHits = hasMeadowPlots ? cleared.filter { cell in
                meadowLayersAt(column: cell.column, row: cell.row) > 0
            } : []
            let meadowBlooms = meadowHits.filter { meadowLayersAt(column: $0.column, row: $0.row) == 1 }
            benefit += 140 * Double(meadowBlooms.count) + 95 * Double(meadowHits.count - meadowBlooms.count)

            let ordinaryClears = instant ? Set<Cell>() : cleared.intersection(matches)
            func neighbors(_ cell: Cell) -> [Cell] {
                [Cell(column: cell.column - 1, row: cell.row), Cell(column: cell.column + 1, row: cell.row),
                 Cell(column: cell.column, row: cell.row - 1), Cell(column: cell.column, row: cell.row + 1)]
            }
            let affectedBells = hasBells
                ? Set(cleared.flatMap(neighbors)).compactMap { morningBell(atColumn: $0.column, row: $0.row) }
                : []
            let rungBells = affectedBells.filter { $0.clearsRemaining == 1 }.count
            benefit += Double(affectedBells.count - rungBells) * 95 + Double(rungBells) * 150
            benefit += Double(affectedBells.filter { $0.movesRemaining == 1 }.count) * 70
            var completedPaths = 0
            if hasFortunePaths {
                for path in fortunePaths where !path.isComplete {
                    let progress = path.progress(through: cleared)
                    benefit += Double(progress) * 130
                    if path.clearedCount + progress == path.cells.count {
                        completedPaths += 1
                        benefit += 180
                    }
                }
            }
            var fortuneClears: [SymbolType: Int] = [:]
            if bowl != nil || hasFortunePig {
                for cell in cleared {
                    if let type = board[cell]?.collectionType { fortuneClears[type, default: 0] += 1 }
                }
            }
            var completedBowl = false
            if let bowl {
                let projected = bowl.ingredients(after: fortuneClears)
                let collected = zip(bowl.ingredients, projected).reduce(0) { total, ingredients in
                    total + (ingredients.0.remaining - ingredients.1.remaining)
                }
                completedBowl = projected.allSatisfy { $0.remaining == 0 }
                benefit += Double(collected) * 120 + (completedBowl ? 180 : 0)
            }
            let adjacent = Set(ordinaryClears.flatMap(neighbors)).subtracting(cleared)
            let directLocks = cleared.filter { board[$0]?.type.isHintLock == true }.count
            let nearbyLocks = adjacent.filter { board[$0]?.type == .lock }.count
            benefit += 100 * capped(Double(directLocks + nearbyLocks), by: goal.lock)
            let layeredLocks = adjacent.filter { board[$0]?.type == .heavyLock || board[$0]?.type == .vaultLock }.count
            benefit += 20 * capped(Double(layeredLocks), by: goal.lock)

            let active = preview?.sourceCells.compactMap { board[$0] } ?? []
            benefit += 100 * capped(Double(active.filter { $0.type == .lightning }.count), by: goal.lightningCombos)
            benefit += 100 * capped(Double(active.filter { $0.type == .five }.count), by: goal.fiveCombos)
            benefit += 100 * capped(Double(active.filter { $0.type.isEnhanced }.count), by: goal.enhancedCombos)

            let giftsCleared = cleared.filter { board[$0]?.type == .ingredient }.count
            var helpedGifts = 0
            for (cell, piece) in board where piece.type == .ingredient
                && piece.deliveryStation == nil && !piece.isPeach && !cleared.contains(cell) {
                var row = cell.row - 1
                var openedPath = false
                while row >= 0, let below = board[Cell(column: cell.column, row: row)] {
                    let belowCell = Cell(column: cell.column, row: row)
                    if cleared.contains(belowCell) { openedPath = true }
                    if (!below.movable || below.type == .ingredient) && !cleared.contains(belowCell) { break }
                    row -= 1
                }
                if openedPath { helpedGifts += 1 }
            }
            // Opening a lower path is useful progress, not a promise of immediate delivery.
            let giftCredits = capped(Double(giftsCleared), by: goal.ingredient)
            benefit += 100 * giftCredits
            benefit += 60 * min(Double(helpedGifts), max(0, Double(max(0, goal.ingredient ?? 0)) - giftCredits))
            if !routes.isEmpty {
                benefit += stationRouteBenefit(board: board, routes: routes, cleared: cleared,
                                               adjacent: adjacent, swapped: (a, b))
            }
            if !peachRoutes.isEmpty {
                benefit += peachRouteBenefit(board: board, routes: peachRoutes, cleared: cleared, adjacent: adjacent)
            }

            let cracked = fullClear ? 0 : impacted.filter { (board[$0]?.armor ?? 0) > 0 && board[$0]?.armorHit == false }.count
            if hasGoals {
                benefit += Double(cracked) * 12
                benefit += Double(adjacent.filter { board[$0]?.frozen == true }.count) * 8
            }
            if let boss, boss.health > 0 {
                let damage: Double
                switch boss.configuration.kind {
                case .rat:
                    damage = Double(cleared.filter { board[$0]?.collectionType.isMatchableTo(boss.tribute) == true }.count)
                case .ox:
                    damage = Double(cracked) * 2 + Double(active.count) * 4
                case .tiger:
                    damage = Double(cleared.filter { board[$0]?.collectionType.isMatchableTo(.firecracker) == true }.count)
                case .rabbit:
                    damage = Double(cleared.filter { board[$0]?.collectionType.isMatchableTo(.lantern) == true }.count)
                        + Double(directLocks + nearbyLocks) * 2
                case .dragon:
                    damage = Double(cleared.filter { board[$0]?.collectionType.isMatchableTo(.zodiac) == true }.count)
                        + Double(active.count) * 3
                case .snake:
                    let vines = cleared.filter { board[$0]?.type == .chocolate }.count
                        + adjacent.filter { board[$0]?.type == .chocolate }.count
                    damage = Double(cleared.filter { board[$0]?.collectionType.isMatchableTo(.zodiac) == true }.count) + Double(vines) * 2
                case .horse, .monkey:
                    damage = Double(cleared.filter { board[$0]?.collectionType.isMatchableTo(.zodiac) == true }.count)
                case .goat:
                    let breaksShield = meadowBlooms.contains { $0.row == boss.shieldedMeadowRow }
                    let goats = boss.shieldedMeadowRow == nil || breaksShield
                        ? cleared.filter { board[$0]?.collectionType.isMatchableTo(.zodiac) == true }.count : 0
                    benefit += 60 * Double(meadowHits.filter { $0.row == boss.shieldedMeadowRow }.count)
                    damage = Double(meadowBlooms.count * BossEncounter.meadowBloomDamage + goats)
                case .rooster:
                    let roosters = cleared.filter { board[$0]?.collectionType.isMatchableTo(.zodiac) == true }.count
                    let paired = preview?.combination != nil
                    if paired && !boss.crowInterrupted { benefit += 90 }
                    damage = Double(roosters + rungBells * BossEncounter.morningBellDamage
                                    + (paired ? BossEncounter.crowInterruptDamage : 0))
                case .dog:
                    let dogs = cleared.filter { board[$0]?.collectionType.isMatchableTo(.zodiac) == true }.count
                    let tileDamage = boss.isGateOpen || completedPaths > 0 ? BossEncounter.openGateTileDamage : 1
                    damage = Double(dogs * tileDamage + completedPaths * BossEncounter.fortunePathDamage)
                case .pig:
                    let missing = boss.activeFeastMenu.filter { !boss.creditedFeastIngredients.contains($0) }
                    let menuProgress = missing.filter { fortuneClears[$0] != nil || fortuneClears[$0.enhancedType] != nil }
                    let opensShield = !missing.isEmpty && menuProgress.count == missing.count
                    let tileDamage = boss.isFeastShieldOpen || opensShield ? BossEncounter.openFeastTileDamage : 1
                    let pigs = fortuneClears[.zodiac, default: 0] + fortuneClears[.zodiacEnhanced, default: 0]
                    benefit += Double(menuProgress.count) * 35
                    damage = Double(pigs * tileDamage + (opensShield ? BossEncounter.feastShieldDamage : 0)
                                    + (completedBowl ? BossEncounter.fortuneBowlDamage : 0))
                }
                benefit += 80 * min(Double(boss.health), damage)
            }
            if best == nil || benefit > bestBenefit {
                best = swap
                bestBenefit = benefit
            }
        }
        return best
    }

    private func stationRouteBenefit(board: [BlastPreview.Cell: HintPiece], routes: [DeliveryStationKind: Int],
                                     cleared: Set<BlastPreview.Cell>, adjacent: Set<BlastPreview.Cell>,
                                     swapped: (BlastPreview.Cell, BlastPreview.Cell)) -> Double {
        var benefit = 0
        for (cell, piece) in board {
            guard let station = piece.deliveryStation, let destination = routes[station] else { continue }
            let previous = cell == swapped.0 ? swapped.1 : (cell == swapped.1 ? swapped.0 : cell)
            let offset = abs(cell.column - destination)
            benefit += 180 * (abs(previous.column - destination) - offset)
            guard offset == 0 else { continue }

            benefit += 100 * (previous.row - cell.row)
            var pathIsClear = true
            for row in (0..<cell.row).reversed() {
                let belowCell = BlastPreview.Cell(column: cell.column, row: row)
                guard let below = board[belowCell] else { continue }
                if cleared.contains(belowCell) || (below.type == .lock && adjacent.contains(belowCell)) {
                    benefit += 130
                    continue
                }
                pathIsClear = false
                if !below.movable || below.frozen || below.deliveryStation != nil {
                    if below.type.isHintLock, adjacent.contains(belowCell) { benefit += 45 }
                    break
                }
            }
            if pathIsClear {
                benefit += 300
                if let boss, boss.nextStationColumn == cell.column, !boss.chargeInterrupted { benefit += 100 }
            }
        }
        return Double(benefit)
    }

    private func peachRouteBenefit(board: [BlastPreview.Cell: HintPiece], routes: [Int: [BlastPreview.Cell]],
                                   cleared: Set<BlastPreview.Cell>, adjacent: Set<BlastPreview.Cell>) -> Double {
        var benefit = 0
        for (peach, piece) in board where piece.isPeach {
            guard let basket = routes[peach.column]?.filter({ $0.row < peach.row }).max(by: { $0.row < $1.row })
            else { continue }
            var pathIsClear = true
            for row in (basket.row..<peach.row).reversed() {
                let cell = BlastPreview.Cell(column: peach.column, row: row)
                guard let below = board[cell] else { continue }
                if cleared.contains(cell) || (below.type == .lock && adjacent.contains(cell)) {
                    benefit += 150
                } else {
                    pathIsClear = false
                    if below.isPeach || !below.movable {
                        if below.type.isHintLock, adjacent.contains(cell) { benefit += 60 }
                        break
                    }
                }
            }
            if pathIsClear {
                benefit += 320
                if boss?.markedPeachBasket == basket { benefit += 180 }
            }
        }
        return Double(benefit)
    }
}

private struct HintPiece {
    let identity: ObjectIdentifier
    let type: SymbolType
    let collectionType: SymbolType
    let movable: Bool
    let matchable: Bool
    let frozen: Bool
    let armor: Int
    let armorHit: Bool
    let deliveryStation: DeliveryStationKind?
    let isPeach: Bool
    var special: Bool { type == .five || type == .lightning }

    init(_ piece: Symbol) {
        identity = ObjectIdentifier(piece)
        type = piece.type
        collectionType = piece.collectionType
        movable = piece.isMovable()
        matchable = piece.isMatchable()
        frozen = piece.isFrozen
        armor = piece.armorLayers
        armorHit = piece.armorHitThisTurn
        deliveryStation = piece.deliveryStation
        isPeach = piece.isPeach
    }
}

private extension SymbolType {
    var isHintLock: Bool { self == .lock || self == .heavyLock || self == .vaultLock }
}
