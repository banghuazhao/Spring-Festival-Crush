import Foundation

struct BossConfiguration: Codable {
    enum Kind: String, Codable {
        case rat, ox, tiger, rabbit, dragon, snake, horse, goat, monkey, rooster, dog, pig

        var zodiac: ChineseZodiac {
            switch self {
            case .rat: .rat
            case .ox: .ox
            case .tiger: .tiger
            case .rabbit: .rabbit
            case .dragon: .dragon
            case .snake: .snake
            case .horse: .horse
            case .goat: .goat
            case .monkey: .monkey
            case .rooster: .rooster
            case .dog: .dog
            case .pig: .pig
            }
        }

        var title: String {
            switch self {
            case .rat: String(localized: "🐭 Treasury Rat")
            case .ox: String(localized: "🐮 Iron Ox")
            case .tiger: String(localized: "🐯 Snowfang Tiger")
            case .rabbit: String(localized: "🐰 Jade Rabbit")
            case .dragon: String(localized: "🐲 Cloud Dragon")
            case .snake: String(localized: "🐍 Jade Snake")
            case .horse: String(localized: "🐴 Sunrise Horse")
            case .goat: String(localized: "🐑 Cloud Goat")
            case .monkey: String(localized: "🐵 Peachwood Monkey")
            case .rooster: String(localized: "🐔 Golden Rooster")
            case .dog: String(localized: "🐶 Gatekeeper Dog")
            case .pig: String(localized: "🐷 Fortune Pig")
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
            case .goat: String(localized: "Each meadow flower deals 6 damage. Bloom a flower in the marked row to break the cloud shield. Clear Goat tiles for 1 damage each while the shield is down. Every 3 moves the shield moves to an unfinished row.")
            case .monkey: String(localized: "Drop peaches into the marked basket for 12 damage each. The Monkey moves the mark every 3 moves. From the second cascade of a move onward, every basket deals damage. Clear Monkey tiles for 1 damage each.")
            case .rooster: String(localized: "Clear Rooster tiles for 1 damage and ring bells for 8 each. Swap two power-ups together for 6 damage and stop the next crow. Every 3 moves, a crow freezes up to two tiles in the marked column.")
            case .dog: String(localized: "Complete a fortune path for 12 damage and open the gate for two more moves. The gate stays open once every path is complete. Clear Dog tiles for 1 damage while the gate is closed and 3 while it is open. The closed gate locks up to two tiles in the marked column every 3 moves.")
            case .pig: String(localized: "Complete a Fortune Bowl for 12 damage. Clear both menu tiles in one move for 10 damage and open the shield. Pig tiles deal 1 damage each while the shield is closed and 3 while it is open. The menu changes every 3 moves.")
            }
        }
    }

    let kind: Kind
    let health: Int
    var attackInterval: Int { kind == .ox ? 4 : 3 }
}
