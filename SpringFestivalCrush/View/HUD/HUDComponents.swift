import SwiftUI

// MARK: - Banner

/// A single in-flight HUD hint. Callers pick exactly one to show at a time (see GameView) —
/// this type doesn't queue multiple banners, it just standardizes how one is drawn.
struct HUDBanner: Identifiable, Equatable {
    let id: String
    let text: String
    let icon: String?
    static func == (lhs: HUDBanner, rhs: HUDBanner) -> Bool { lhs.id == rhs.id }
}

/// Drawn as an ordinary element directly beneath the HUD card rather than positioned with a
/// measured offset — a measured offset silently collapsed to ~0 whenever the preference was
/// reduced against a non-contributing sibling, dropping the banner on top of the HUD.
struct HUDBannerView: View {
    let banner: HUDBanner
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.gameReducedEffects) private var reducedEffects
    @ScaledMetric(relativeTo: .subheadline) private var textSize = 13

    var body: some View {
        HStack(spacing: 6) {
            if let icon = banner.icon {
                Image(systemName: icon)
                    .foregroundStyle(AppTheme.festivalGold)
                    .accessibilityHidden(true)
            }
            Text(banner.text)
                .multilineTextAlignment(.center)
        }
        .font(.system(size: textSize, weight: .bold, design: .rounded))
        .foregroundStyle(AppTheme.creamHighlight)
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.vertical, AppTheme.Space.sm)
        .background {
            Capsule().fill(AppTheme.lacquerDeep)
                .overlay(AppTheme.shineOverlay(cornerShape: Capsule()).opacity(0.45))
                .overlay(Capsule().strokeBorder(AppTheme.hairline))
        }
        .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
        .padding(.horizontal, AppTheme.Space.lg)
        .transition(systemReduceMotion || reducedEffects ? .opacity : .opacity.combined(with: .move(edge: .top)))
        .allowsHitTesting(false)
    }
}

struct HUDButtonPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.gameReducedEffects) private var reducedEffects

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let reduceMotion = systemReduceMotion || reducedEffects
        return configuration.label
            .scaleEffect(pressed && !reduceMotion ? 0.92 : 1)
            .offset(y: pressed && !reduceMotion ? 2 : 0)
            .brightness(pressed ? -0.09 : 0)
            .contentShape(Rectangle())
            .animation(reduceMotion ? nil : .spring(response: 0.20, dampingFraction: 0.66), value: pressed)
    }
}

// MARK: - Booster tray

struct BoosterItem: Identifiable {
    let tool: GameTool
    let count: Int
    let isActive: Bool
    let isUnlimited: Bool
    let action: () -> Void
    let onRefill: () -> Void

    var id: String { tool.id }
}

struct BoosterTrayView: View {
    let boosters: [BoosterItem]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.gameReducedEffects) private var reducedEffects

    private var usesExpandedLayout: Bool { dynamicTypeSize >= .xxLarge }
    private var reduceMotion: Bool { systemReduceMotion || reducedEffects }

    var body: some View {
        let layout = usesExpandedLayout
            ? AnyLayout(VStackLayout(spacing: AppTheme.Space.xs))
            : AnyLayout(HStackLayout(spacing: 6))
        layout {
            ForEach(boosters) { booster in
                HStack(spacing: 0) {
                    toolButton(for: booster)
                    if !booster.isUnlimited {
                        refillButton(for: booster)
                    }
                }
                .foregroundStyle(AppTheme.creamHighlight)
                .background {
                    let face = RoundedRectangle(cornerRadius: AppTheme.Radius.lg, style: .continuous)
                    face.fill(booster.isActive ? AppTheme.dangerGradient : AppTheme.lacquerGradient)
                        .overlay(AppTheme.shineOverlay(cornerShape: face).opacity(0.46))
                        .overlay(face.strokeBorder(AppTheme.goldGradient.opacity(booster.isActive ? 1 : 0.48),
                                                   lineWidth: booster.isActive ? 2 : 1))
                        .shadow(color: AppTheme.lacquerDeep.opacity(0.55), radius: 1, y: 2)
                }
            }
        }
    }

    private func toolButton(for booster: BoosterItem) -> some View {
        Button {
            HapticManager.buttonTap()
            booster.action()
        } label: {
            Group {
                if usesExpandedLayout {
                    HStack(spacing: AppTheme.Space.sm) {
                        artwork(for: booster)
                        Text(booster.tool.title)
                            .font(.headline.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        chargeCount(for: booster)
                    }
                    .padding(.horizontal, AppTheme.Space.sm)
                } else {
                    HStack(spacing: 5) {
                        artwork(for: booster)
                        chargeCount(for: booster)
                    }
                    .padding(.leading, 6)
                    .padding(.trailing, booster.isUnlimited ? 8 : 0)
                }
            }
            .padding(.vertical, usesExpandedLayout ? AppTheme.Space.xs : 0)
            .frame(minWidth: 44, maxWidth: usesExpandedLayout ? .infinity : nil, minHeight: 46)
            .contentShape(Rectangle())
        }
        .buttonStyle(HUDButtonPressStyle())
        .accessibilityLabel(Text(booster.tool.title))
        .accessibilityValue(booster.isUnlimited ? Text("Unlimited") : Text("\(booster.count) remaining"))
        .accessibilityAddTraits(booster.isActive ? .isSelected : [])
        .accessibilityHint(booster.isUnlimited ? Text("Use without spending a move")
            : (booster.count == 0 ? Text("Open ad refill") : Text("Use one charge without spending a move")))
    }

    private func refillButton(for booster: BoosterItem) -> some View {
        Button {
            HapticManager.buttonTap()
            booster.onRefill()
        } label: {
            Image(systemName: "plus")
                .font(.system(.caption2, design: .rounded, weight: .black))
                .foregroundStyle(AppTheme.ink)
                .frame(minWidth: 18, minHeight: 18)
                .background {
                    Circle().fill(AppTheme.goldGradient)
                        .overlay(Circle().strokeBorder(AppTheme.creamHighlight.opacity(0.55), lineWidth: 0.75))
                        .shadow(color: AppTheme.lacquerDeep.opacity(0.72), radius: 1.5, y: 1.5)
                }
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(HUDButtonPressStyle())
        .accessibilityLabel(Text("Add \(booster.tool.title)"))
        .accessibilityHint("Watch an optional ad for one charge")
    }

    private func artwork(for booster: BoosterItem) -> some View {
        Image(booster.tool.imageName)
            .resizable()
            .scaledToFit()
            .frame(width: 30, height: 30)
            .overlay(alignment: .topLeading) {
                if booster.isActive {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(AppTheme.festivalGold)
                        .background(AppTheme.lacquerDeep, in: Circle())
                        .offset(x: -3, y: -2)
                }
            }
            .phaseAnimator([false, true, false], trigger: booster.isActive) { content, emphasized in
                content.scaleEffect(emphasized && !reduceMotion ? 1.12 : 1)
            } animation: { emphasized in
                guard !reduceMotion else { return nil }
                return emphasized ? .easeOut(duration: 0.08) : .spring(response: 0.22, dampingFraction: 0.60)
            }
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private func chargeCount(for booster: BoosterItem) -> some View {
        if booster.isUnlimited {
            Image(systemName: "infinity")
                .font(.system(.subheadline, design: .rounded, weight: .black))
                .foregroundStyle(AppTheme.festivalGold)
        } else {
            Text("\(booster.count)")
                .font(.system(.subheadline, design: .rounded, weight: .heavy))
                .monospacedDigit()
                .contentTransition(.numericText())
                .animation(reduceMotion ? nil : .easeOut(duration: 0.20), value: booster.count)
        }
    }
}
