import SwiftUI

struct LevelBriefingView: View {
    @AppStorage(TimedLevelTimerMode.preferenceKey) private var timerModeRawValue = TimedLevelTimerMode.standard.rawValue
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var goalMedallionSize: CGFloat = 36
    let level: Level
    let levelNumber: Int
    let zodiac: Zodiac
    let theme: ZodiacChapterTheme
    let savedBestStars: Int?
    private let scoutingLayout: BoardScoutingLayout?

    init(level: Level, levelNumber: Int, zodiac: Zodiac, theme: ZodiacChapterTheme, savedBestStars: Int?) {
        self.level = level
        self.levelNumber = levelNumber
        self.zodiac = zodiac
        self.theme = theme
        self.savedBestStars = savedBestStars
        scoutingLayout = LevelData.loadFrom(file: "\(zodiac.zodiacType.name)_Level_\(levelNumber)")
            .flatMap { BoardScoutingLayout(data: $0) }
    }

    private var ref: LevelRef { LevelRef(zodiac: zodiac.zodiacType, number: levelNumber) }
    private var bestScore: Int { BestScoreStore.best(for: zodiac.zodiacType, level: levelNumber) }
    private var timerMode: TimedLevelTimerMode { TimedLevelTimerMode(rawValue: timerModeRawValue) ?? .standard }
    private var usesStackedLayout: Bool { dynamicTypeSize >= .xxLarge }

    /// Only the rules this level teaches: each is shown on the first level or two where it
    /// appears, then left to the rule handbook. A guardian's rules have their own card.
    private var lessons: [GameRule] {
        RuleCurriculum.shared.lessons(for: ref).filter { $0.guardian == nil }
    }

    private var targets: [LevelTargetData] {
        level.levelGoal.levelTarget.getLevelTargetDatas(gameZodiac: zodiac).filter { $0.targetNum > 0 }
    }

    var body: some View {
        VStack(spacing: AppTheme.Space.md) {
            missionCard

            if let boss = level.boss {
                BossRulesView(kind: boss.configuration.kind)
            }
            if !lessons.isEmpty {
                RuleLessonsView(rules: lessons) { RuleCurriculum.shared.introduces($0, at: ref) }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var missionCard: some View {
        let frame = RoundedRectangle(cornerRadius: AppTheme.Radius.lg)
        return VStack(spacing: 0) {
            summaryRow
                .padding(.horizontal, AppTheme.Space.md)
                .padding(.vertical, AppTheme.Space.sm)
                .background(AppTheme.cream)

            Rectangle()
                .fill(AppTheme.hairline)
                .frame(height: 1)
                .accessibilityHidden(true)

            scoutingAndObjectives
                .padding(AppTheme.Space.md)

            if !level.fortuneBowls.isEmpty {
                Divider().overlay(AppTheme.hairline)
                fortuneBowlRecipes
                    .padding(AppTheme.Space.md)
            }
        }
        .background(AppTheme.paper, in: frame)
        .clipShape(frame)
        .overlay(frame.strokeBorder(AppTheme.festivalGoldDark.opacity(0.52), lineWidth: 1))
        .background(frame.fill(theme.accent.opacity(0.24)).offset(y: 3))
        .padding(.bottom, 3)
    }

    private var summaryRow: some View {
        HStack(alignment: .center, spacing: AppTheme.Space.sm) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: AppTheme.Space.sm) {
                    challenge
                    Spacer(minLength: AppTheme.Space.sm)
                    limits
                }
                VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                    challenge
                    limits
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HelpTipButton(size: 20, tint: theme.accent) { legend }
                .accessibilityIdentifier("level-briefing-help")
        }
    }

    @ViewBuilder
    private var challenge: some View {
        if let boss = level.boss {
            let kind = boss.configuration.kind
            HStack(spacing: 6) {
                kind.portrait(size: 22)
                Text(kind.title.replacingOccurrences(of: kind.avatar, with: "")
                    .trimmingCharacters(in: .whitespaces))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(.subheadline.weight(.heavy))
            .foregroundStyle(AppTheme.ink)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text("ZODIAC BOSS") + Text(verbatim: ", ") + Text(kind.title))
        } else {
            DifficultyLanterns(difficulty: level.difficulty, tint: theme.accent)
                .accessibilityLabel(Text("CHALLENGE \(level.difficulty) / 5"))
        }
    }

    private var limits: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: AppTheme.Space.xs) { limitPills }
            VStack(alignment: .leading, spacing: AppTheme.Space.xs) { limitPills }
        }
    }

    @ViewBuilder
    private var limitPills: some View {
        if level.hasSnow {
            Label("瑞雪兆丰年", systemImage: "snowflake")
                .font(.caption.weight(.heavy))
                .foregroundStyle(theme.accent)
        }
        GameStatPill(systemImage: "arrow.left.arrow.right", value: String(localized: "\(level.maximumMoves) moves"), tint: theme.accent)
            .accessibilityLabel(Text("\(level.maximumMoves) moves"))
        if level.timeLimit != nil {
            if let seconds = timerMode.seconds(for: level.timeLimit) {
                GameStatPill(systemImage: "timer", value: String(localized: "\(seconds)s"), tint: theme.accent)
                    .accessibilityLabel(Text("\(seconds) seconds"))
            } else {
                GameStatPill(systemImage: "timer", value: timerMode.title, tint: theme.accent)
                    .accessibilityLabel(Text("Untimed"))
            }
        }
    }

    @ViewBuilder
    private var scoutingAndObjectives: some View {
        if let scoutingLayout {
            if usesStackedLayout {
                VStack(spacing: AppTheme.Space.lg) {
                    objectivePanel
                    BoardScoutingView(layout: scoutingLayout)
                }
            } else {
                HStack(alignment: .top, spacing: AppTheme.Space.lg) {
                    BoardScoutingView(layout: scoutingLayout, isCompact: true)
                        .frame(maxWidth: .infinity)
                    objectivePanel
                        .frame(maxWidth: .infinity)
                        .accessibilitySortPriority(1)
                }
            }
        } else {
            objectivePanel
        }
    }

    private var objectivePanel: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            if !targets.isEmpty || level.boss != nil {
                objectives
                Divider().overlay(AppTheme.hairline)
            }
            scoring
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    private var objectives: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            Label { GameSectionLabel("GOALS") } icon: {
                Image(systemName: "target")
                    .font(.caption.weight(.black))
                    .foregroundStyle(theme.accent)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(level.boss == nil ? Text("COMPLETE EVERY GOAL") : Text("Defeat the guardian AND complete every goal."))
            .accessibilityAddTraits(.isHeader)

            if let boss = level.boss {
                goalRow(count: boss.configuration.health, label: Text("Boss health")) {
                    boss.configuration.kind.portrait(size: goalMedallionSize * 2 / 3)
                }
            }
            ForEach(targets) { target in
                goalRow(count: target.targetNum, label: Text(verbatim: goalName(target.imageName))) {
                    target.image.resizable().scaledToFit()
                }
            }
        }
    }

    private var fortuneBowlRecipes: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.sm) {
            GameSectionLabel("Fortune Bowls")
                .accessibilityAddTraits(.isHeader)
            ForEach(level.fortuneBowls.indices, id: \.self) { index in
                FortuneBowlRecipeRow(bowl: FortuneBowlStatus(
                    number: index + 1,
                    total: level.fortuneBowls.count,
                    ingredients: level.fortuneBowls[index].ingredients,
                    zodiac: zodiac.zodiacType
                ))
                .padding(AppTheme.Space.sm)
                .background(AppTheme.cream, in: .rect(cornerRadius: AppTheme.Radius.sm))
            }
        }
        .foregroundStyle(AppTheme.ink)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("fortune-bowl-recipes")
    }

    private func goalRow<Art: View>(count: Int, label: Text, @ViewBuilder art: () -> Art) -> some View {
        HStack(spacing: AppTheme.Space.sm) {
            art()
                .padding(goalMedallionSize / 6)
                .frame(width: goalMedallionSize, height: goalMedallionSize)
                .background(AppTheme.goldGradient, in: .circle)
                .overlay(Circle().strokeBorder(AppTheme.festivalGoldDark.opacity(0.55), lineWidth: 1))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                Text(count, format: .number)
                    .font(.system(.headline, design: .rounded, weight: .black))
                    .monospacedDigit()
                label
                    .font(.caption.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
                .layoutPriority(1)
        }
        .foregroundStyle(AppTheme.ink)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(Text(count, format: .number))
    }

    private var scoring: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
            Label { GameSectionLabel("Star targets") } icon: {
                Image(systemName: "star")
                    .font(.caption2.weight(.heavy))
                    .foregroundStyle(AppTheme.ink.opacity(0.62))
            }
            .accessibilityAddTraits(.isHeader)

            starTargets

            if let savedBestStars {
                bestRow(savedBestStars)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var starTargets: some View {
        VStack(spacing: AppTheme.Space.xs) {
            starRow(count: 1) { Text("Finish the level") }
            starRow(count: 2) { Text(verbatim: level.levelGoal.secondStarScore.formatted()) }
            starRow(count: 3) { Text(verbatim: level.levelGoal.thirdStarScore.formatted()) }
        }
        .font(.system(.caption, design: .rounded, weight: .heavy).monospacedDigit())
        .foregroundStyle(AppTheme.ink)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            Text("Complete the level to earn 1 star.") + Text(verbatim: " ")
                + Text("2 stars: \(level.levelGoal.secondStarScore.formatted()) points") + Text(verbatim: " ")
                + Text("3 stars: \(level.levelGoal.thirdStarScore.formatted()) points")
        )
    }

    private func starRow<Value: View>(count: Int, @ViewBuilder value: () -> Value) -> some View {
        HStack(spacing: 1) {
            ForEach(0..<count, id: \.self) { _ in
                Image(systemName: "star.fill")
                    .font(.system(size: 10, weight: .black))
                    .foregroundStyle(AppTheme.festivalGoldDark)
            }
            Spacer(minLength: AppTheme.Space.xs)
            value()
        }
    }

    private func bestRow(_ stars: Int) -> some View {
        HStack(spacing: 2) {
            ForEach(0..<3, id: \.self) { index in
                Image(systemName: index < stars ? "star.fill" : "star")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(theme.accent)
            }
            if bestScore > 0 {
                Spacer(minLength: AppTheme.Space.xs)
                Image(systemName: "trophy.fill")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.festivalGoldDark)
                Text(verbatim: bestScore.formatted())
                    .font(.system(.caption, design: .rounded, weight: .heavy).monospacedDigit())
                    .foregroundStyle(AppTheme.ink.opacity(0.8))
            }
        }
        .padding(.top, 5)
        .overlay(alignment: .top) { Rectangle().fill(AppTheme.hairline).frame(height: 0.75) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Saved best: \(stars) of 3 stars"))
        .accessibilityValue(bestScore > 0 ? Text("Best score: \(bestScore)") : Text(verbatim: ""))
        .accessibilityIdentifier("level-briefing-best-stars")
    }

    /// The words behind every picture on this card, each next to the icon it explains.
    @ViewBuilder
    private var legend: some View {
        if let boss = level.boss {
            HelpTipRow(Text(boss.configuration.kind.instructions)) {
                boss.configuration.kind.portrait(size: 24)
            }
        } else {
            HelpTipRow(Text("CHALLENGE \(level.difficulty) / 5"), systemImage: "flame.fill", tint: theme.accent)
        }
        ForEach(lessons) { rule in
            HelpTipRow(Text(rule.detail), systemImage: "lightbulb.fill", tint: theme.accent)
        }
        HelpTipRow(Text("\(level.maximumMoves) moves"), systemImage: "arrow.left.arrow.right", tint: theme.accent)
        if level.timeLimit != nil {
            if let seconds = timerMode.seconds(for: level.timeLimit) {
                HelpTipRow(Text("\(seconds) seconds"), systemImage: "timer", tint: theme.accent)
            } else {
                HelpTipRow(Text("Untimed"), systemImage: "timer", tint: theme.accent)
            }
            if timerMode == .extraTime {
                HelpTipRow(Text("Extra time: double the usual limit."), systemImage: "timer", tint: theme.accent)
            }
        }
        HelpTipRow(level.boss == nil ? Text("Complete every goal before you run out of moves.")
                                     : Text("Defeat the guardian AND complete every goal."),
                   systemImage: "target", tint: theme.accent)
        HelpTipRow(Text("Complete the level to earn 1 star."), systemImage: "star.fill", tint: theme.accent)
        if scoutingLayout != nil {
            HelpTipRow(Text("Layout only. Plain spaces receive random tiles when you play."),
                       systemImage: "map", tint: theme.accent)
        }
    }

    private func goalName(_ imageName: String) -> String {
        switch imageName {
        case "firecracker": String(localized: "firecrackers")
        case "redPocket": String(localized: "red envelopes")
        case "dumpling": String(localized: "dumplings")
        case "bowl": String(localized: "bowls")
        case "lantern": String(localized: "lanterns")
        case "zodiac": String(localized: "\(zodiac.zodiacType.localizedName) tiles")
        case "lock": String(localized: "locks")
        case "jelly": String(localized: "moon blossoms")
        case "meadow": String(localized: "meadow flowers")
        case "morningBells": String(localized: "morning bells")
        case "fortunePaths": String(localized: "fortune paths")
        case "fortuneBowls": String(localized: "fortune bowls")
        case "ingredient": String(localized: "gifts to deliver")
        case "stationDelivery": String(localized: "gifts for matching stations")
        case "peachDelivery": String(localized: "peaches to deliver")
        case "lightningCombos": String(localized: "Lightning activations")
        case "fiveCombos": String(localized: "Lucky Five activations")
        case "enhancedCombos": String(localized: "Blast Tile activations")
        default: imageName
        }
    }
}
