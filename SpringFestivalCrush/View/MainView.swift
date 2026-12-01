//
// Created by Banghua Zhao on 18/08/2024
// Copyright Apps Bay Limited. All rights reserved.
//

import SwiftData
import SwiftUI

private struct FestivalToolbarIcon<Icon: View>: View {
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.gameReducedEffects) private var reducedEffects
    var hasUpdate = false
    @ViewBuilder var icon: () -> Icon

    var body: some View {
        icon()
            .font(.system(size: 16, weight: .bold))
            .foregroundStyle(AppTheme.goldGradient)
            .shadow(color: .black.opacity(0.45), radius: 1, y: 1)
            .frame(width: 33, height: 33)
            .background {
                Circle()
                    .fill(AppTheme.lacquerGradient)
                    .overlay {
                        Circle().strokeBorder(AppTheme.goldGradient.opacity(0.72), lineWidth: 1)
                    }
                    .background {
                        Circle().fill(AppTheme.lacquerDeep).offset(y: 2)
                    }
                    .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
            }
            .overlay(alignment: .topTrailing) {
                if hasUpdate {
                    Circle()
                        .fill(AppTheme.goldGradient)
                        .overlay(Circle().strokeBorder(AppTheme.lacquerDeep, lineWidth: 1.5))
                        .frame(width: 11, height: 11)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .animation(systemReduceMotion || reducedEffects ? nil : .spring(response: 0.25, dampingFraction: 0.65),
                       value: hasUpdate)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }
}

struct MainView: View {
    @EnvironmentObject var gameModel: GameModel
    @EnvironmentObject var settingModel: SettingModel
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var dailyEnvelope = DailyEnvelopeModel()
    @State private var showDailyEnvelope = false
    @State private var showRuleHandbook = false
    /// A rule has unlocked that the player hasn't opened in the handbook yet.
    @State private var hasNewRules = false
    @ObservedObject private var premium = PremiumStore.shared
    @State private var showPremium = false
    @State private var showCollection = false
    @State private var hasNewCards = false
    @State private var revealedCard: ZodiacCard?

    #if DEBUG
    @State private var showDebugMenu = false
    #endif

    private func refreshRuleHandbookDot() {
        let curriculum = RuleCurriculum.shared
        let seen = RuleHandbookStore.seen()
        hasNewRules = curriculum.rules.contains { rule in
            !seen.contains(rule)
                && curriculum.isUnlocked(rule) { settingModel.unlockAllLevels || gameModel.hasReached($0) }
        }
    }

    private func refreshCollectionDot() {
        hasNewCards = ZodiacCardStore.hasUnseen(ZodiacCollection.cards(from: gameModel.zodiacRecords))
    }

    /// Waits for the game cover to finish closing, so the card has the screen to itself.
    private func presentEarnedCard() {
        guard let zodiac = gameModel.takeCardReveal(),
              let card = ZodiacCollection.cards(from: gameModel.zodiacRecords).first(where: { $0.zodiac == zodiac })
        else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.9))
            revealedCard = card
        }
    }

    var body: some View {
        NavigationStack {
            SelectChineseZodiacView()
                // Keep the festival artwork visible beneath the map's controls.
                .navigationBarTitleDisplayMode(.inline)
                .toolbarBackground(.hidden, for: .navigationBar)
                .toolbarColorScheme(.dark, for: .navigationBar)
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button {
                            HapticManager.buttonTap()
                            dailyEnvelope.refresh()
                            showDailyEnvelope = true
                        } label: {
                            FestivalToolbarIcon(hasUpdate: dailyEnvelope.isReady) {
                                RedEnvelopeArt(width: 17)
                            }
                        }
                        .buttonStyle(.gameIcon)
                        .accessibilityLabel(Text("Daily red envelope"))
                        .accessibilityValue(dailyEnvelope.isReady ? Text("Ready to open") : Text("Opened today"))
                        .accessibilityIdentifier("daily-envelope-toolbar")
                    }
                    ToolbarItem(placement: .navigationBarLeading) {
                        if !premium.isPremium {
                            Button {
                                HapticManager.buttonTap()
                                showPremium = true
                            } label: {
                                FestivalToolbarIcon {
                                    Image(systemName: "crown.fill")
                                }
                            }
                            .buttonStyle(.gameIcon)
                            .accessibilityLabel(Text("Premium"))
                            .accessibilityIdentifier("premium-toolbar")
                        }
                    }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button {
                            HapticManager.buttonTap()
                            showCollection = true
                        } label: {
                            FestivalToolbarIcon(hasUpdate: hasNewCards) {
                                Image(systemName: "rectangle.stack.fill")
                            }
                        }
                        .buttonStyle(.gameIcon)
                        .accessibilityLabel(Text("Zodiac collection"))
                        .accessibilityValue(hasNewCards ? Text("New card") : Text(verbatim: ""))
                        .accessibilityIdentifier("collection-toolbar")
                    }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button {
                            HapticManager.buttonTap()
                            showRuleHandbook = true
                        } label: {
                            FestivalToolbarIcon(hasUpdate: hasNewRules) {
                                Image(systemName: "book.closed.fill")
                            }
                        }
                        .buttonStyle(.gameIcon)
                        .accessibilityLabel(Text("Rule handbook"))
                        .accessibilityValue(hasNewRules ? Text("New rule") : Text(verbatim: ""))
                        .accessibilityIdentifier("rule-handbook-toolbar")
                    }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        NavigationLink(destination: SettingsView()) {
                            FestivalToolbarIcon {
                                Image(systemName: "gearshape.fill")
                            }
                        }
                        .buttonStyle(.gameIcon)
                        .accessibilityLabel(Text("Settings"))
                    }
                    #if DEBUG
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button {
                            showDebugMenu = true
                        } label: {
                            Image(systemName: "ladybug.fill")
                                .foregroundStyle(.orange)
                        }
                    }
                    #endif
                }
                #if DEBUG
                .sheet(isPresented: $showDebugMenu) {
                    DebugMenuView()
                }
                .fullScreenCover(isPresented: $gameModel.shouldPresentDebugDemo) {
                    GeometryReader { geo in
                        GameView(screenSize: geo.size)
                    }
                }
                #endif
                .onAppear {
                    gameModel.initializeRecords(modelContext: modelContext)
                    refreshRuleHandbookDot()
                    refreshCollectionDot()
                }
                .sheet(isPresented: $showPremium) { PremiumView() }
                .sheet(isPresented: $showCollection, onDismiss: refreshCollectionDot) {
                    ZodiacCollectionView()
                        .environmentObject(gameModel)
                }
                .sheet(item: $revealedCard, onDismiss: refreshCollectionDot) { card in
                    ZodiacCardRevealView(card: card)
                }
                .sheet(isPresented: $showRuleHandbook, onDismiss: refreshRuleHandbookDot) {
                    RuleHandbookView()
                        .environmentObject(gameModel)
                        .environmentObject(settingModel)
                }
                .sheet(isPresented: $showDailyEnvelope) {
                    DailyEnvelopeView(envelope: dailyEnvelope)
                        .environmentObject(gameModel)
                }
                .onChange(of: scenePhase) { _, phase in
                    guard phase == .active else { return }
                    dailyEnvelope.refresh()
                }
                .onChange(of: gameModel.shouldPresentGame) { _, presenting in
                    if !presenting {
                        dailyEnvelope.refresh()
                        refreshRuleHandbookDot()
                        refreshCollectionDot()
                        presentEarnedCard()
                    }
                }
                .onChange(of: settingModel.unlockAllLevels) { _, _ in refreshRuleHandbookDot() }
            #if !targetEnvironment(macCatalyst)
                .task {
                    await ConsentManager.shared.gatherConsent()
                }
            #endif
                .task {
                    await BackgroundMusicManager.shared.playDefaultBackgroundMusic()
                }
        }
    }
}
