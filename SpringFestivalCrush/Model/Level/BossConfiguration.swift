import Foundation

struct BossConfiguration: Codable {
    enum Kind: String, Codable {
        case rat, ox, tiger, rabbit, dragon, snake, horse

        var title: String {
            switch self {
            case .rat: String(localized: "🐭 Treasury Rat")
            case .ox: String(localized: "🐮 Iron Ox")
            case .tiger: String(localized: "🐯 Snowfang Tiger")
            case .rabbit: String(localized: "🐰 Jade Rabbit")
            case .dragon: String(localized: "🐲 Cloud Dragon")
            case .snake: String(localized: "🐍 Jade Snake")
            case .horse: String(localized: "🐴 Sunrise Horse")
            }
        }

        var instructions: String {
            switch self {
            case .rat: String(localized: "Match the current tribute: red envelopes, then dumplings. The Rat changes tribute and armors two treasures every 3 moves.")
            case .ox: String(localized: "Crack armor for 2 damage. Trigger an enhanced tile, lightning or star for 4 damage. The Ox armors three tiles every 4 moves.")
            case .tiger: String(localized: "Clear firecrackers for damage; every tile in a second cascade or later also deals damage. Every 3 moves, the Tiger freezes up to two tiles in the marked row.")
            case .rabbit: String(localized: "Clear lanterns for 1 damage and break locks for 2. Every 3 moves, the Rabbit hops to the marked column and locks two tiles there.")
            case .dragon: String(localized: "Clear Dragon tiles for 1 damage. Activate a power-up for 3. Every 3 moves, the Dragon breathes down the marked column, alternating frost and gold frames on two tiles.")
            case .snake: String(localized: "Clear Snake tiles for 1 damage and cut a vine for 2. Every 3 moves the vines slither one step and a new vine grows in the marked column. A vine left beside an open match can spread.")
            case .horse: String(localized: "Clear Horse tiles for 1 damage. Deliver a gift to its matching station for 12. Delivery to the marked checkpoint deals 10 extra damage and stops the next charge. Every 3 moves, an uninterrupted charge locks up to two tiles.")
            }
        }
    }

    let kind: Kind
    let health: Int
    var attackInterval: Int { kind == .ox ? 4 : 3 }
}
