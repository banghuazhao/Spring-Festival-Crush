import Foundation

struct BossEncounter {
    let configuration: BossConfiguration
    private(set) var health: Int
    private(set) var turns = 0
    private(set) var attackLane = 0
    private(set) var lastDamage = 0
    /// The Jade Snake's vines alternate direction, starting toward the right.
    private(set) var slithersRight = false
    private let stationColumns: [Int]
    private(set) var chargeInterrupted = false
    private var creditedArmor = Set<ObjectIdentifier>()
    private(set) var shieldedMeadowRow: Int?
    private var lastShieldedMeadowRow: Int?
    private var meadowPlotsByRow: [Int: Int] = [:]
    private let peachBaskets: [BlastPreview.Cell]
    private var remainingPeaches: Int
    private(set) var revealsPeachBaskets = false
    private var remainingFortunePaths: Int
    private var gateMoves = 0
    private var openedGateThisAction = false
    private let feastMenus: [[SymbolType]]
    private(set) var creditedFeastIngredients: Set<SymbolType> = []

    static let meadowBloomDamage = 6
    static let peachBasketDamage = 12
    static let morningBellDamage = 8
    static let crowInterruptDamage = 6
    static let fortunePathDamage = 12
    static let openGateTileDamage = 3
    static let fortuneBowlDamage = 12
    static let feastShieldDamage = 10
    static let openFeastTileDamage = 3

    init(configuration: BossConfiguration, stationColumns: [Int] = [], meadowPlotRows: [Int] = [],
         peachBaskets: Set<BlastPreview.Cell> = [], peachCount: Int = 0, fortunePathCount: Int = 0,
         feastRecipes: [[SymbolType]] = [], feastPalette: [SymbolType] = []) {
        self.configuration = configuration
        self.stationColumns = stationColumns
        self.peachBaskets = peachBaskets.sorted { ($0.column, -$0.row) < ($1.column, -$1.row) }
        remainingPeaches = peachCount
        remainingFortunePaths = fortunePathCount
        feastMenus = configuration.kind == .pig ? Self.makeFeastMenus(from: feastRecipes, palette: feastPalette) : []
        health = configuration.health
        if configuration.kind == .goat {
            for row in meadowPlotRows { meadowPlotsByRow[row, default: 0] += 1 }
            _ = raiseMeadowShield()
        }
    }

    var canRaiseMeadowShield: Bool { !meadowPlotsByRow.isEmpty }
    var crowInterrupted: Bool { configuration.kind == .rooster && chargeInterrupted }
    var isGateOpen: Bool { configuration.kind == .dog && health > 0 && (remainingFortunePaths == 0 || gateMoves > 0) }
    var gateOpenMovesRemaining: Int? { isGateOpen && remainingFortunePaths > 0 ? gateMoves : nil }
    var activeFeastMenu: [SymbolType] {
        guard health > 0, !feastMenus.isEmpty else { return [] }
        return feastMenus[(turns / configuration.attackInterval) % feastMenus.count]
    }
    var isFeastShieldOpen: Bool {
        let menu = activeFeastMenu
        return !menu.isEmpty && menu.allSatisfy(creditedFeastIngredients.contains)
    }
    var movesUntilAttack: Int { configuration.attackInterval - turns % configuration.attackInterval }
    var tribute: SymbolType { (turns / configuration.attackInterval).isMultiple(of: 2) ? .redPocket : .dumpling }
    var nextAttackLane: Int { nextStationColumn ?? (turns / configuration.attackInterval * 2 + 2) % 9 }
    var nextStationColumn: Int? {
        guard configuration.kind == .horse, !stationColumns.isEmpty else { return nil }
        return stationColumns[(turns / configuration.attackInterval) % stationColumns.count]
    }
    var markedPeachBasket: BlastPreview.Cell? {
        guard configuration.kind == .monkey, health > 0, remainingPeaches > 0, !peachBaskets.isEmpty else { return nil }
        return peachBaskets[(turns / configuration.attackInterval) % peachBaskets.count]
    }
    /// The Cloud Dragon starts with frost, then alternates with gold frames.
    var nextBreathIsFrost: Bool { (turns / configuration.attackInterval).isMultiple(of: 2) }
    /// The breath that has just landed, read after `advanceTurn` reports an attack.
    var landedBreathIsFrost: Bool { (max(1, turns / configuration.attackInterval) - 1).isMultiple(of: 2) }
    var cue: String {
        guard health > 0 else { return String(localized: "Guardian defeated!") }
        switch configuration.kind {
        case .rat:
            return tribute == .redPocket
                ? String(localized: "Match red envelopes · raid in \(movesUntilAttack) moves")
                : String(localized: "Match dumplings · raid in \(movesUntilAttack) moves")
        case .ox: return String(localized: "Break armor / trigger specials · charge in \(movesUntilAttack) moves")
        case .tiger: return String(localized: "Firecrackers + cascades · row \(9 - nextAttackLane) freezes in \(movesUntilAttack) moves")
        case .rabbit: return String(localized: "Lanterns + locks · column \(nextAttackLane + 1) locks in \(movesUntilAttack) moves")
        case .dragon:
            return nextBreathIsFrost
                ? String(localized: "Dragon tiles + power-ups · column \(nextAttackLane + 1) frosts in \(movesUntilAttack) moves")
                : String(localized: "Dragon tiles + power-ups · column \(nextAttackLane + 1) gilds in \(movesUntilAttack) moves")
        case .snake:
            let column = nextAttackLane + 1
            let moves = movesUntilAttack
            return slithersRight
                ? String(localized: "Snake tiles + vines · slithers left, column \(column) grows in \(moves) moves")
                : String(localized: "Snake tiles + vines · slithers right, column \(column) grows in \(moves) moves")
        case .horse:
            let column = nextAttackLane + 1
            let moves = movesUntilAttack
            return chargeInterrupted
                ? String(localized: "Charge stopped · next checkpoint in \(moves) moves")
                : String(localized: "Checkpoint column \(column) · charge in \(moves) moves")
        case .goat:
            let moves = movesUntilAttack
            if shieldedMeadowRow != nil {
                return String(localized: "Bloom a flower in the marked row · shield shifts in \(moves) moves")
            }
            if canRaiseMeadowShield {
                return String(localized: "Clear Goat tiles · shield returns in \(moves) moves")
            }
            return String(localized: "Shield down · clear Goat tiles")
        case .monkey:
            guard markedPeachBasket != nil else { return String(localized: "Clear Monkey tiles") }
            if revealsPeachBaskets { return String(localized: "All baskets deal damage this move") }
            return String(localized: "Marked basket changes in \(movesUntilAttack) moves")
        case .rooster:
            return crowInterrupted
                ? String(localized: "Crow stopped · next call in \(movesUntilAttack) moves")
                : String(localized: "Marked column freezes in \(movesUntilAttack) moves")
        case .dog:
            if let moves = gateOpenMovesRemaining {
                return String(localized: "Gate open for \(moves) more moves")
            }
            return isGateOpen
                ? String(localized: "Gate stays open · clear Dog tiles")
                : String(localized: "Marked column locks in \(movesUntilAttack) moves")
        case .pig:
            return isFeastShieldOpen
                ? String(localized: "Shield open · clear Pig tiles")
                : String(localized: "Clear both menu tiles · next menu in \(movesUntilAttack) moves")
        }
    }

    mutating func receive(chains: Set<Chain>, cascadeDepth: Int,
                          meadowBlooms: Set<BlastPreview.Cell> = [], rungBells: Int = 0,
                          completedPaths: Int = 0, completedBowls: Int = 0) {
        guard health > 0 else { return }
        let cleared = Set(chains.flatMap(\.clearedSymbols))
        let armor = Set(chains.flatMap { $0.resistedSymbols }).subtracting(creditedArmor)
        creditedArmor.formUnion(armor)
        let damage: Int
        switch configuration.kind {
        case .rat:
            damage = cleared.filter { $0.collectionType.isMatchableTo(tribute) }.count
        case .ox:
            damage = armor.count * 2 + Self.powerActivations(in: chains, cleared: cleared) * 4
        case .tiger:
            damage = cleared.filter { $0.collectionType.isMatchableTo(.firecracker) || (cascadeDepth >= 2 && $0.collectionType.isNormalMatchable) }.count
        case .rabbit:
            let lanterns = cleared.filter { $0.collectionType.isMatchableTo(.lantern) }.count
            let locks = cleared.filter { $0.type == .lock }.count
            damage = lanterns + locks * 2
        case .dragon:
            let dragons = cleared.filter { $0.collectionType.isMatchableTo(.zodiac) }.count
            damage = dragons + Self.powerActivations(in: chains, cleared: cleared) * 3
        case .snake:
            let scales = cleared.filter { $0.collectionType.isMatchableTo(.zodiac) }.count
            let vines = cleared.filter { $0.type == .chocolate }.count
            damage = scales + vines * 2
        case .horse:
            damage = cleared.filter { $0.collectionType.isMatchableTo(.zodiac) }.count
        case .goat:
            let blooms = receiveMeadowBlooms(meadowBlooms)
            let goats = shieldedMeadowRow == nil ? cleared.filter { $0.collectionType.isMatchableTo(.zodiac) }.count : 0
            damage = blooms * Self.meadowBloomDamage + goats
        case .monkey:
            if cascadeDepth >= 2, markedPeachBasket != nil { revealsPeachBaskets = true }
            damage = cleared.filter { $0.collectionType.isMatchableTo(.zodiac) }.count
        case .rooster:
            let paired = chains.contains { $0.combination != nil }
            if paired { chargeInterrupted = true }
            let roosters = cleared.filter { $0.collectionType.isMatchableTo(.zodiac) }.count
            damage = roosters + rungBells * Self.morningBellDamage + (paired ? Self.crowInterruptDamage : 0)
        case .dog:
            let rescued = min(completedPaths, remainingFortunePaths)
            if rescued > 0 {
                remainingFortunePaths -= rescued
                gateMoves = 2
                openedGateThisAction = true
            }
            let dogs = cleared.filter { $0.collectionType.isMatchableTo(.zodiac) }.count
            damage = rescued * Self.fortunePathDamage + dogs * (isGateOpen ? Self.openGateTileDamage : 1)
        case .pig:
            let shieldWasOpen = isFeastShieldOpen
            let types = Set(cleared.map(\.collectionType))
            creditedFeastIngredients.formUnion(activeFeastMenu.filter { ingredient in
                types.contains(ingredient) || types.contains(ingredient.enhancedType)
            })
            let shieldBonus = !shieldWasOpen && isFeastShieldOpen ? Self.feastShieldDamage : 0
            let pigs = cleared.filter { $0.collectionType.isMatchableTo(.zodiac) }.count
            let tileDamage = isFeastShieldOpen ? Self.openFeastTileDamage : 1
            damage = completedBowls * Self.fortuneBowlDamage + shieldBonus + pigs * tileDamage
        }
        takeDamage(damage)
    }

    private mutating func receiveMeadowBlooms(_ blooms: Set<BlastPreview.Cell>) -> Int {
        var credited = 0
        for bloom in blooms {
            guard let plots = meadowPlotsByRow[bloom.row] else { continue }
            meadowPlotsByRow[bloom.row] = plots > 1 ? plots - 1 : nil
            if bloom.row == shieldedMeadowRow { shieldedMeadowRow = nil }
            credited += 1
        }
        return credited
    }

    private mutating func raiseMeadowShield() -> Bool {
        let rows = meadowPlotsByRow.keys.sorted(by: >)
        let next = lastShieldedMeadowRow.flatMap { last in rows.first { $0 < last } } ?? rows.first
        shieldedMeadowRow = next
        lastShieldedMeadowRow = next
        return next != nil
    }

    mutating func receiveStationDelivery(at column: Int) {
        guard configuration.kind == .horse, health > 0 else { return }
        let interrupts = nextStationColumn == column && !chargeInterrupted
        if interrupts { chargeInterrupted = true }
        takeDamage(interrupts ? 22 : 12)
    }

    mutating func receivePeachDeliveries(at baskets: [BlastPreview.Cell]) {
        guard let markedPeachBasket, !baskets.isEmpty else { return }
        let damage = baskets.filter { revealsPeachBaskets || $0 == markedPeachBasket }.count * Self.peachBasketDamage
        remainingPeaches = max(0, remainingPeaches - baskets.count)
        if remainingPeaches == 0 { revealsPeachBaskets = false }
        takeDamage(damage)
    }

    mutating func finishBoardAction(advancesPaidTurn: Bool = false) {
        revealsPeachBaskets = false
        creditedFeastIngredients.removeAll(keepingCapacity: true)
        if !advancesPaidTurn { openedGateThisAction = false }
    }

    private mutating func takeDamage(_ damage: Int) {
        lastDamage = min(health, damage)
        health = max(0, health - damage)
        if health == 0 {
            shieldedMeadowRow = nil
            revealsPeachBaskets = false
            creditedFeastIngredients.removeAll()
        }
    }

    private static func makeFeastMenus(from recipes: [[SymbolType]], palette: [SymbolType]) -> [[SymbolType]] {
        var menus: [[SymbolType]] = []
        var unique = Set<Set<SymbolType>>()
        func appendPairs(in types: [SymbolType]) {
            for (first, second) in zip(types, types.dropFirst()) where first != second {
                if unique.insert([first, second]).inserted { menus.append([first, second]) }
            }
        }
        for recipe in recipes { appendPairs(in: recipe) }
        // Give a single-pair recipe a changing menu when the board has other colors.
        if menus.count < 2 { appendPairs(in: palette) }
        return menus
    }

    /// Every enhanced tile, Lightning or Lucky Five that fired in this batch of chains.
    private static func powerActivations(in chains: Set<Chain>, cleared: Set<Symbol>) -> Int {
        let enhanced = cleared.filter { $0.type.isEnhanced }.count
        let specials = Set(chains.filter { $0.chainType == .fiveEffect || $0.chainType == .lightning }
            .map { $0.chainType.description }).count
        let combined = chains.reduce(0) { $0 + ($1.combination?.fiveCount ?? 0) + ($1.combination?.lightningCount ?? 0) }
        let reactions = chains.flatMap(\.detonations).filter { $0.type == .five || $0.type == .lightning }.count
        let convertedBolts = chains.flatMap(\.transformedSymbols).filter { $0.type == .lightning }.count
        return enhanced + specials + combined + reactions + convertedBolts
    }

    /// Called only after a paid, valid move has fully settled. Never on a tool or invalid swap.
    mutating func advanceTurn() -> Bool {
        guard health > 0 else { return false }
        attackLane = nextAttackLane
        turns += 1
        creditedArmor.removeAll()
        let attacks = turns.isMultiple(of: configuration.attackInterval)
        if configuration.kind == .dog {
            // An open gate protects the whole move, including a move that uses its final charge.
            let guarded = !isGateOpen
            if gateMoves > 0 && !openedGateThisAction { gateMoves -= 1 }
            openedGateThisAction = false
            return attacks && guarded
        }
        if attacks, configuration.kind == .goat { return raiseMeadowShield() }
        if attacks, configuration.kind == .monkey { return markedPeachBasket != nil }
        if configuration.kind == .pig {
            creditedFeastIngredients.removeAll(keepingCapacity: true)
            return attacks && feastMenus.count > 1
        }
        if attacks, configuration.kind == .snake { slithersRight.toggle() }
        if attacks, chargeInterrupted {
            chargeInterrupted = false
            return false
        }
        return attacks
    }
}
