# Spring Festival Crush - Match 3

[![App Store](https://img.shields.io/badge/App%20Store-Available-blue)](https://apps.apple.com/app/spring-festival-crush-match-3/id1495828131)
[![Swift](https://img.shields.io/badge/Swift-5.0+-orange.svg)](https://swift.org)
[![iOS](https://img.shields.io/badge/iOS-17.0+-blue.svg)](https://developer.apple.com/ios/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE.md)

## 🎮 Demo

<p align="center">
    <img src="./screenshots/1.gif" width="300" alt="Gameplay Demo">
</p>

## Overview

**Spring Festival Crush - Match 3** is a vibrant match-3 puzzle game that captures the essence of the Spring Festival. Immerse yourself in a world filled with festive joy, challenging puzzles, and stunning graphics that celebrate the season.

## ✨ Features

* 🎉 **Festive Theme**: Dive into the spirit of the Spring Festival with themed levels and elements that bring the celebration to life.
* 🧩 **Challenging Gameplay**: Explore 240 levels across all twelve zodiac chapters, from Rat to Pig, including compact tactical boards, alternate guardian arenas, power-up mastery missions, gift deliveries and mixed-goal capstones.
* ⚡ **Smooth Experience**: Enjoy fluid animations and intuitive controls for a seamless gaming experience.
* 🎵 **Immersive Audio**: Experience traditional Chinese music and sound effects that enhance the festive atmosphere.
* 🌟 **Multiple Zodiac Themes**: Play through different Chinese zodiac animal themes with unique challenges.
* 📊 **Progress Tracking**: Save your progress and track your achievements across all levels.
* 💥 **Special Power-Up Tiles**: Earn powerful tiles through skillful matches for explosive chain reactions.
* ❤️ **Lives System**: Ten hearts pace your play session, regenerating over time — or refill instantly with a rewarded video.
* 🧰 **Pre-Level Boosters**: Spend coins earned from levels on extra moves or a tile-clearing hammer before a tough level.
* 🧩 **Rich Level Mechanics**: Multi-hit vault locks, spreading chocolate blockers, jelly overlays, ice-frozen tiles, ingredient-escort goals, and optional countdown timers.
* 🧧 **Daily Red Envelope**: Open a 红包 every day and keep a 7-day streak going for bigger gifts.
* 🎁 **Star Chests**: Every chapter hides three chests that open as you collect stars.
* 🔄 **Ruyi Swap**: A new tool that swaps any two neighbouring tiles — no match needed, no move spent.
* 🎆 **Festival Finale**: Leftover moves burst into fireworks, with guzheng notes that climb with every cascade.
* 🍫 **Chocolate Garden**: Tend moon blossoms while containing a spreading chocolate pocket in Rabbit 16.
* 🔍 **Power-Up Blast Previews**: Hold a tile briefly, then drag to a neighbor to inspect direct hits before releasing. Quick swipes swap immediately.
* ⚡ **Power-Up Workshop**: Starting at Rat 6, open the Rule Handbook to try all five power-up combinations and a two-move Lightning challenge. Practice retries are free.
* ⚡ **Power-Up Mastery**: Complete activation missions with direct powers, pairings and chain reactions.
* 🎁 **Gift Delivery**: Open paths to the bottom exits or collect a gift directly with a special blast or Hammer.
* 🐴 **Sunrise Meadows**: Route marked gifts to matching Sun, Moon, and Cloud stations. Deliver to the Sunrise Horse’s highlighted checkpoint to stop its next charge.
* 🐑 **Peach Blossom Hills**: Clear tiles on marked meadow plots across moves to grow flowers. Bloom a flower in the highlighted row to open the Cloud Goat’s shield.
* 🐵 **Peachwood Village**: Clear tiles below peaches so they fall into baskets anywhere on the board. Aim for the marked basket or set off a cascade to reveal the Peachwood Monkey’s decoys.
* 🐔 **Dawn Pavilion**: Clear beside morning bells to ring them before their charge expires. Swap two power-ups to interrupt the Golden Rooster’s next crow.
* 🐶 **Fortune Courtyard**: Clear glowing seals in order to restore Fortune Paths and collect their pouches. Complete a path to open the Gatekeeper Dog’s gate and strengthen Dog matches.
* 🐷 **Prosperity Springs**: Serve Fortune Bowls by matching the ingredients in each recipe. Clear both tiles on the Fortune Pig’s rotating menu in one move to open its shield.
* 💡 **Goal-Aware Hints**: Quiet move outlines consider the goals still unfinished on the board.
* 🏮 **Chapter Capstones**: Put gift delivery and power-up mastery together in each chapter's level 20.
* 🗺️ **Board Scouting**: Inspect fixed obstacles, overlays, gifts and starting powers before playing; random tile spaces stay neutral.
* 💬 **Focused Retry Advice**: Get one practical tip based on the goals or guardian left unfinished.

## 📱 Screenshots

<p align="center">
    <img src="./screenshots/1.gif" width="200" alt="Gameplay">
    <img src="./screenshots/s1.webp" width="200" alt="Screenshot 1">
    <img src="./screenshots/3.png" width="200" alt="Screenshot 2">
</p>

## 🧳 Requirements

- **iOS Version**: iOS 17.0 or later
- **Compatible Devices**: iPhone, iPad
- **Xcode**: 15.0 or later
- **Swift**: 5.0+

## 💻 Installation

### iOS App Store

The game is available for download on the App Store. Click the link below to download:

[![Download on the App Store](https://developer.apple.com/assets/elements/badges/download-on-the-app-store.svg)](https://apps.apple.com/app/spring-festival-crush-match-3/id1495828131)

### Local Development

1. **Clone the repository**:
   ```bash
   git clone https://github.com/banghuazhao/Spring-Festival-Crush.git
   cd Spring-Festival-Crush
   ```

2. **Open the project**:
   - Open `SpringFestivalCrush.xcodeproj` in Xcode
   - Select your target device or simulator

3. **Build and run**:
   - Press `Cmd + R` to build and run the project
   - Or click the "Play" button in Xcode

## 🎯 How to Play

1. **Match 3 or More**: Swipe to match three or more identical elements in a row to clear them from the board.
2. **Complete Objectives**: Meet the goals for each level within the allotted moves or time limit.
3. **Progress Through Levels**: Advance through increasingly difficult levels and unlock new challenges as you go.
4. **Unlock Zodiac Themes**: Complete levels to unlock different Chinese zodiac animal themes.

### VoiceOver

The puzzle board exposes tiles in reading order, with rows numbered from the top and columns from the left. Each tile announces its type and local objectives, including protection layers, morning bell timers, fortune seal order, and gift exits. Double-tap a tile to select it, then double-tap a neighbor to swap; double-tap the selected tile again to cancel. The Actions rotor also offers **Swap up/down/left/right**, **Suggest a move**, and **Read board status**. With Festival Hammer selected, double-tap a tile to use it. Ruyi Swap uses the same selection and directional actions as a normal move.

Use **Preview up/down/left/right** on a power-up or its neighbor to hear the direct blast area before deciding to swap. **Read preview details** lists the affected rows and column ranges, preserving holes in shaped boards. Previews do not select tiles, spend moves, or use tools. Protection can absorb hits, and reactions or falling tiles can extend the result. A preview expires when gameplay changes its board, tool mode, or level, or when gameplay pauses.

Choose **Rows**, **Power-ups**, or **Goal tiles** in the VoiceOver rotor to explore faster. Swipe up or down to jump to the next or previous matching position. Rows preserve the closest playable column on shaped boards, and Goal tiles skips objectives that are already complete. Navigation stops at the edge and never spends a move or uses a tool.

In **Settings → Accessibility → Timed levels**, choose **Standard**, **Extra time (2×)**, or **Untimed**. The choice applies when starting or restarting an attempt; changing it during a level or continue offer keeps that attempt's current clock. Untimed removes the countdown while keeping the level's move limit. The level briefing shows the chosen time, and untimed attempts display an Untimed label in the HUD.

Board controls pause during cascades and are hidden behind pause, refill, and result screens. Once a move or Hammer action settles, speech names each changed goal, progress made, remaining counts, and any goals completed, alongside score and moves. **Read board status** gives the current count for every goal. Labels and actions support English, Simplified Chinese, and Traditional Chinese.

In **Settings → Accessibility → Board announcements**, choose **Brief** for essential move results or **Detailed** for progress on each goal. **Repeat last move result** in the Actions rotor replays the settled turn even after reading status, exploring tiles, or previewing a swap. Switching the speech preference also changes how the saved result is replayed. Returning from pause restores the last focused tile; a new attempt starts at the board instructions. Win, loss, and continue screens focus their heading.

Gameplay text follows Dynamic Type. At larger sizes, the HUD, board, and tools use a vertical scrolling layout so goals and controls stay readable. With a hardware keyboard, use the arrow keys to explore tiles, **Return** or **Space** to select and swap, and **Escape** to cancel the selection or targeting tool. The cursor has a visible outline; navigation skips holes and stops at the edge. Scroll from the HUD or tools; drags starting on the board still move tiles. System accessibility keyboard commands retain priority. Switch Control scans the board in row groups before entering individual tiles.

Before playing, explore **Board scout** cell by cell to hear fixed obstacles, powers, protection layers, gifts, and delivery exits. Holes have their own positions, and ordinary spaces are described as random tiles. Scouting reads the authored layout without dealing tiles or changing progress; the heading still announces the board totals.

For release verification, enable VoiceOver on an iPhone or iPad and play a normal level plus a shaped guardian board. Check touch exploration against tile positions, reading order, selection/cancellation, the Actions and navigation rotors, power-ups, both targeting tools, speech detail/replay, and focus after pause, restart, and results. Check each timer option when starting, restarting, and continuing a timed level. At the largest text size, scroll to the board and tools and play both horizontal and vertical swaps. Check a physical keyboard and Switch Control row scanning on a device. Automated coverage lives in `BoardAccessibilityTests`, `BlastPreviewInteractionTests`, `TimedLevelAccessibilityTests`, `SpeechAccessibilityPreferenceTests`, and the gameplay HUD regression snapshots.

### 💥 Special Tiles

| Match | Tile | Effect |
|-------|------|--------|
| 4 in a row | 💥 Enhanced | Explodes all surrounding tiles with a shockwave |
| 5 in a row | 🌟 Universal (Five) | Swap with any tile to clear **every** tile of that type on the board |
| L / T shape | ⚡ Lightning | Clears the entire row **and** column instantly |
| 🔒 Lock | Lock | Requires an adjacent match to break free |
| ⛓️ Heavy Lock | Heavy Lock | Takes two adjacent matches to remove |

Special tiles can be swapped directly to trigger their effect at any time. Some levels start with one already on the board — a preview of what's to come, or a helping hand on a tougher level.

### 🧩 Level Elements

| Element | Behavior |
|---------|----------|
| 🔐 Vault Lock | Three-hit lock: vault → heavy lock → lock → cleared |
| 🍫 Chocolate | Clears like a lock, but spreads to an adjacent tile each move if left alone |
| 🌸 Moon Blossom | A layer under the tile (pale = 1 clear, deep pink = 2) — clear whatever sits on top to collect it |
| 🧊 Ice | Freezes a tile in place; breaks one layer at a time when a neighboring match clears |
| 🎁 Ingredient | Guide it down to the bottom row to collect it |
| ⏱️ Timer | Some levels race the clock in addition to (or instead of) move count |

### ❤️ Lives & Boosters

- Start with 10 lives; one is spent each time you fail a level, regenerating over time.
- Out of lives? Watch a rewarded video for +1 life, or wait for the countdown.
- Before a tough level, spend coins (earned by completing levels) on a **+5 Moves** boost, a **Hammer** that clears one tile of your choice mid-level, or a **Ruyi Swap** that trades any two neighbouring tiles.
- Ran out just short of the goal? Keep going with **+5 moves** (or +20 seconds) for coins or a rewarded video, up to three times per attempt.

## 🏗️ Project Structure

```
SpringFestivalCrush/
├── Model/                 # Data models and game logic
│   ├── Game/             # Core game mechanics
│   ├── Level/            # Level data and objectives
│   ├── Music/            # Audio management
│   ├── Record/           # Progress tracking
│   └── Settings/         # App settings and themes
├── Scene/                # SpriteKit game scenes
├── View/                 # SwiftUI views and UI components
├── Assets.xcassets/      # Images and app icons
├── Sounds/               # Audio files
├── Levels/               # Level configuration files
└── Util/                 # Utility classes and extensions
```

## 🛠️ Development

### Tech Stack

- **Language**: Swift 5.0+
- **Game Framework**: SpriteKit
- **UI Framework**: SwiftUI
- **Concurrency**: Swift Concurrency (async/await)
- **Data Persistence**: SwiftData
- **Ad Integration**: Google AdMob
- **Build System**: Xcode

### Level Solver

`tools/simulate_levels.sh` plays every bundled level hundreds of times in the simulator with a sensible bot and a random bot, using the same `Level` calls as `GameModel`. It writes win rates, star rates, spare moves, the median winning score and the goal most often left unfinished to [docs/level-balance-report.md](docs/level-balance-report.md).

```bash
tools/simulate_levels.sh                              # every level, 200 games each
SIM_RUNS=400 tools/simulate_levels.sh Rabbit Tiger_Level_12
```

`LevelBalanceTests` also runs on every test pass: each level must be won by the bot at least once, and no lock goal may ask for more locks than the board holds.

### Key Features

- **Modern Swift**: Leverages the latest Swift features including async/await and SwiftData
- **Performance Optimized**: Efficient memory management and smooth 60fps gameplay
- **Accessibility**: Supports VoiceOver and other accessibility features
- **Localization**: Available in English, Simplified Chinese, and Traditional Chinese

## 📋 Release Notes

### Version 3.6.0
- 🧩 Twenty new levels: compact 5 × 5 challenges, a chocolate-pressure blossom garden, guardian rematches, power-up mastery missions, gift deliveries and mixed-goal capstones
- ⚡ Each chapter's level 18 asks you to trigger power-ups; combinations and chain reactions also count
- 🎁 Each chapter's level 19 introduces gift routes, with bottom-row exit markers and direct collection by special blasts or Hammer
- 🏮 Each chapter's level 20 combines gift delivery and power-up activation goals in one capstone board
- 🗺️ A static board scout shows the authored layout before Play, with neutral spaces for random tiles
- 💬 Defeat screens offer one relevant strategy tip for the unfinished goals or living guardian
- 💡 Gentle hints now consider unfinished goals when choosing a move
- 🔍 Power-up blast previews: inspect the direct affected cells before releasing an activating swap; move back to cancel
- 🍫 Chocolate now appears in the campaign, with its rule taught on Rabbit 16 and available in the handbook
- ❤️ Accurate guardian recap: continue offers show remaining guardian health and reserve near-defeat wording for low health
- ⏸️ Pause recap: review remaining goals, moves, time, and guardian health before resuming
- ⭐ Clearer star goals: completing a level earns the first star, and the victory screen shows the score gap to the next star for that attempt
- 📖 Illustrated combo recipes: expand the rule handbook's new guide to learn all five existing power-up pairings
- 🌏 English, Simplified Chinese, and Traditional Chinese support for the new guidance

See [docs/star-guidance-and-combo-recipes.md](docs/star-guidance-and-combo-recipes.md) for scope and verification.
See [docs/guardian-and-pause-recaps.md](docs/guardian-and-pause-recaps.md) for the continue and pause summaries.
See [docs/gameplay-expansion.md](docs/gameplay-expansion.md) for the new boards, guardian arenas and blast previews.
See [docs/mastery-delivery-and-hints.md](docs/mastery-delivery-and-hints.md) for the mastery missions, gift routes and goal-aware hints.
See [docs/capstone-levels.md](docs/capstone-levels.md) for the four mixed-goal chapter capstones.
See [docs/board-scouting-and-retry-advice.md](docs/board-scouting-and-retry-advice.md) for planning previews and focused retry tips.

### Version 3.5
- ⭐ **Stars that mean something**: any win earns ★, while ★★ and ★★★ now sit at the 40th and 80th percentile of the solver's winning scores, so replays and the last star chest are a real goal
- 🏆 **Best scores**: the victory screen celebrates a **New best!** and the level briefing shows each level's best score
- 🐯 Smoother difficulty: Tiger 2, 4, 5, 6, 7, 8, 9, Ox 7, 11, 14 and Rabbit 14 now sit in their difficulty bands
- 🛡️ If saved progress ever fails to open, the game starts instead of crashing on launch

See [docs/stars-and-balance.md](docs/stars-and-balance.md) for details.

### Version 3.4
- 🐰 **Rabbit chapter — Moon Blossom Garden**: 15 new levels, ending with the 🐰 **Jade Rabbit** guardian, who takes damage from lanterns and broken locks and locks two tiles in a marked column every 3 moves
- 🌸 **Moon blossoms**: pink squares under the tiles; clear the tile on top to collect them, deep pink ones twice
- 🔐 **Vault locks** arrive on the board for the first time (three matches to open)
- 🐯 **Tiger** grows to 15 levels; the Snowfang Tiger guardian moves to the new chapter finale, Tiger 15
- 🐛 Players who had already beaten the last level of a chapter now go straight on to its new levels, instead of having to replay that level to unlock them
- 🧪 Level solver tool and a balance report for every level

See [docs/rabbit-chapter-and-level-solver.md](docs/rabbit-chapter-and-level-solver.md) for details.

### Version 3.3
- 🔁 **Continue offer**: out of moves or time, buy +5 moves / +20 seconds instead of losing straight away
- 🔄 **Ruyi Swap** tool: swap any two neighbouring tiles, no match needed, no move spent
- 🧧 **Daily red envelope** with a 7-day login streak, and 🎁 **star chests** on every chapter map
- 🎆 **Festival Finale**: fireworks and rising guzheng notes for every move left over
- 🐯 **Guardian personality**: reactions, damage pops, wind-ups, raids and taunts
- 🎵 New procedurally synthesized sounds (pentatonic guzheng, gong, drum, firecrackers), Core Haptics patterns and hit-stop on big impacts
- ⭐ App Store rating prompt, shown only after 3-star clears or guardian wins
- 🌏 Full Simplified and Traditional Chinese localization of the game UI

See [docs/festival-retention-update.md](docs/festival-retention-update.md) for details.

### Version 3.0
- 🌟 New **Universal (Five)** power-up tile: match 5 in a row to earn it, then swap to clear every tile of one type
- ⚡ New **Lightning** power-up tile: formed from L/T-shape matches, clears an entire row and column at once
- 💥 **Double-lock** tile mechanic: heavy locks require two adjacent matches to break
- 🎨 Distinct activation effects for each power-up (shockwave ring, beam chain-link pull, yellow flash bar)
- 🐾 **Tiger** zodiac: 10 new levels added
- 📈 **Rat** and **Ox** zodiacs extended to 15 levels each
- 🔧 Enhanced tile now spawns at the exact position of the swapped tile
- ❤️ **Lives system**: 10 hearts, regenerating over time, with a rewarded-video refill option
- 🧰 **Pre-level boosters**: spend coins on +5 moves or a tile-clearing hammer before a level starts
- 🎬 **Rewarded video ads** for bonus lives and coins
- 🎓 **First-time tutorial hint** highlighting a real swappable pair on your very first level
- 🧩 **New level elements**: three-hit vault locks, spreading chocolate blockers, jelly overlays,
  ice-frozen tiles, ingredient-escort goals, and optional countdown timers — all authorable in any
  level's data, not just debug content
- 🌟 Special power-up tiles can now be **pre-placed in level data**, giving 17 levels across all
  three zodiacs a tutorial preview or a difficulty-easing assist
- 🖥️ Rebuilt in-game HUD as a proper component system (measured layout instead of hardcoded
  offsets, a single-banner hint system, a data-driven booster tray) — fixes a real layout bug
  where the HUD could balloon to fill the screen
- 🐛 Fixed candies falling straight through locks/blockers instead of stopping at them, then
  reworked hole-filling into a proper water-flow model (diagonal cascade around blockers) after
  the first fix left permanent gaps — and fixed a same-row variant of that fix that could freeze
  the game by oscillating forever between two blocked cells
- 🐛 Fixed selection indicator showing a broken-image cross on emoji-rendered tiles
- 🐛 Fixed rewarded ads failing to load (wrong ad format) and failing to present from inside a sheet
- 🐛 Fixed two levels with lock targets that mathematically exceeded the lock tiles available,
  making them unwinnable regardless of skill

### Version 2.0
- ✨ Enhanced graphics and animations
- 🎵 Improved audio experience with traditional Chinese music
- 🌟 Added new zodiac themes and levels
- 📊 Better progress tracking and achievements
- 🐛 Bug fixes and performance improvements

### Version 1.0
- 🎮 Initial release with core match-3 gameplay
- 🎨 Spring Festival themed graphics and elements
- 📱 Support for iPhone and iPad

## 🤝 Contributing

We welcome contributions to the project! Here's how you can help:

1. **Fork the repository**
2. **Create a feature branch**: `git checkout -b feature/amazing-feature`
3. **Commit your changes**: `git commit -m 'Add some amazing feature'`
4. **Push to the branch**: `git push origin feature/amazing-feature`
5. **Open a Pull Request**

### Development Guidelines

- Follow Swift style guidelines
- Add comments for complex logic
- Test on both iPhone and iPad
- Ensure accessibility compliance

## 🐛 Issues & Support

If you encounter any bugs or have suggestions:

- **GitHub Issues**: [Open an issue](https://github.com/banghuazhao/Spring-Festival-Crush/issues)
- **App Store Reviews**: Leave a review on the App Store
- **Email Support**: Contact us through the app settings

## 📞 Contact

Get in touch with us:

- **GitHub**: [@banghuazhao](https://github.com/banghuazhao)
- **App Store**: [Spring Festival Crush - Match 3](https://apps.apple.com/app/spring-festival-crush-match-3/id1495828131)
- **Email**: Contact through the app settings
- **Website**: [GitHub Repository](https://github.com/banghuazhao/Spring-Festival-Crush)

For business inquiries or collaboration opportunities, please reach out through GitHub or the app.

## 📄 License

This project is licensed under the MIT License - see the [LICENSE.md](LICENSE.md) file for details.

## 🙏 Acknowledgments

- Traditional Chinese music and sound effects
- Spring Festival cultural elements and themes
- The SpriteKit and SwiftUI communities
- All beta testers and contributors

---

© 2019 - 2026 **Spring Festival Crush - Match 3** by Appsbay. All rights reserved.
