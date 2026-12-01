import SwiftUI

/// Uses the campaign's board controls with a separate model for the practice attempt.
struct PowerUpWorkshopView: View {
    let practice: PowerUpPractice

    @EnvironmentObject private var themeModel: ThemeModel
    @EnvironmentObject private var settingModel: SettingModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.gameReducedEffects) private var reducedEffects
    @AccessibilityFocusState private var resultFocused: Bool
    @StateObject private var gameModel = GameModel()
    @StateObject private var feedback = GameFeedback()
    @State private var gameScene: GameScene?

    private var reduceMotion: Bool { systemReduceMotion || reducedEffects }
    private var hasResult: Bool { gameModel.gameState == .win || gameModel.gameState == .lose }
    private var canPlay: Bool { scenePhase == .active && gameModel.gameState == .inProgress }

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(alignment: .leading, spacing: AppTheme.Space.md) {
                    Text("Power-Up Workshop")
                        .font(.title2.weight(.black))
                        .accessibilityAddTraits(.isHeader)

                    Text(practice.title)
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)

                    Text(practice.instructions)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)

                    status

                    if let gameScene {
                        board(gameScene, viewport: boardViewport(in: geometry.size))
                    }

                    if feedback.blastPreviewVisible {
                        Text("Direct hits · Release to swap; return to start to cancel.")
                            .font(.footnote.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Button(action: restart) {
                        Label(hasResult ? LocalizedStringKey("Try Again") : "Restart", systemImage: "arrow.clockwise")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.gameGold)
                    .disabled(scenePhase != .active || (!hasResult && !canPlay) || gameModel.isResolvingBoard)
                    .accessibilityIdentifier("workshop-restart")
                }
                .frame(maxWidth: 500)
                .padding(AppTheme.Space.lg)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .onAppear { prepareScene(in: geometry.size) }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            Button("Back to recipes", systemImage: "chevron.left", action: close)
                .font(.headline)
                .multilineTextAlignment(.leading)
                .frame(minHeight: 44, alignment: .leading)
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("workshop-back")
                .padding(.horizontal, AppTheme.Space.lg)
                .padding(.vertical, AppTheme.Space.xs)
                .frame(maxWidth: 532, alignment: .leading)
                .frame(maxWidth: .infinity)
                .background(AppTheme.paper)
        }
        .foregroundStyle(AppTheme.ink)
        .background(AppTheme.festivalBackground.ignoresSafeArea())
        .onChange(of: gameModel.gameState) { _, state in
            resultFocused = hasResult
            if state == .win { gameScene?.playVictoryAccent() }
            if state != .inProgress {
                gameScene?.cancelBlastPreview()
                gameScene?.cancelIdleHint()
            }
        }
        .onChange(of: reduceMotion) { _, value in
            gameScene?.reduceMotion = value
            gameScene?.applyMotionPreferences()
        }
        .onDisappear {
            guard let gameScene else { return }
            gameScene.setFeedbackPaused(true)
            gameModel.onTapBack()
        }
    }

    @ViewBuilder
    private var status: some View {
        Group {
            switch gameModel.gameState {
            case .win:
                Label("Practice complete", systemImage: "checkmark.circle.fill")
            case .lose:
                Label("OUT OF MOVES", systemImage: "flag.checkered")
            default:
                Label {
                    HStack(spacing: AppTheme.Space.xs) {
                        Text("Moves left")
                        Text(gameModel.movesLeft, format: .number)
                            .monospacedDigit()
                    }
                } icon: {
                    Image(systemName: "arrow.triangle.2.circlepath")
                }
            }
        }
        .font(.subheadline.weight(.bold))
        .padding(.horizontal, AppTheme.Space.md)
        .padding(.vertical, AppTheme.Space.sm)
        .background(AppTheme.paper, in: .rect(cornerRadius: AppTheme.Radius.md))
        .accessibilityElement(children: .combine)
        .accessibilityFocused($resultFocused)
        .accessibilityIdentifier("workshop-status")
    }

    private func board(_ scene: GameScene, viewport: CGSize) -> some View {
        GameBoardView(gameModel: gameModel, scene: scene, isPaused: scenePhase != .active)
            .frame(width: viewport.width, height: viewport.height)
            .clipShape(.rect(cornerRadius: AppTheme.Radius.lg))
            .overlay {
                RoundedRectangle(cornerRadius: AppTheme.Radius.lg)
                    .strokeBorder(AppTheme.hairline)
                    .allowsHitTesting(false)
            }
            .allowsHitTesting(canPlay)
            .accessibilityHidden(!canPlay)
            .onChange(of: viewport) { _, newViewport in scene.setBoardViewport(newViewport) }
    }

    private func boardViewport(in size: CGSize) -> CGSize {
        let width = min(500, max(1, size.width - 2 * AppTheme.Space.lg))
        let height = width * CGFloat(gameModel.numRows) / CGFloat(gameModel.numColumns) + 32
        return CGSize(width: width, height: height)
    }

    private func prepareScene(in size: CGSize) {
        guard gameScene == nil else { return }
        gameModel.prepareWorkshop(practice)
        let scene = GameScene(size: size, gameModel: gameModel, themeModel: themeModel,
                              settingModel: settingModel, feedback: feedback, reduceMotion: reduceMotion)
        scene.setBoardViewport(boardViewport(in: size))
        gameScene = scene
    }

    private func restart() {
        HapticManager.buttonTap()
        feedback.clear()
        Task { await gameModel.onTapRestartLevel() }
    }

    private func close() {
        HapticManager.buttonTap()
        dismiss()
    }
}
