import SwiftUI

/// Chapter identity and progress in a single compact block, so levels start high on screen.
struct ZodiacChapterHeader: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let theme: ZodiacChapterTheme
    let completed: Int
    let total: Int
    let stars: Int

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Space.md) {
            chapterPlaque

            if total > 0 {
                Group {
                    if dynamicTypeSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: AppTheme.Space.xs) {
                            clearedStat
                            starStat
                            progressBar
                        }
                    } else {
                        HStack(spacing: AppTheme.Space.md) {
                            clearedStat
                            progressBar
                            starStat
                        }
                    }
                }
                .font(.system(.caption, design: .rounded, weight: .heavy))
                .foregroundStyle(theme.accent)
            }
        }
    }

    private var chapterPlaque: some View {
        let frame = RoundedRectangle(cornerRadius: AppTheme.Radius.md)
        return HStack(spacing: AppTheme.Space.md) {
            ZodiacJourneyPortrait(zodiac: theme.zodiac, size: 42)
                .frame(width: 55, height: 55)
                .background(AppTheme.creamHighlight.gradient, in: Circle())
                .overlay(Circle().strokeBorder(AppTheme.goldGradient, lineWidth: 2.5))
                .shadow(color: AppTheme.lacquerDeep.opacity(0.72), radius: 4, y: 3)

            VStack(alignment: .leading, spacing: AppTheme.Space.xxs) {
                Text("CHAPTER \(String(format: "%02d", theme.zodiac.rawValue + 1)) · \(theme.chineseName)")
                    .font(.caption2.weight(.black))
                    .tracking(0.7)
                    .foregroundStyle(AppTheme.festivalGold)
                Text(theme.name)
                    .font(.system(.title3, design: .rounded, weight: .black))
                    .foregroundStyle(AppTheme.creamHighlight)
                    .accessibilityAddTraits(.isHeader)
                Text(theme.detail)
                    .font(.caption)
                    .foregroundStyle(AppTheme.cream)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(10)
        .background {
            GeometryReader { geometry in
                ZStack(alignment: .trailing) {
                    AppTheme.lacquerGradient
                    if let asset = Zodiac.all.first(where: { $0.zodiacType == theme.zodiac })?.gameBackground {
                        Image(asset)
                            .resizable()
                            .scaledToFill()
                            .frame(width: geometry.size.width * 0.47, height: geometry.size.height, alignment: .bottom)
                            .clipped()
                        LinearGradient(
                            stops: [
                                .init(color: AppTheme.lacquer, location: 0.47),
                                .init(color: AppTheme.lacquer.opacity(0.87), location: 0.71),
                                .init(color: AppTheme.lacquerDeep.opacity(0.4), location: 1)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    }
                }
            }
            .accessibilityHidden(true)
        }
        .clipShape(frame)
        .overlay(frame.strokeBorder(AppTheme.goldGradient, lineWidth: 1.5))
        .shadow(color: AppTheme.lacquerDeep.opacity(0.24), radius: 4, y: 3)
    }

    private var clearedStat: some View {
        Label {
            if dynamicTypeSize.isAccessibilitySize {
                Text("\(completed)/\(total) cleared").monospacedDigit()
            } else {
                Text(verbatim: "\(completed)/\(total)").monospacedDigit()
            }
        } icon: {
            Image(systemName: completed == total ? "checkmark.seal.fill" : "flag.fill")
                .foregroundStyle(theme.accent)
        }
        .labelStyle(ChapterProgressLabelStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(completed)/\(total) cleared"))
    }

    private var starStat: some View {
        Label {
            if dynamicTypeSize.isAccessibilitySize {
                Text("\(stars)/\(total * 3) stars").monospacedDigit()
            } else {
                Text(verbatim: "\(stars)/\(total * 3)").monospacedDigit()
            }
        } icon: {
            Image(systemName: "star.fill").foregroundStyle(AppTheme.festivalGoldDark)
        }
        .labelStyle(ChapterProgressLabelStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(stars)/\(total * 3) stars"))
    }

    private var progressBar: some View {
        GeometryReader { geometry in
            Capsule()
                .fill(AppTheme.ink.opacity(0.15))
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(AppTheme.goldGradient)
                        .frame(width: geometry.size.width * CGFloat(completed) / CGFloat(total))
                }
        }
        .frame(height: 5)
        .accessibilityHidden(true)
    }
}

private struct ChapterProgressLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: AppTheme.Space.xs) {
            configuration.icon
            configuration.title
        }
    }
}
