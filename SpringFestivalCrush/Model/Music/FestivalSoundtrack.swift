import Foundation

/// Where the festival is playing. A chapter keeps one leitmotif from its level path
/// through a guardian fight, so the animal — not the individual level — owns the music.
enum FestivalMusicScene: Equatable {
    case journey
    case chapter(ChineseZodiac)

    /// Chapter beds are recorded tracks from Pixabay, used under the Pixabay Content License.
    /// Rat AtlasAudio, Ox Kulakovka, Tiger Tunetank, Rabbit Tunetank, Dragon FASSounds,
    /// Snake AudioBay, Horse Viacheslav Starostin, Goat ChineseZenMusic, Monkey Jonas Blakewood,
    /// Rooster Studio Kolomna, Dog Nourished by Music, Pig ikoliks.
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
