import Foundation

/// A level's place in play order, e.g. Ox 3.
struct LevelRef: Hashable {
    let zodiac: ChineseZodiac
    let number: Int
}

/// One rule of the board. Each is taught on the first level or two where it matters,
/// then lives in the rule handbook instead of repeating on every briefing.
enum GameRule: String, CaseIterable, Identifiable {
    case goals
    case swapMatch
    case lock
    case lightning
    case blastTile
    case luckyFive
    case armor
    case combos
    case powerUpGoals
    case ice
    case cascade
    case doubleLock
    case blossom
    case vaultLock
    case chocolate
    case giftDelivery
    case stationDelivery
    case meadow
    case peachBaskets
    case morningBells
    case fortunePaths
    case fortuneBowls
    case ratGuardian
    case oxGuardian
    case tigerGuardian
    case rabbitGuardian
    case dragonGuardian
    case snakeGuardian
    case horseGuardian
    case goatGuardian
    case monkeyGuardian
    case roosterGuardian
    case dogGuardian
    case pigGuardian

    var id: String { rawValue }

    var title: String {
        switch self {
        case .goals: String(localized: "Goals")
        case .swapMatch: String(localized: "Swap & Match")
        case .lock: String(localized: "Lock")
        case .lightning: String(localized: "Festival Lightning")
        case .blastTile: String(localized: "Blast Tile")
        case .luckyFive: String(localized: "Lucky Five")
        case .armor: String(localized: "Gold Frame")
        case .combos: String(localized: "Power-up Combos")
        case .powerUpGoals: String(localized: "Power-up Goals")
        case .ice: String(localized: "Ice")
        case .cascade: String(localized: "Chain Reaction")
        case .doubleLock: String(localized: "Double Lock")
        case .blossom: String(localized: "Moon Blossom")
        case .vaultLock: String(localized: "Vault Lock")
        case .chocolate: String(localized: "Chocolate")
        case .giftDelivery: String(localized: "Gift Delivery")
        case .stationDelivery: String(localized: "Station Delivery")
        case .meadow: String(localized: "Meadow Flowers")
        case .peachBaskets: String(localized: "Peach Baskets")
        case .morningBells: String(localized: "Morning Bells")
        case .fortunePaths: String(localized: "Fortune Paths")
        case .fortuneBowls: String(localized: "Fortune Bowls")
        case .ratGuardian, .oxGuardian, .tigerGuardian, .rabbitGuardian, .dragonGuardian, .snakeGuardian, .horseGuardian, .goatGuardian, .monkeyGuardian, .roosterGuardian, .dogGuardian, .pigGuardian: guardian!.title
        }
    }

    /// The words behind the picture, one tap away behind its "?".
    var detail: String {
        switch self {
        case .goals: String(localized: "Complete every goal before you run out of moves.")
        case .swapMatch: String(localized: "Swap two neighboring tiles to line up 3 or more of the same kind.")
        case .lock: String(localized: "Match beside a lock to break it.")
        case .lightning: String(localized: "Match in an L or T shape to make Lightning. Swap it to clear its whole row and column.")
        case .blastTile: String(localized: "Match 4 in a row to make a blast tile. Clear it to blast the tiles around it.")
        case .luckyFive: String(localized: "Match 5 in a row to make a Lucky Five. Swap it with a tile to collect every tile of that kind.")
        case .armor: String(localized: "Gold frame · 2 hits: match once to crack the shell, then clear the tile on a later move. Blasts and hammers also crack one layer.")
        case .combos: String(localized: "Swap two power-ups into each other for a much bigger blast.")
        case .powerUpGoals: String(localized: "Activate the pictured power-ups to meet their goals. Chain reactions count too. Creating a power-up does not count, and swapping two power-ups together is not required.")
        case .ice: String(localized: "Ice: clear a neighboring tile to thaw it before matching.")
        case .cascade: String(localized: "Falling tiles can match on their own. Chain reactions score more and open tight spaces.")
        case .doubleLock: String(localized: "A double lock needs two matches beside it. The first turns it into a normal lock.")
        case .blossom: String(localized: "Moon blossoms grow under tiles. Clear the tile on top to collect one. Deep pink blossoms need two clears.")
        case .vaultLock: String(localized: "A vault lock needs three matches beside it: vault, double lock, lock, then open.")
        case .chocolate: String(localized: "Match beside chocolate to clear it. Any chocolate left can spread to one neighboring unprotected tile after each move.")
        case .giftDelivery: String(localized: "Clear tiles beneath gifts to help them reach a marked exit on the board's bottom row. A higher ledge is not an exit. Blasts and the Hammer can also collect gifts directly.")
        case .stationDelivery: String(localized: "Guide each marked gift to the bottom station with the same symbol. Blasts clear the route and leave the gift on the board.")
        case .meadow: String(localized: "Clear the tile on a marked meadow plot to lower its counter. A plot advances once per move, even during a cascade. When its counter reaches zero, a flower blooms.")
        case .peachBaskets: String(localized: "Peaches fall straight down when you clear the tiles below them. Baskets can sit above the bottom row. Power-ups clear the route and leave the peach on the board.")
        case .morningBells: String(localized: "Clear a tile directly beside a bell to charge it. After the first charge on a two-hit bell, clear beside it again within your next 3 moves to ring it.")
        case .fortunePaths: String(localized: "Clear the tile on the glowing seal, then follow the path in order. A blast can connect several consecutive seals at once. Finish the path to collect its fortune pouch.")
        case .fortuneBowls: String(localized: "Clear the ingredients shown in the active bowl in any order. Fill every ingredient slot to serve that bowl and bring out the next recipe.")
        case .ratGuardian, .oxGuardian, .tigerGuardian, .rabbitGuardian, .dragonGuardian, .snakeGuardian, .horseGuardian, .goatGuardian, .monkeyGuardian, .roosterGuardian, .dogGuardian, .pigGuardian: guardian!.instructions
        }
    }

    var guardian: BossConfiguration.Kind? {
        switch self {
        case .ratGuardian: .rat
        case .oxGuardian: .ox
        case .tigerGuardian: .tiger
        case .rabbitGuardian: .rabbit
        case .dragonGuardian: .dragon
        case .snakeGuardian: .snake
        case .horseGuardian: .horse
        case .goatGuardian: .goat
        case .monkeyGuardian: .monkey
        case .roosterGuardian: .rooster
        case .dogGuardian: .dog
        case .pigGuardian: .pig
        default: nil
        }
    }

    /// Whether a level puts this rule's piece on the board.
    fileprivate func isOnBoard(_ data: LevelData) -> Bool {
        let tiles = Set(data.tiles.joined())
        func has(_ type: Tile.TileType) -> Bool { tiles.contains(type.rawValue) }
        func any(_ grid: [[Int]]?) -> Bool { grid?.joined().contains { $0 > 0 } ?? false }
        switch self {
        // A double lock becomes a plain lock, so its levels teach locks too.
        case .lock: return has(.lock) || has(.doubleLock) || has(.vaultLock)
        case .doubleLock: return has(.doubleLock) || has(.vaultLock)
        case .lightning: return has(.lightning)
        case .luckyFive: return has(.five)
        case .blastTile: return has(.enhanced)
        case .vaultLock: return has(.vaultLock)
        case .chocolate: return has(.chocolate)
        case .armor: return any(data.armor)
        case .ice: return any(data.ice)
        case .blossom: return any(data.jelly)
        case .powerUpGoals:
            let target = data.levelGoal.levelTarget
            return [target.lightningCombos, target.fiveCombos, target.enhancedCombos].contains { ($0 ?? 0) > 0 }
        case .giftDelivery:
            let gifts = data.tiles.joined().filter { $0 == Tile.TileType.ingredient.rawValue }.count
            let taggedIngredients = (data.stationGifts?.count ?? 0) + (data.peaches?.count ?? 0)
            return gifts > taggedIngredients || (data.levelGoal.levelTarget.ingredient ?? 0) > 0
        case .stationDelivery: return data.stationGifts?.isEmpty == false
        case .meadow: return any(data.meadow)
        case .peachBaskets: return data.peaches?.isEmpty == false
        case .morningBells: return any(data.morningBells)
        case .fortunePaths: return data.fortunePaths?.isEmpty == false
        case .fortuneBowls: return data.fortuneBowls?.isEmpty == false
        case .ratGuardian, .oxGuardian, .tigerGuardian, .rabbitGuardian, .dragonGuardian, .snakeGuardian, .horseGuardian, .goatGuardian, .monkeyGuardian, .roosterGuardian, .dogGuardian, .pigGuardian: return data.boss?.kind == guardian
        case .goals, .swapMatch, .combos, .cascade: return false
        }
    }

    /// Ideas that hold on every board: from this level on, every level counts as showing them.
    /// Spaced out so the first levels teach one or two new things at a time.
    fileprivate var alwaysFrom: LevelRef? {
        switch self {
        case .goals, .swapMatch: LevelRef(zodiac: .rat, number: 1)
        case .blastTile: LevelRef(zodiac: .rat, number: 3)
        case .luckyFive: LevelRef(zodiac: .rat, number: 4)
        case .combos: LevelRef(zodiac: .rat, number: 6)
        case .cascade: LevelRef(zodiac: .rat, number: 9)
        default: nil
        }
    }

    /// How many briefings teach this rule before it's left to the handbook.
    fileprivate var lessonCount: Int { self == .goals || guardian != nil ? 1 : 2 }
}

/// Where each rule is taught, worked out from the level files so it follows the levels.
struct RuleCurriculum {
    static let shared = RuleCurriculum(levels: bundledLevels())

    /// Every level in play order.
    let order: [LevelRef]
    /// The level that first shows each rule. Rules no level uses are left out.
    let introductions: [GameRule: LevelRef]
    private let lessonsByLevel: [LevelRef: [GameRule]]

    init(levels: [(LevelRef, LevelData)]) {
        order = levels.map(\.0)
        var introductions: [GameRule: LevelRef] = [:]
        var lessons: [LevelRef: [GameRule]] = [:]
        for rule in GameRule.allCases {
            let start = rule.alwaysFrom.flatMap { ref in levels.firstIndex { $0.0 == ref } }
            let showing = levels.enumerated().filter { index, level in
                rule.isOnBoard(level.1) || (start.map { index >= $0 } ?? false)
            }.map(\.element.0)
            guard let first = showing.first else { continue }
            introductions[rule] = first
            for ref in showing.prefix(rule.lessonCount) { lessons[ref, default: []].append(rule) }
        }
        self.introductions = introductions
        lessonsByLevel = lessons
    }

    /// The rules this level's briefing teaches, in teaching order.
    func lessons(for level: LevelRef) -> [GameRule] { lessonsByLevel[level] ?? [] }

    /// A rule unlocks in the handbook once the player reaches the level that teaches it.
    func isUnlocked(_ rule: GameRule, reached: (LevelRef) -> Bool) -> Bool {
        introductions[rule].map(reached) ?? false
    }

    /// Whether this level is the first to show the rule.
    func introduces(_ rule: GameRule, at level: LevelRef) -> Bool { introductions[rule] == level }

    /// Every rule the game teaches, in the order players meet them.
    var rules: [GameRule] {
        GameRule.allCases.filter { introductions[$0] != nil }.sorted { lhs, rhs in
            let left = order.firstIndex(of: introductions[lhs]!) ?? 0
            let right = order.firstIndex(of: introductions[rhs]!) ?? 0
            return left != right ? left < right
                : GameRule.allCases.firstIndex(of: lhs)! < GameRule.allCases.firstIndex(of: rhs)!
        }
    }

    private static func bundledLevels() -> [(LevelRef, LevelData)] {
        Zodiac.all.filter { $0.numLevels > 0 }.flatMap { zodiac in
            (1 ... zodiac.numLevels).compactMap { number in
                LevelData.loadFrom(file: "\(zodiac.zodiacType.name)_Level_\(number)")
                    .map { (LevelRef(zodiac: zodiac.zodiacType, number: number), $0) }
            }
        }
    }
}

/// Which handbook rules the player has already looked at, so new ones can wear a dot.
enum RuleHandbookStore {
    private static let seenKey = "ruleHandbookSeen"

    static func seen(in defaults: UserDefaults = .standard) -> Set<GameRule> {
        Set((defaults.stringArray(forKey: seenKey) ?? []).compactMap(GameRule.init(rawValue:)))
    }

    static func markSeen(_ rules: some Sequence<GameRule>, in defaults: UserDefaults = .standard) {
        let all = seen(in: defaults).union(rules)
        defaults.set(all.map(\.rawValue).sorted(), forKey: seenKey)
    }
}
