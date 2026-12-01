//
// Created by Banghua Zhao on 20/08/2024
// Copyright Apps Bay Limited. All rights reserved.
//

import SwiftUI

struct SelectChineseZodiacView: View {
    @EnvironmentObject var gameModel: GameModel
    @EnvironmentObject var settingModel: SettingModel
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.gameReducedEffects) private var reducedEffects

    @State private var shouldPresentLevel = false
    @State private var presentZodiacUnavailable = false
    @State private var presentZodiacIsLocked = false
    @State private var hasFocusedInitialLandmark = false

    private var unlockAll: Bool { settingModel.unlockAllLevels }
    private var reduceMotion: Bool { systemReduceMotion || reducedEffects }

    /// The last unlocked landmark is the player's current place in the journey.
    private var focusedZodiac: ChineseZodiac {
        gameModel.zodiacRecords
            .filter { $0.isUnlocked || unlockAll }
            .max { $0.zodiacType.rawValue < $1.zodiacType.rawValue }?
            .zodiacType ?? .rat
    }

    /// The chapter to continue: the earliest open one with levels left, else the latest.
    private var journeyRecord: ZodiacRecord? {
        let playable = gameModel.zodiacRecords
            .sorted { $0.zodiacType.rawValue < $1.zodiacType.rawValue }
            .filter { record in
                (record.isUnlocked || unlockAll)
                    && (Zodiac.all.first { $0.zodiacType == record.zodiacType }?.isAvailable ?? false)
            }
        return playable.first { record in record.levelRecords.contains { !$0.isComplete } } ?? playable.last
    }

    /// The landmarks in journey order, paired into the two-column rows the artwork paints,
    /// top row first — the path climbs bottom-to-top, so the first pair (rat, ox) is drawn
    /// last.
    private var rows: [[ZodiacRecord]] {
        let ordered = gameModel.zodiacRecords.sorted { $0.zodiacType.rawValue < $1.zodiacType.rawValue }
        let pairs = stride(from: 0, to: ordered.count, by: 2).map {
            Array(ordered[$0 ..< min($0 + 2, ordered.count)])
        }
        return pairs.reversed()
    }

    /// The scroll anchor for the row holding the current landmark. Rows are the scroll
    /// targets rather than individual landmarks because scrollTo moves both axes at once:
    /// centring a landmark would also centre its column, pushing the other column off screen.
    /// A row spans the map's full width, so centring one leaves the map centred horizontally.
    private var focusedRowAnchor: ChineseZodiac? {
        rows.first { row in row.contains { $0.zodiacType == focusedZodiac } }?
            .first?.zodiacType
    }

    /// Where the painted path puts the landmarks, as fractions of the map: two columns at
    /// 0.30 and 0.70 across. The expanded artwork leaves sky above the last chapter
    /// and a substantially deeper foreground below the Rat/Ox starting row.
    private static let columnInset: CGFloat = 0.10
    private static let firstRowY: CGFloat = 0.24
    private static let lastRowY: CGFloat = 0.69

    /// Preserve the expanded artwork's proportions (836x1881).
    private static let mapAspect: CGFloat = 1881.0 / 836.0

    /// How far past a screen-filling scale the map is drawn. Anything above 1 leaves the map
    /// bigger than the screen on both axes, which is what there is to pan around; higher
    /// values show less of it at once. This is the dial to turn if the balance feels wrong.
    private static let mapZoom: CGFloat = 1.35

    /// Use the actual expanded image aspect, not the old short map. On tall phones
    /// the old aspect enlarged both columns until their buttons touched the edges.
    static func mapSize(for screen: CGSize) -> CGSize {
        let width = max(screen.width * mapZoom, screen.height / mapAspect)
        return CGSize(width: width, height: width * mapAspect)
    }

    var body: some View {
        GeometryReader { geometry in
            // The reader itself stays safe-area aware so it can report the insets; adding
            // them back gives the true screen size the map has to cover before it ignores
            // the safe area and runs full-bleed. Landmarks are placed on the artwork, so a
            // row can pass under the status bar as the map pans — the haze below keeps the
            // clock legible when it does.
            let insets = geometry.safeAreaInsets
            let screen = CGSize(
                width: geometry.size.width + insets.leading + insets.trailing,
                height: geometry.size.height + insets.top + insets.bottom
            )
            // Cover the screen at minimum, then zoom past it, so the map overflows on both
            // axes and can be panned either way. Deriving the height from the width keeps the
            // artwork undistorted.
            let mapSize = Self.mapSize(for: screen)
            let mapWidth = mapSize.width
            let mapHeight = mapSize.height
            let nodeSize = min(max(screen.width * 0.19, 48), 84)
            let rowHeight = nodeSize + 26 // circle plus its name plate

            ZStack {
                // Keep artwork behind the scroll view as well, including while navigation
                // and safe-area changes are being laid out.
                Image("ZodiacFestivalMapExpanded")
                    .resizable()
                    .scaledToFill()
                    .frame(width: screen.width, height: screen.height)
                    .clipped()
                    .accessibilityHidden(true)

                ScrollViewReader { proxy in
                    ScrollView([.horizontal, .vertical]) {
                        ZStack {
                            Image("ZodiacFestivalMapExpanded")
                                .resizable()
                                .scaledToFill()
                                .frame(width: mapWidth, height: mapHeight)
                                .clipped()
                                .accessibilityHidden(true)

                            // Laid out against the map's own size, so each landmark lands on
                            // the spot the artwork paints for it — beside its own carving.
                            // Insets rather than .position: .position expands its result to
                            // fill the map, which would leave scrollTo treating the whole map
                            // as the target and never reaching an individual landmark.
                            VStack(spacing: 0) {
                                ForEach(rows.indices, id: \.self) { index in
                                    HStack(spacing: 0) {
                                        ForEach(rows[index]) { record in
                                            landmark(for: record, size: nodeSize)
                                                .frame(maxWidth: .infinity)
                                        }
                                    }
                                    .frame(height: rowHeight)
                                    .id(rows[index].first?.zodiacType)

                                    if index < rows.count - 1 {
                                        Spacer(minLength: 0)
                                    }
                                }
                            }
                            .padding(.top, mapHeight * Self.firstRowY - rowHeight / 2)
                            .padding(.bottom, mapHeight * (1 - Self.lastRowY) - rowHeight / 2)
                            .padding(.horizontal, mapWidth * Self.columnInset)
                            .frame(width: mapWidth, height: mapHeight)
                        }
                        .frame(width: mapWidth, height: mapHeight)
                        .background(MapScrollBoundary())
                    }
                    .scrollIndicators(.hidden)
                    .defaultScrollAnchor(.bottom)
                    .onAppear {
                        // One runloop later, so the scroll view has its content laid out.
                        DispatchQueue.main.async {
                            guard !hasFocusedInitialLandmark, let focusedRowAnchor else { return }
                            hasFocusedInitialLandmark = true
                            proxy.scrollTo(focusedRowAnchor, anchor: .center)
                        }
                    }
                    .onChange(of: focusedRowAnchor) { _, anchor in
                        guard let anchor else { return }
                        let isMovingBetweenLandmarks = hasFocusedInitialLandmark
                        hasFocusedInitialLandmark = true
                        DispatchQueue.main.async {
                            withAnimation(isMovingBetweenLandmarks && !reduceMotion
                                          ? .spring(response: 0.65, dampingFraction: 0.82) : nil) {
                                proxy.scrollTo(anchor, anchor: .center)
                            }
                        }
                    }
                }
            }
            .overlay(alignment: .top) {
                // Landmarks pass under the status bar as the map scrolls, and a dark label
                // sliding behind the clock makes the time unreadable. A short haze over just
                // the status bar and toolbar keeps both legible without a bar on the map.
                LinearGradient(
                    stops: [
                        .init(color: AppTheme.lacquerDeep.opacity(0.94), location: 0),
                        .init(color: AppTheme.lacquerDeep.opacity(0.78), location: 0.72),
                        .init(color: AppTheme.lacquerDeep.opacity(0), location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: insets.top + 62)
                .allowsHitTesting(false)
            }
            .ignoresSafeArea()
        }
        .overlay(alignment: .bottom) {
            if let journeyRecord {
                JourneyDock(record: journeyRecord) {
                    HapticManager.buttonTap()
                    gameModel.selectZodiac(journeyRecord)
                    shouldPresentLevel = true
                }
                .frame(maxWidth: 520)
                .padding(.horizontal, AppTheme.Space.lg)
                .padding(.bottom, AppTheme.Space.sm)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationDestination(isPresented: $shouldPresentLevel) {
            SelectLevelView()
        }
        .gameNotice(
            isPresented: $presentZodiacUnavailable,
            message: "This landmark is still being built. Coming soon!",
            icon: "hammer.fill",
            tint: .orange
        )
        .gameNotice(
            isPresented: $presentZodiacIsLocked,
            message: "Complete the previous zodiac to unlock this landmark.",
            icon: "lock.fill",
            tint: AppTheme.festivalRed
        )
    }

    private func landmark(for record: ZodiacRecord, size: CGFloat) -> some View {
        let zodiac = Zodiac.all.first { $0.zodiacType == record.zodiacType }
        let unlocked = record.isUnlocked || unlockAll

        return ZodiacMapNode(
            zodiac: record.zodiacType,
            isUnlocked: unlocked,
            isAvailable: zodiac?.isAvailable ?? false,
            isCurrent: record.zodiacType == focusedZodiac,
            size: size
        ) {
            if !unlocked {
                HapticManager.locked()
                presentZodiacIsLocked = true
            } else if let zodiac, zodiac.isAvailable {
                HapticManager.buttonTap()
                gameModel.selectZodiac(record)
                shouldPresentLevel = true
            } else {
                HapticManager.unavailable()
                presentZodiacUnavailable = true
            }
        }
    }
}

/// One tap from the map back into the current chapter.
private struct JourneyDock: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let record: ZodiacRecord
    let action: () -> Void

    private var theme: ZodiacChapterTheme { ZodiacChapterTheme(zodiac: record.zodiacType) }
    private var total: Int { record.levelRecords.count }
    private var cleared: Int { record.levelRecords.filter(\.isComplete).count }

    var body: some View {
        Button(action: action) {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppTheme.Space.sm))
                : AnyLayout(HStackLayout(spacing: AppTheme.Space.md))
            layout {
                chapterSummary
                    .frame(maxWidth: .infinity, alignment: .leading)

                continueMedallion
            }
            .padding(10)
            .background(AppTheme.lacquerGradient, in: .rect(cornerRadius: AppTheme.Radius.xl, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.Radius.xl, style: .continuous)
                    .strokeBorder(AppTheme.goldGradient, lineWidth: 1.5)
            )
            .shadow(color: .black.opacity(0.36), radius: 12, y: 6)
            .contentShape(.rect(cornerRadius: AppTheme.Radius.xl))
        }
        .buttonStyle(.gameCard)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(Text("Continue to \(theme.name)"))
        .accessibilityValue(total > 0 ? Text("\(cleared) of \(total) levels complete") : Text(verbatim: ""))
        .accessibilityIdentifier("map-continue-chapter")
    }

    @ViewBuilder
    private var continueMedallion: some View {
        if dynamicTypeSize.isAccessibilitySize {
            Label("Continue", systemImage: "arrow.forward")
                .font(.system(.headline, design: .rounded, weight: .heavy))
                .foregroundStyle(AppTheme.ink)
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.horizontal, AppTheme.Space.sm)
                .padding(.vertical, AppTheme.Space.xs)
                .background(AppTheme.goldGradient, in: Capsule())
                .overlay(Capsule().strokeBorder(AppTheme.creamHighlight.opacity(0.7), lineWidth: 1))
        } else {
            Image(systemName: "arrow.forward")
                .font(.system(size: 17, weight: .black))
                .foregroundStyle(AppTheme.ink)
                .frame(width: 44, height: 44)
                .background(AppTheme.goldGradient, in: Circle())
                .overlay(Circle().strokeBorder(AppTheme.creamHighlight.opacity(0.75), lineWidth: 1))
                .background(Circle().fill(AppTheme.festivalGoldDark).offset(y: 3))
                .shadow(color: AppTheme.lacquerDeep.opacity(0.64), radius: 4, y: 3)
        }
    }

    private var chapterSummary: some View {
        HStack(spacing: AppTheme.Space.md) {
            ZodiacJourneyPortrait(zodiac: record.zodiacType, size: 34)
                .frame(width: 48, height: 48)
                .background(AppTheme.creamHighlight.gradient, in: Circle())
                .overlay(Circle().strokeBorder(AppTheme.goldGradient, lineWidth: 2.5))

            VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                Text("CHAPTER \(String(format: "%02d", record.zodiacType.rawValue + 1)) · \(theme.chineseName)")
                    .font(.caption2.weight(.black))
                    .tracking(0.7)
                    .foregroundStyle(AppTheme.festivalGold)
                Text(theme.name)
                    .font(.system(.headline, design: .rounded, weight: .black))
                    .foregroundStyle(AppTheme.creamHighlight)
                    .fixedSize(horizontal: false, vertical: true)
                if total > 0 {
                    HStack(spacing: AppTheme.Space.sm) {
                        GeometryReader { geometry in
                            Capsule()
                                .fill(AppTheme.creamHighlight.opacity(0.24))
                                .overlay(alignment: .leading) {
                                    Capsule()
                                        .fill(AppTheme.goldGradient)
                                        .frame(width: geometry.size.width * CGFloat(cleared) / CGFloat(total))
                                }
                        }
                        .frame(height: 5)

                        Text(verbatim: "\(cleared)/\(total)")
                            .font(.system(.caption, design: .rounded, weight: .heavy).monospacedDigit())
                            .foregroundStyle(AppTheme.creamHighlight)
                            .fixedSize()
                    }
                }
            }
        }
    }
}

private struct ZodiacMapNode: View {
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.gameReducedEffects) private var reducedEffects
    @State private var focusLanded = false

    let zodiac: ChineseZodiac
    let isUnlocked: Bool
    let isAvailable: Bool
    let isCurrent: Bool
    let size: CGFloat
    let action: () -> Void

    private var reduceMotion: Bool { systemReduceMotion || reducedEffects }

    private var face: LinearGradient {
        LinearGradient(
            colors: isUnlocked
                ? [AppTheme.creamHighlight, AppTheme.festivalGold]
                : [Color(white: 0.42), Color(white: 0.14)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: -3) {
                ZStack {
                    Circle()
                        .fill(face)
                        .frame(width: size, height: size)
                        .overlay(Circle().strokeBorder(AppTheme.creamHighlight.opacity(0.9), lineWidth: 3))
                        .overlay(Circle().strokeBorder(AppTheme.festivalGoldDark.opacity(isUnlocked ? 1 : 0.78), lineWidth: 2).padding(5))
                        .shadow(color: .black.opacity(0.42), radius: 7, y: 5)
                        .background {
                            if isCurrent { focusHalo }
                        }

                    ZodiacJourneyPortrait(zodiac: zodiac, size: size * 0.68)
                        .saturation(isUnlocked ? 1 : 0.2)
                        .opacity(isUnlocked ? 1 : 0.7)

                    if !isUnlocked {
                        Image(systemName: "lock.fill")
                            .font(.system(size: size * 0.25, weight: .black))
                            .foregroundStyle(.white)
                            .padding(6)
                            .background(Circle().fill(Color.black.opacity(0.85)))
                            .offset(x: size * 0.34, y: size * 0.32)
                    } else if !isAvailable {
                        Image(systemName: "hammer.fill")
                            .font(.system(size: size * 0.2, weight: .black))
                            .foregroundStyle(.white)
                            .padding(6)
                            .background(Circle().fill(Color.orange))
                            .offset(x: size * 0.34, y: size * 0.32)
                    }
                }

                Text(zodiac.localizedName.localizedUppercase)
                    .font(.system(size: max(10, size * 0.17), weight: .black, design: .rounded))
                    .foregroundStyle(isUnlocked ? AppTheme.ink : .white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(isUnlocked ? AppTheme.cream : Color.black.opacity(0.84))
                            .overlay(Capsule().strokeBorder(AppTheme.cream.opacity(0.55), lineWidth: 1))
                    )
                    .shadow(color: .black.opacity(0.25), radius: 3, y: 2)
            }
        }
        .buttonStyle(.gameNode)
        .accessibilityLabel(Text("\(zodiac.localizedName) zodiac landmark"))
        .accessibilityValue(!isUnlocked ? Text("Locked") : (isAvailable ? Text("Unlocked") : Text("Coming soon")))
        .accessibilityHint(isUnlocked ? Text(verbatim: "") : Text("Complete the previous zodiac to unlock this landmark."))
        .onChange(of: isCurrent, initial: true) { _, focused in
            withAnimation(focused && !reduceMotion ? .spring(response: 0.36, dampingFraction: 0.68) : nil) {
                focusLanded = focused
            }
        }
    }

    private var focusHalo: some View {
        Circle()
            .strokeBorder(AppTheme.festivalGold, lineWidth: 3)
            .frame(width: size + 10, height: size + 10)
            .shadow(color: AppTheme.festivalGold.opacity(0.8), radius: 7)
            .scaleEffect(focusLanded || reduceMotion ? 1 : 0.8)
            .opacity(focusLanded || reduceMotion ? 1 : 0.35)
    }
}

struct ZodiacJourneyPortrait: View {
    let zodiac: ChineseZodiac
    let size: CGFloat

    var body: some View {
        Group {
            if let assetName = Zodiac.all.first(where: { $0.zodiacType == zodiac })?.tileAssetName,
               let artwork = UIImage(named: assetName) {
                Image(uiImage: artwork)
                    .resizable()
                    .scaledToFit()
            } else {
                Text(verbatim: zodiac.emoji)
                    .font(.system(size: size * 0.78))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
