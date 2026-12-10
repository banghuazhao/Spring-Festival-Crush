import SwiftUI

struct BossEncounterView: View {
    let encounter: BossEncounter
    /// The latest guardian reaction; a new id replays the matching animation.
    var event: BossEvent?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.gameReducedEffects) private var reducedEffects
    private var reduceMotion: Bool { systemReduceMotion || reducedEffects }

    @State private var bob = false
    @State private var hurt = false
    @State private var windUp = false
    @State private var lunge = false
    @State private var damagePop: (id: UUID, amount: Int)?
    @State private var taunt: String?
    @State private var ghostFraction: CGFloat = 1

    private var kind: BossConfiguration.Kind { encounter.configuration.kind }
    private var guardianName: String {
        kind.title.replacing(kind.avatar, with: "").trimmingCharacters(in: .whitespaces)
    }
    private var isDefeated: Bool { encounter.health <= 0 }
    private var usesPersistentCue: Bool { [.horse, .goat, .monkey, .rooster, .dog, .pig].contains(kind) }
    private var fraction: CGFloat {
        CGFloat(encounter.health) / CGFloat(max(1, encounter.configuration.health))
    }

    var body: some View {
        HStack(spacing: 8) {
            avatar

            VStack(alignment: .leading, spacing: 4) {
                let layout = dynamicTypeSize >= .xxLarge
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                    : AnyLayout(HStackLayout())
                layout {
                    Text(guardianName)
                        .font(.subheadline.bold())
                    if dynamicTypeSize < .xxLarge { Spacer(minLength: 4) }
                    Text("\(encounter.health) / \(encounter.configuration.health)")
                        .font(.caption.monospacedDigit().bold())
                        .contentTransition(.numericText())
                }
                healthBar
                if kind == .pig, !isDefeated {
                    pigMenu
                } else if usesPersistentCue {
                    checkpointCue
                } else if let taunt {
                    Text(taunt)
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(AppTheme.ink)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(AppTheme.creamHighlight, in: Capsule())
                        .transition(.scale(scale: 0.6, anchor: .leading).combined(with: .opacity))
                        .accessibilityHidden(true)
                } else if dynamicTypeSize >= .xxLarge {
                    Text(encounter.cue)
                        .font(.caption.weight(.heavy))
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    cue
                }
            }
        }
        .foregroundStyle(.white)
        .padding(8)
        .background(.black.opacity(0.22), in: .rect(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(windUp ? Color.orange : .clear, lineWidth: 2)
        )
        .accessibilityElement(children: kind == .pig ? .contain : .combine)
        .onAppear {
            ghostFraction = fraction
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { bob = true }
        }
        .onChange(of: event?.id) { _, _ in
            if let event { react(to: event.kind) }
        }
        .onChange(of: encounter.health) { _, _ in
            // The pale "ghost" bar trails the real one so each hit reads as a chunk lost.
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.45).delay(0.35)) {
                ghostFraction = fraction
            }
        }
    }

    private var pigMenu: some View {
        let open = encounter.isFeastShieldOpen
        let moves = encounter.movesUntilAttack
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 5) {
                        Text("Current menu")
                        menuTiles
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Current menu")
                        menuTiles
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Current menu")
                .accessibilityValue(Text(encounter.feastMenuDescription))
                .accessibilityIdentifier("fortune-pig-menu")
                Spacer(minLength: 0)
                HelpTipButton(size: 15, tint: .black.opacity(0.45)) {
                    HelpTipRow(Text(kind.instructions))
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: AppTheme.Space.sm) {
                    menuShield(open: open)
                    Text("Next menu in \(moves) moves")
                }
                .fixedSize(horizontal: true, vertical: false)
                VStack(alignment: .leading, spacing: 4) {
                    menuShield(open: open)
                    Text("Next menu in \(moves) moves")
                }
            }
        }
        .font(.caption.weight(.heavy))
    }

    private var menuTiles: some View {
        HStack(spacing: 4) {
            ForEach(encounter.activeFeastMenu, id: \.self) { type in
                if type != encounter.activeFeastMenu.first { Image(systemName: "plus").font(.caption2.bold()) }
                let asset = type == .zodiac ? kind.zodiac.tileAssetName ?? type.spriteName : type.spriteName
                PictoTile(asset: asset, size: 24)
                    .overlay(alignment: .bottomTrailing) {
                        if encounter.creditedFeastIngredients.contains(type) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(AppTheme.ink, AppTheme.creamHighlight)
                        }
                    }
            }
        }
    }

    private func menuShield(open: Bool) -> some View {
        Label {
            if open {
                Text("Menu shield open")
            } else {
                Text("Menu shield closed")
            }
        } icon: {
            Image(systemName: open ? "lock.open.fill" : "lock.fill")
                .foregroundStyle(open ? AppTheme.creamHighlight : .white)
                .accessibilityHidden(true)
        }
    }

    private var checkpointCue: some View {
        HStack(alignment: .top, spacing: 5) {
            Image(systemName: checkpointIcon)
                .font(.caption.bold())
                .accessibilityHidden(true)
            Text(encounter.cue)
                .font(.caption.weight(.heavy))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if !isDefeated {
                HelpTipButton(size: 15, tint: .black.opacity(0.45)) {
                    HelpTipRow(Text(kind.instructions))
                }
            }
        }
    }

    private var checkpointIcon: String {
        if kind == .goat {
            return encounter.shieldedMeadowRow == nil ? "camera.macro" : "cloud.fill"
        }
        if kind == .monkey {
            return encounter.markedPeachBasket == nil || encounter.revealsPeachBaskets ? "sparkles" : "basket.fill"
        }
        if kind == .rooster {
            return encounter.crowInterrupted ? "bell.slash.fill" : "snowflake"
        }
        if kind == .dog {
            return encounter.isGateOpen ? "lock.open.fill" : "lock.fill"
        }
        if kind == .pig { return "checkmark.seal.fill" }
        return encounter.chargeInterrupted ? "checkmark.circle.fill" : "flag.checkered"
    }

    /// What hurts the guardian now, and how many moves until it strikes, in one short row.
    @ViewBuilder
    private var cue: some View {
        if isDefeated {
            Text(encounter.cue).font(.caption.weight(.heavy))
        } else {
            HStack(spacing: 4) {
                switch kind {
                case .rat:
                    PictoTile(asset: encounter.tribute == .redPocket ? "redPocket" : "dumpling", size: 18)
                case .ox:
                    PictoTile(asset: "bowl", overlay: .armor(1), size: 18)
                    PictoTile(asset: "LightningTile", size: 18)
                case .tiger:
                    PictoTile(asset: "firecracker", size: 18)
                    Image(systemName: "chevron.compact.down").font(.system(size: 10, weight: .black))
                case .rabbit:
                    PictoTile(asset: "lantern", size: 18)
                    PictoTile(asset: "LockTile", size: 18)
                case .dragon:
                    PictoTile(asset: "DragonTile", size: 18)
                    PictoTile(asset: "LightningTile", size: 18)
                case .snake:
                    PictoTile(asset: "SnakeTile", size: 18)
                    Text(verbatim: "🍫").font(.system(size: 16))
                case .horse, .goat, .monkey, .rooster, .dog, .pig:
                    EmptyView()
                }
                Spacer(minLength: 4)
                PictoCountdown(moves: encounter.movesUntilAttack, size: 18, tint: .white)
                Text(verbatim: raidGlyph).font(.system(size: 11))
                if kind == .tiger {
                    Text(verbatim: "\(9 - encounter.nextAttackLane)")
                        .font(.caption2.weight(.black))
                        .padding(.horizontal, 4)
                        .background(Color.cyan.opacity(0.45), in: Capsule())
                } else if kind == .rabbit || kind == .dragon || kind == .snake {
                    Text(verbatim: "\(encounter.nextAttackLane + 1)")
                        .font(.caption2.weight(.black))
                        .padding(.horizontal, 4)
                        .background(laneBadgeTint.opacity(0.45), in: Capsule())
                }
                HelpTipButton(size: 15, tint: .black.opacity(0.45)) {
                    HelpTipRow(Text(encounter.cue)) {
                        kind.portrait(size: 26)
                    }
                    HelpTipRow(Text(kind.instructions))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(encounter.cue))
        }
    }

    private var raidGlyph: String {
        switch kind {
        case .tiger: "❄"
        case .rabbit, .dog: "🔒"
        case .dragon: encounter.nextBreathIsFrost ? "❄" : "🟨"
        case .snake: "🌿"
        case .goat: "☁️"
        case .monkey: "🍑"
        case .rooster: "❄"
        case .pig: ""
        case .rat, .ox, .horse: "💢"
        }
    }

    private var laneBadgeTint: Color {
        switch kind {
        case .dragon: encounter.nextBreathIsFrost ? .cyan : AppTheme.festivalGold
        case .snake: Color(UIColor(hex: 0x3FAE8A))
        default: .pink
        }
    }

    private var avatar: some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: [AppTheme.creamHighlight, AppTheme.festivalGold],
                                     startPoint: .top, endPoint: .bottom))
                .overlay(Circle().stroke(hurt ? Color.red : AppTheme.festivalGoldDark, lineWidth: 2.5))
                .shadow(color: windUp ? .orange.opacity(0.9) : .black.opacity(0.3), radius: windUp ? 8 : 3)
            kind.portrait(size: 40)
                .grayscale(isDefeated ? 1 : 0)
                .rotationEffect(.degrees(isDefeated ? -90 : 0))
            if hurt {
                Circle().fill(Color.red.opacity(0.35))
            }
            if windUp && !isDefeated {
                Text("💢").font(.system(size: 16)).offset(x: 17, y: -17)
            }
            if isDefeated {
                Text("💫").font(.system(size: 16)).offset(x: 14, y: -18)
            }
            if let damagePop {
                Text("-\(damagePop.amount)")
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .foregroundStyle(Color(UIColor(hex: 0xFF5A45)))
                    .shadow(color: .black.opacity(0.6), radius: 1, y: 1)
                    .id(damagePop.id)
                    .transition(.asymmetric(insertion: .scale(scale: 0.4).combined(with: .opacity),
                                            removal: .offset(y: -22).combined(with: .opacity)))
                    .offset(y: -30)
            }
        }
        .frame(width: 46, height: 46)
        .offset(x: hurt && !reduceMotion ? 4 : 0, y: bob && !isDefeated ? -2 : 1)
        .scaleEffect(lunge && !reduceMotion ? 1.28 : (windUp && !reduceMotion ? 1.08 : 1))
        .accessibilityHidden(true)
    }

    private var healthBar: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(.black.opacity(0.35))
                Capsule().fill(.white.opacity(0.75))
                    .frame(width: geometry.size.width * ghostFraction)
                Capsule().fill(LinearGradient(colors: [AppTheme.festivalGold, fraction < 0.3 ? .red : AppTheme.festivalGoldDark],
                                              startPoint: .leading, endPoint: .trailing))
                    .frame(width: geometry.size.width * fraction)
                    .animation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.8), value: fraction)
            }
        }
        .frame(height: 8)
        .accessibilityElement()
        .accessibilityLabel(Text("Boss health"))
        .accessibilityValue(Text("\(encounter.health) of \(encounter.configuration.health)"))
    }

    private func react(to event: BossEvent.Kind) {
        switch event {
        case let .hit(damage):
            withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.6)) {
                damagePop = (UUID(), damage)
            }
            flinch()
            // Only big hits get a line, so the guardian doesn't chatter on every match.
            if damage >= 6 { say(kind.taunt(for: event)) }
            let popID = damagePop?.id
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                guard damagePop?.id == popID else { return }
                withAnimation(.easeOut(duration: 0.3)) { damagePop = nil }
            }
        case .windUp:
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) { windUp = true }
            say(kind.taunt(for: event))
        case .attack:
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { windUp = false }
            say(kind.taunt(for: event))
            guard !reduceMotion else { return }
            // Rear back, then lunge in time with the gong.
            withAnimation(.easeIn(duration: 0.3)) { lunge = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { lunge = false }
            }
        case .intercepted:
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { windUp = false }
            flinch()
        case .defeated:
            withAnimation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.6)) {
                windUp = false
                damagePop = nil
            }
            flinch()
            say(kind.taunt(for: event), duration: 2.4)
        }
    }

    private func flinch() {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.06).repeatCount(3, autoreverses: true)) { hurt = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            withAnimation(.easeOut(duration: 0.15)) { hurt = false }
        }
    }

    private func say(_ line: String, duration: TimeInterval = 1.6) {
        guard !usesPersistentCue else { return }
        withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.7)) { taunt = line }
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
            guard taunt == line else { return }
            withAnimation(.easeOut(duration: 0.2)) { taunt = nil }
        }
    }
}

extension BossConfiguration.Kind {
    func portrait(size: CGFloat) -> some View {
        Group {
            if let assetName = zodiac.tileAssetName, let artwork = UIImage(named: assetName) {
                Image(uiImage: artwork)
                    .resizable()
                    .scaledToFit()
            } else {
                Text(verbatim: avatar)
                    .font(.system(size: size * 0.75))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
