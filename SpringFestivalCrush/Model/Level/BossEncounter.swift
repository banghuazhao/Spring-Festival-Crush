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

    init(configuration: BossConfiguration, stationColumns: [Int] = []) {
        self.configuration = configuration
        self.stationColumns = stationColumns
        health = configuration.health
    }

    var movesUntilAttack: Int { configuration.attackInterval - turns % configuration.attackInterval }
    var tribute: SymbolType { (turns / configuration.attackInterval).isMultiple(of: 2) ? .redPocket : .dumpling }
    var nextAttackLane: Int { nextStationColumn ?? (turns / configuration.attackInterval * 2 + 2) % 9 }
    var nextStationColumn: Int? {
        guard configuration.kind == .horse, !stationColumns.isEmpty else { return nil }
        return stationColumns[(turns / configuration.attackInterval) % stationColumns.count]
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
        }
    }

    mutating func receive(chains: Set<Chain>, cascadeDepth: Int) {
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
        }
        takeDamage(damage)
    }

    mutating func receiveStationDelivery(at column: Int) {
        guard configuration.kind == .horse, health > 0 else { return }
        let interrupts = nextStationColumn == column && !chargeInterrupted
        if interrupts { chargeInterrupted = true }
        takeDamage(interrupts ? 22 : 12)
    }

    private mutating func takeDamage(_ damage: Int) {
        lastDamage = min(health, damage)
        health = max(0, health - damage)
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
        if attacks, configuration.kind == .snake { slithersRight.toggle() }
        if attacks, chargeInterrupted {
            chargeInterrupted = false
            return false
        }
        return attacks
    }
}
