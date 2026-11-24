import Foundation

/// Where the festival is playing. A chapter keeps one leitmotif from its level path
/// through a guardian fight, so the animal — not the individual level — owns the music.
enum FestivalMusicScene: Equatable {
    case journey
    case chapter(ChineseZodiac)

    var filename: String {
        switch self {
        case .journey:
            "Chinatown.mp3"
        case .chapter(let zodiac):
            "\(zodiac.name)Theme.m4a"
        }
    }
}

enum FestivalSoundtrack {
    static func scene(for zodiac: ChineseZodiac?) -> FestivalMusicScene {
        zodiac.map { .chapter($0) } ?? .journey
    }
}
