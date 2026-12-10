import Foundation

/// One guardian reaction for the HUD avatar. A fresh id on every event lets the
/// view replay the same reaction twice in a row (two hits, two raids).
struct BossEvent: Equatable, Identifiable {
    enum Kind: Equatable {
        case hit(Int)
        /// One move before the guardian's raid: the avatar winds up.
        case windUp
        case attack
        case intercepted
        case defeated
    }

    let id = UUID()
    let kind: Kind
}

extension BossEncounter {
    var feastMenuDescription: String {
        let ingredients = activeFeastMenu.map {
            BoardAccessibilityCell.tileName(for: $0, zodiac: configuration.kind.zodiac)
        }
        return ListFormatter.localizedString(byJoining: ingredients)
    }
}

extension BossConfiguration.Kind {
    var avatar: String { zodiac.emoji }

    /// Short lines the guardian says in its speech bubble.
    func taunt(for event: BossEvent.Kind) -> String {
        switch (self, event) {
        case (.rat, .windUp): String(localized: "My treasury needs more tribute…")
        case (.rat, .attack): String(localized: "Mine now! Squeak!")
        case (.rat, .hit): String(localized: "Hey, those were mine!")
        case (.rat, .defeated): String(localized: "Fine, keep your fortune!")
        case (.ox, .windUp): String(localized: "Hooves down… charging!")
        case (.ox, .attack): String(localized: "Iron hide, iron will!")
        case (.ox, .hit): String(localized: "Moo! That cracked!")
        case (.ox, .defeated): String(localized: "You out-pushed an ox!")
        case (.tiger, .windUp): String(localized: "Feel the winter wind…")
        case (.tiger, .attack): String(localized: "Snowfang strikes!")
        case (.tiger, .hit): String(localized: "Grr! Firecrackers!")
        case (.tiger, .defeated): String(localized: "Spring wins this year…")
        case (.rabbit, .windUp): String(localized: "Hop, hop… mind your step!")
        case (.rabbit, .attack): String(localized: "Locked by moonlight!")
        case (.rabbit, .hit): String(localized: "Eek! My lanterns!")
        case (.rabbit, .defeated): String(localized: "Back to the moon I go…")
        case (.dragon, .windUp): String(localized: "The clouds are gathering…")
        case (.dragon, .attack): String(localized: "Feel the sky's breath!")
        case (.dragon, .hit): String(localized: "Roar! My pearl!")
        case (.dragon, .defeated): String(localized: "Ride the clouds, traveler.")
        case (.snake, .windUp): String(localized: "The path is closing…")
        case (.snake, .attack): String(localized: "Slither!")
        case (.snake, .hit): String(localized: "Hiss! My vines!")
        case (.snake, .defeated): String(localized: "The grotto is yours…")
        case (.horse, .windUp): String(localized: "Charging for the next station!")
        case (.horse, .attack): String(localized: "Make way for the Sunrise Horse!")
        case (.horse, .hit): String(localized: "That was a swift delivery!")
        case (.horse, .defeated): String(localized: "Ride onward, courier!")
        case (.goat, .windUp): String(localized: "The clouds are drifting…")
        case (.goat, .attack): String(localized: "Cloud shield rising!")
        case (.goat, .hit): String(localized: "A flower through the clouds!")
        case (.goat, .defeated): String(localized: "The hills are yours to explore.")
        case (.goat, .intercepted): String(localized: "You opened the cloud shield!")
        case (.monkey, .windUp): String(localized: "The baskets are about to switch!")
        case (.monkey, .attack): String(localized: "Try another basket!")
        case (.monkey, .hit): String(localized: "The peach tree is shaking!")
        case (.monkey, .defeated): String(localized: "Well played, peach picker!")
        case (.rooster, .windUp): String(localized: "Dawn is breaking!")
        case (.rooster, .attack): String(localized: "Hear the morning crow!")
        case (.rooster, .hit): String(localized: "That shook the pavilion!")
        case (.rooster, .defeated): String(localized: "The morning is yours!")
        case (.rooster, .intercepted): String(localized: "You stopped the crow!")
        case (.dog, .windUp): String(localized: "I guard this gate!")
        case (.dog, .attack): String(localized: "The gate is locked!")
        case (.dog, .hit): String(localized: "Steady paws!")
        case (.dog, .defeated): String(localized: "The courtyard is yours!")
        case (.dog, .intercepted): String(localized: "You opened the gate!")
        case (.pig, .windUp): String(localized: "The menu is about to change!")
        case (.pig, .attack): String(localized: "A fresh menu!")
        case (.pig, .hit): String(localized: "That was a feast!")
        case (.pig, .defeated): String(localized: "The banquet is yours!")
        case (.pig, .intercepted): String(localized: "You opened the menu shield!")
        case (_, .intercepted): String(localized: "You stopped the charge!")
        }
    }
}
