import Foundation

/// A stable board location. The tile at this location can change after a turn settles.
struct BoardAccessibilityCell: Hashable {
    let column: Int
    let row: Int

    static let instructions = String(localized: "Puzzle board. Rows are numbered from top to bottom and columns from left to right. Double-tap a tile to select it, then double-tap a neighboring tile to swap. Double-tap the selected tile to cancel. You can also choose Swap up, Swap down, Swap left, or Swap right in the Actions rotor. With the Hammer active, double-tap a tile to hit it.")

    func positionLabel(in level: Level) -> String {
        String(localized: "Row \(level.numRows - row), Column \(column + 1)")
    }

    func label(in level: Level, zodiac: Zodiac) -> String {
        var parts = [positionLabel(in: level)]
        guard column >= 0, column < level.numColumns, row >= 0, row < level.numRows,
              let tile = level.tileAt(column: column, row: row) else {
            parts.append(String(localized: "Empty space"))
            return parts.joined(separator: ", ")
        }

        if let symbol = level.symbol(atColumn: column, row: row) {
            if symbol.isPeach {
                parts.append(String(localized: "Peach"))
            } else {
                parts.append(symbol.deliveryStation.map { String(localized: "Gift for the \($0.displayName) station") }
                             ?? Self.tileName(for: symbol.type, zodiac: zodiac.zodiacType))
            }
            if level.currentFortuneBowl?.ingredients.contains(where: {
                $0.remaining > 0 && symbol.collectionType.isMatchableTo($0.type)
            }) == true {
                parts.append(String(localized: "Bowl ingredient"))
            }
            if let boss = level.boss, boss.health > 0,
               boss.activeFeastMenu.contains(where: { symbol.collectionType.isMatchableTo($0) }) {
                parts.append(String(localized: "Menu ingredient"))
            }
            if symbol.iceLayer > 0 {
                parts.append(String(localized: "Ice layers: \(symbol.iceLayer)"))
            }
            if symbol.armorLayers > 0 {
                parts.append(String(localized: "Gold frame layers: \(symbol.armorLayers)"))
            }
            if !symbol.isSwappable {
                parts.append(String(localized: "Cannot be swapped"))
            }
        } else {
            parts.append(String(localized: "Empty tile"))
        }
        if tile.jellyCount > 0 {
            parts.append(String(localized: "Moon blossom layers: \(tile.jellyCount)"))
        }
        let meadowClears = level.meadowLayersAt(column: column, row: row)
        if meadowClears > 0 {
            parts.append(String(localized: "Meadow clears remaining: \(meadowClears)"))
            if level.boss?.shieldedMeadowRow == row {
                parts.append(String(localized: "Cloud shield plot"))
            }
        }
        if let bell = level.morningBell(atColumn: column, row: row) {
            parts.append(String(localized: "Morning bell, adjacent clears remaining: \(bell.clearsRemaining)"))
            if let moves = bell.movesRemaining {
                parts.append(String(localized: "Ring within \(moves) moves"))
            }
        }
        if let boss = level.boss, boss.configuration.kind == .rooster, boss.health > 0,
           !boss.crowInterrupted, boss.nextAttackLane % level.numColumns == column {
            parts.append(String(localized: "Crow target column"))
        }
        if let boss = level.boss, boss.configuration.kind == .dog, boss.health > 0,
           !boss.isGateOpen, boss.nextAttackLane % level.numColumns == column {
            parts.append(String(localized: "Gate lock target column"))
        }
        let position = BlastPreview.Cell(column: column, row: row)
        for (pathIndex, path) in level.fortunePaths.enumerated() {
            guard let stepIndex = path.cells.firstIndex(of: position) else { continue }
            parts.append(String(localized: "Fortune path \(pathIndex + 1), seal \(stepIndex + 1) of \(path.cells.count)"))
            if stepIndex < path.clearedCount {
                parts.append(String(localized: "Seal repaired"))
            } else if stepIndex == path.clearedCount {
                parts.append(String(localized: "Next seal"))
            } else {
                parts.append(String(localized: "Finish the earlier seals first"))
            }
            break
        }
        if (level.levelGoal.levelTarget.peachDelivery ?? 0) > 0, level.peachBaskets.contains(position) {
            if level.boss?.revealsPeachBaskets == true {
                parts.append(String(localized: "Revealed peach basket"))
            } else if level.boss?.markedPeachBasket == position {
                parts.append(String(localized: "Marked peach basket"))
            } else {
                parts.append(String(localized: "Peach basket"))
            }
        }
        if row == 0 {
            if let station = level.deliveryStations[column] {
                parts.append(String(localized: "\(station.displayName) delivery station"))
                if let boss = level.boss, boss.health > 0, boss.nextStationColumn == column, !boss.chargeInterrupted {
                    parts.append(String(localized: "Charge checkpoint"))
                }
            }
            if level.levelGoal.levelTarget.ingredient != nil {
                parts.append(String(localized: "Gift delivery exit"))
            }
        }
        return parts.joined(separator: ", ")
    }

    static func tileName(for type: SymbolType, zodiac: ChineseZodiac) -> String {
        switch type {
        case .unknown:
            String(localized: "Unknown tile")
        case .firecracker:
            String(localized: "Firecracker")
        case .redPocket:
            String(localized: "Red envelope")
        case .dumpling:
            String(localized: "Dumpling")
        case .bowl:
            String(localized: "Bowl")
        case .lantern:
            String(localized: "Lantern")
        case .zodiac:
            String(localized: "\(zodiac.localizedName) zodiac tile")
        case .lock:
            String(localized: "Lock, hits remaining: \(1)")
        case .heavyLock:
            String(localized: "Lock, hits remaining: \(2)")
        case .vaultLock:
            String(localized: "Lock, hits remaining: \(3)")
        case .chocolate:
            String(localized: "Chocolate")
        case .ingredient:
            String(localized: "Gift")
        case .five:
            String(localized: "Lucky Five")
        case .lightning:
            String(localized: "Lightning")
        case .firecrackerEnhanced:
            String(localized: "\(tileName(for: .firecracker, zodiac: zodiac)), Blast Tile")
        case .redPocketEnhanced:
            String(localized: "\(tileName(for: .redPocket, zodiac: zodiac)), Blast Tile")
        case .dumplingEnhanced:
            String(localized: "\(tileName(for: .dumpling, zodiac: zodiac)), Blast Tile")
        case .bowlEnhanced:
            String(localized: "\(tileName(for: .bowl, zodiac: zodiac)), Blast Tile")
        case .lanternEnhanced:
            String(localized: "\(tileName(for: .lantern, zodiac: zodiac)), Blast Tile")
        case .zodiacEnhanced:
            String(localized: "\(tileName(for: .zodiac, zodiac: zodiac)), Blast Tile")
        }
    }
}
