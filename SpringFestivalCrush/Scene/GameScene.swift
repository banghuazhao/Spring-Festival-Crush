import GameplayKit
import SpriteKit
import SwiftUI

class GameScene: SKScene {
    // MARK: - Dependencies
    let gameModel: GameModel
    let themeModel: ThemeModel
    let settingModel: SettingModel
    let feedback: GameFeedback
    var reduceMotion: Bool
    var soundVoices: [GameSound: SKAudioNode] = [:]
    var lastSoundTimes: [GameSound: TimeInterval] = [:]
    let idleHintLayer = SKNode()
    var feedbackPaused = false
    var hitStopToken = 0

    // MARK: - Layers
    // An outer transform fits the board into the large-text scroll layout without
    // changing model tile coordinates or interfering with gameLayer's animations.
    let boardViewportLayer = SKNode()
    let gameLayer = SKNode()
    let tilesLayer = SKNode()
    let maskLayer = SKNode()
    let cropLayer = SKCropNode()
    let symbolsLayer = SKNode()
    let effectsLayer = SKNode()
    let blastPreviewLayer = SKNode()
    let deliveryExitLayer = SKNode()
    // Jelly backing squares, behind symbolsLayer so they read as "under" the candies.
    let overlayLayer = SKNode()
    private let meadowLayer = SKNode()
    private let peachBasketLayer = SKNode()
    private let morningBellLayer = SKNode()
    private let fortunePathLayer = SKNode()

    // MARK: - State
    var swipeFromColumn: Int?
    var swipeFromRow: Int?
    var swipeFromSymbol: Symbol?
    var swipeLevel: Level?
    var boardTouchID: ObjectIdentifier?
    var boardTouchGesture: BoardTouchGesture?
    var boardInputGeneration: UInt = 0
    var boardSwapDispatchPending = false
    var pendingBlastPreview: BlastPreviewCandidate?
    var selectionSprite = SKNode()
    private var tutorialHintNodes: [SKNode] = []
    var removingSprites = Set<ObjectIdentifier>()
    private let fullScreenSize: CGSize
    private var boardViewportSize: CGSize?

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder) is not used in this app")
    }

    init(
        size: CGSize,
        gameModel: GameModel,
        themeModel: ThemeModel,
        settingModel: SettingModel,
        feedback: GameFeedback,
        reduceMotion: Bool = false
    ) {
        self.fullScreenSize = size
        self.gameModel = gameModel
        self.themeModel = themeModel
        self.settingModel = settingModel
        self.feedback = feedback
        self.reduceMotion = reduceMotion

        super.init(size: size)

        self.gameModel.screenSize = size

        setupScene()
        setupBindings()
    }
    
    // MARK: - Setup
    private func setupScene() {
        anchorPoint = CGPoint(x: 0.5, y: 0.5)
        
        let background = SKSpriteNode(imageNamed: gameModel.gameBackground)
        background.size = size
        background.aspectFillToSize(fillSize: size)
        addChild(background)

        addChild(boardViewportLayer)
        boardViewportLayer.zPosition = 1
        boardViewportLayer.addChild(gameLayer)
        gameLayer.zPosition = 1
        gameLayer.isHidden = true
        cropLayer.maskNode = maskLayer
        gameLayer.addChild(tilesLayer)
        gameLayer.addChild(cropLayer)
        deliveryExitLayer.name = "deliveryExits"
        deliveryExitLayer.zPosition = 2
        deliveryExitLayer.isUserInteractionEnabled = false
        gameLayer.addChild(deliveryExitLayer)
        cropLayer.addChild(overlayLayer)
        cropLayer.addChild(symbolsLayer)
        meadowLayer.zPosition = 15
        cropLayer.addChild(meadowLayer)
        peachBasketLayer.zPosition = 16
        cropLayer.addChild(peachBasketLayer)
        morningBellLayer.zPosition = 17
        cropLayer.addChild(morningBellLayer)
        fortunePathLayer.zPosition = 18
        cropLayer.addChild(fortunePathLayer)
        effectsLayer.zPosition = 200
        cropLayer.addChild(effectsLayer)
        blastPreviewLayer.name = "blastPreview"
        blastPreviewLayer.zPosition = 350
        cropLayer.addChild(blastPreviewLayer)
        for sound in GameSound.allCases {
            let voice = SKAudioNode(fileNamed: sound.rawValue)
            voice.autoplayLooped = false
            voice.isPositional = false
            soundVoices[sound] = voice
            addChild(voice)
        }
        idleHintLayer.zPosition = 450
        gameLayer.addChild(idleHintLayer)

    }
    
    private func setupBindings() {
        gameModel.invokeCommand = { [weak self] command in
            guard let self else { return }
            executeCommand(command)
        }

        gameModel.invokeCommandAsync = { [weak self] command in
            guard let self else { return }
            await executeCommandAsync(command)
        }
        Task { @MainActor in
            await gameModel.setupNewGame()
        }
    }

    private func executeCommand(_ command: GameModel.Command) {
        switch command {
        case .setupLayers:
            setupLayerPosition()
        case .setupTiles:
            refreshSeason()
            removeAllTiles()
            addTiles()
        case let .setUserInteraction(shouldEnable):
            setUserInteraction(enabled: shouldEnable)
        case let .showTutorialHint(swap):
            showTutorialHint(for: swap)
        case .hideTutorialHint:
            hideTutorialHint()
        case .refreshOverlays:
            refreshOverlays()
        case let .onChocolateSpread(symbol):
            animateChocolateSpread(symbol)
        case let .onGoalProgress(progress):
            animateGoalProgress(progress)
        case let .onCascade(depth):
            animateCascade(depth: depth)
        case let .onBossHit(damage):
            animateBossHit(damage: damage)
        case let .onBossAttack(kind):
            animateBossAttack(kind)
        case let .onFinaleBegin(movesLeft):
            beginFinale(movesLeft: movesLeft)
        }
    }

    private func executeCommandAsync(_ command: GameModel.CommandAsync) async {
        cancelBlastPreview()
        switch command {
        case let .setupSymbols(newSprites):
            removeAllSymbols()
            await addSymbols(for: newSprites, shouldAnimate: false)
        case let .onValidSwap(swap):
            await animateSwap(swap)
        case let .onInvalidSwap(swap):
            await animateInvalidSwap(swap)
        case let .onMatchedSymbols(chains):
            await animateMatchedSymbols(for: chains)
        case let .onCreatingSpecialSymbols(symbols):
            await animateCreatingSpecialSymbols(for: symbols)
        case let .onFallingSymbols(symbols):
            await animateFallingSymbols(in: symbols)
        case let .onNewSprites(symbols):
            await animateNewSymbols(in: symbols)
        case let .onEnhanceSymbols(symbols):
            await animateEnhancedSymbols(for: symbols)
        case let .onIngredientsCollected(symbols):
            await animateIngredientsCollected(symbols)
        case .onGameBegin:
            setupBgMusic()
            await animateBeginGame()
        case .onGameOver:
            await animateGameOver()
        case let .shuffle(newSprites):
            await shuffle(by: newSprites)
        case let .onHammerImpact(symbol):
            await animateHammerImpact(symbol)
        case let .onFreeSwap(swap):
            await animateFreeSwap(swap)
        }
    }

    func setupBgMusic() {
        guard gameModel.workshopPractice == nil else { return }
        let scene = FestivalSoundtrack.scene(for: gameModel.zodiac?.zodiacType)
        Task { await BackgroundMusicManager.shared.play(scene) }
    }

    /// `nil` restores the normal full-screen presentation. The dedicated viewport is
    /// measured in the native SKView's own bounds, so accessibility frames and touch
    /// conversion share the same SpriteKit transform even when the page is scrolled.
    func setBoardViewport(_ viewport: CGSize?) {
        guard boardViewportSize != viewport else { return }
        boardViewportSize = viewport
        size = viewport ?? fullScreenSize
        setupLayerPosition()
    }

    func setupLayerPosition() {
        cancelBlastPreview()
        let boardHeight = gameModel.tileSize.height * CGFloat(gameModel.numRows)
        // Boss instructions need a predictable clear area above the board, including on SE.
        let bossOffset = gameModel.level.boss == nil || boardViewportSize != nil
            ? 0 : min(0, size.height / 2 - boardHeight / 2 - 280)
        let layerPosition = CGPoint(
            x: -gameModel.tileSize.width * CGFloat(gameModel.numColumns) / 2,
            y: -boardHeight / 2 + bossOffset)
        tilesLayer.position = layerPosition
        maskLayer.position = layerPosition
        symbolsLayer.position = layerPosition
        effectsLayer.position = layerPosition
        overlayLayer.position = layerPosition
        meadowLayer.position = layerPosition
        peachBasketLayer.position = layerPosition
        morningBellLayer.position = layerPosition
        fortunePathLayer.position = layerPosition
        blastPreviewLayer.position = layerPosition
        deliveryExitLayer.position = layerPosition
        if let viewport = boardViewportSize {
            let boardWidth = gameModel.tileSize.width * CGFloat(gameModel.numColumns)
            let scale = min(max(1, viewport.width - 24) / max(1, boardWidth),
                            max(1, viewport.height - 40) / max(1, boardHeight))
            boardViewportLayer.setScale(scale)
            boardViewportLayer.position = CGPoint(x: 0, y: 8)
        } else {
            boardViewportLayer.setScale(1)
            boardViewportLayer.position = .zero
        }
        refreshDeliveryExits()
    }

    func shuffle(by newSymbols: Set<Symbol>) async {
        cancelBlastPreview()
        await animateShuffle(newSymbols)
    }

    func addTiles() {
        for row in 0..<gameModel.numRows {
            for column in 0..<gameModel.numColumns where gameModel.level.tileAt(column: column, row: row) != nil {
                let mask = SKSpriteNode(color: .white, size: gameModel.tileSize)
                mask.position = pointFor(column: column, row: row)
                maskLayer.addChild(mask)
            }
        }
        let image = BoardSurface.image(columns: gameModel.numColumns, rows: gameModel.numRows,
                                       tileSize: gameModel.tileSize) { column, row in
            self.gameModel.level.tileAt(column: column, row: row) != nil
        }
        let surface = SKSpriteNode(texture: SKTexture(image: image))
        surface.name = "boardSurface"
        surface.size = image.size
        surface.position = CGPoint(x: CGFloat(gameModel.numColumns) * gameModel.tileSize.width / 2,
                                   y: CGFloat(gameModel.numRows) * gameModel.tileSize.height / 2)
        tilesLayer.addChild(surface)
        refreshDeliveryExits()
    }

    func addSymbols(for symbols: Set<Symbol>, shouldAnimate: Bool = true) async {
        await withTaskGroup(of: Void.self) { taskGroup in
            for symbol in symbols {
                taskGroup.addTask { @MainActor in
                    await self.createSpriteForSymbol(symbol, shouldAnimate: shouldAnimate)
                }
            }
        }
    }

    private func createSpriteForSymbol(_ symbol: Symbol, shouldAnimate: Bool = true) async {
        let sprite = symbol.createSpriteNode(zodiac: gameModel.zodiac)
        configureAmbientMotion(sprite)
        sprite.size = gameModel.tileSize
        addStationBadge(to: sprite, for: symbol)
        sprite.position = pointFor(column: symbol.column, row: symbol.row)
        symbolsLayer.addChild(sprite)
        symbol.sprite = sprite
        configurePowerAura(on: sprite, type: symbol.type)

        guard shouldAnimate else { return }
        if symbol.type.isEnhanced || symbol.type == .five || symbol.type == .lightning {
            await animateSpecialBirth(on: sprite, type: symbol.type)
            return
        }
        if reduceMotion {
            sprite.alpha = 0
            await sprite.run(.fadeIn(withDuration: 0.15))
            return
        }

        // Give each symbol sprite a small, random delay. Then fade them in.
        sprite.alpha = 0
        sprite.xScale = 0.5
        sprite.yScale = 0.5

        await sprite.run(
            SKAction.sequence([
                SKAction.group([
                    SKAction.fadeIn(withDuration: 0.2),
                    SKAction.scale(to: 1.0, duration: 0.2),
                ]),
            ]))
    }

    func pointFor(column: Int, row: Int) -> CGPoint {
        let tileWidth = gameModel.tileSize.width
        let tileHeight = gameModel.tileSize.height
        return CGPoint(
            x: CGFloat(column) * tileWidth + tileWidth / 2,
            y: CGFloat(row) * tileHeight + tileHeight / 2)
    }

    private func convertPoint(_ point: CGPoint) -> (success: Bool, column: Int, row: Int) {
        let tileWidth = gameModel.tileSize.width
        let tileHeight = gameModel.tileSize.height
        if point.x >= 0 && point.x < CGFloat(gameModel.numColumns) * tileWidth &&
            point.y >= 0 && point.y < CGFloat(gameModel.numRows) * tileHeight {
            return (true, Int(point.x / tileWidth), Int(point.y / tileHeight))
        } else {
            return (false, 0, 0) // invalid location
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard boardTouchID == nil else { return }
        guard let touch = touches.first else { return }
        let location = touch.location(in: symbolsLayer)
        let (success, column, row) = convertPoint(location)
        if success, beginBoardTouch(column: column, row: row) {
            boardTouchID = ObjectIdentifier(touch)
            boardTouchGesture = BoardTouchGesture(origin: location, startedAt: touch.timestamp)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first(where: { ObjectIdentifier($0) == boardTouchID }) else { return }
        let location = touch.location(in: symbolsLayer)
        let (success, column, row) = convertPoint(location)
        let requestsPreview = boardTouchGesture?.requestsPreview(at: location, timestamp: touch.timestamp) ?? false
        moveBoardTouch(column: success ? column : nil, row: success ? row : nil, requestsPreview: requestsPreview)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first(where: { ObjectIdentifier($0) == boardTouchID }) else { return }
        let location = touch.location(in: symbolsLayer)
        let (success, column, row) = convertPoint(location)
        let requestsPreview = boardTouchGesture?.requestsPreview(at: location, timestamp: touch.timestamp) ?? false
        endBoardTouch(column: success ? column : nil, row: success ? row : nil, requestsPreview: requestsPreview)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard boardTouchID == nil || touches.contains(where: { ObjectIdentifier($0) == boardTouchID }) else { return }
        cancelBlastPreview()
        scheduleIdleHint()
    }

    override func willMove(from view: SKView) {
        cancelBlastPreview()
        cancelIdleHint()
        super.willMove(from: view)
    }

    func animateSwap(_ swap: Swap) async {
        let spriteA = swap.symbolA.sprite!
        let spriteB = swap.symbolB.sprite!

        let originalDepths = (spriteA.zPosition, spriteB.zPosition)
        defer {
            spriteA.zPosition = originalDepths.0
            spriteB.zPosition = originalDepths.1
        }

        spriteA.zPosition = 100
        spriteB.zPosition = 90

        HapticManager.swap()
        playSound(.swap, volume: 0.55)

        let duration: TimeInterval = reduceMotion ? 0.16 : 0.22

        let moveA = SKAction.move(to: spriteB.position, duration: duration)
        moveA.timingMode = .easeOut

        let moveB = SKAction.move(to: spriteA.position, duration: duration)
        moveB.timingMode = .easeOut

        async let runMoveA: Void = spriteA.run(moveA)
        async let runMoveB: Void = spriteB.run(moveB)

        await _ = [runMoveA, runMoveB]

        landingSquash(spriteA)
        landingSquash(spriteB)
    }

    func animateInvalidSwap(_ swap: Swap) async {
        let spriteA = swap.symbolA.sprite!
        let spriteB = swap.symbolB.sprite!

        let originalDepths = (spriteA.zPosition, spriteB.zPosition)
        defer {
            spriteA.zPosition = originalDepths.0
            spriteB.zPosition = originalDepths.1
        }

        spriteA.zPosition = 100
        spriteB.zPosition = 90

        HapticManager.invalidSwap()
        playSound(.pluck1, volume: 0.42, rate: 0.78)

        let duration: TimeInterval = 0.2

        let moveA = SKAction.move(to: spriteB.position, duration: duration)
        moveA.timingMode = .easeOut

        let moveB = SKAction.move(to: spriteA.position, duration: duration)
        moveB.timingMode = .easeOut

        async let runMoveA: Void = spriteA.run(SKAction.sequence([moveA, moveB]))
        async let runMoveB: Void = spriteB.run(SKAction.sequence([moveB, moveA]))

        await _ = [runMoveA, runMoveB]
    }

    func showSelectionIndicator(of symbol: Symbol) {
        selectionSprite.removeAllActions()
        selectionSprite.removeFromParent()
        guard let sprite = symbol.sprite else { return }
        let ring = SKShapeNode(rectOf: CGSize(width: gameModel.tileSize.width * 0.92,
                                             height: gameModel.tileSize.height * 0.92), cornerRadius: 8)
        ring.name = "tileSelection"
        ring.strokeColor = UIColor(hex: 0xFFF0B7)
        ring.fillColor = UIColor(hex: 0xFFD36C).withAlphaComponent(0.10)
        ring.lineWidth = 2.4
        ring.glowWidth = reduceMotion ? 0 : 1.2
        ring.zPosition = 20
        selectionSprite = ring
        sprite.addChild(ring)
        // A local outline never replaces or recolors the tile's identifying artwork.
        if !reduceMotion {
            ring.setScale(0.9)
            let lift = SKAction.scale(to: 1.07, duration: 0.08)
            lift.timingMode = .easeOut
            let settle = SKAction.scale(to: 1, duration: 0.11)
            settle.timingMode = .easeInEaseOut
            ring.run(.sequence([lift, settle]))
        }
    }

    func hideSelectionIndicator() {
        selectionSprite.removeAllActions()
        if reduceMotion {
            selectionSprite.removeFromParent()
        } else {
            selectionSprite.run(.sequence([.fadeOut(withDuration: 0.1), .removeFromParent()]))
        }
    }

    func animateCreatingSpecialSymbols(for specialSymbols: [Symbol]) async {
        if !specialSymbols.isEmpty { playSound(.landing, volume: 0.6, rate: 1.2) }
        await withTaskGroup(of: Void.self) { taskGroup in
            for specialSymbol in specialSymbols {
                taskGroup.addTask { @MainActor in
                    await self.createSpriteForSymbol(specialSymbol)
                }
            }
        }
    }

    func animateFallingSymbols(in columns: [[Symbol]]) async {
        await withTaskGroup(of: Void.self) { taskGroup in
            for array in columns {
                for (index, symbol) in array.enumerated() {
                    let newPosition = pointFor(column: symbol.column, row: symbol.row)
                    let delay = reduceMotion ? 0 : 0.015 * TimeInterval(index)
                    let sprite = symbol.sprite! // sprite always exists at this point
                    let cells = abs((sprite.position.y - newPosition.y) / gameModel.tileSize.height)
                    let duration = min(0.34, 0.10 + Double(cells) * 0.035)
                    let moveAction = SKAction.move(to: newPosition, duration: duration)
                    moveAction.timingMode = .easeIn
                    let action: SKAction = reduceMotion
                        ? .sequence([.fadeAlpha(to: 0.25, duration: 0.08), .move(to: newPosition, duration: 0), .fadeIn(withDuration: 0.08)])
                        : .sequence([.wait(forDuration: delay), moveAction])
                    taskGroup.addTask { @MainActor in
                        sprite.removeAction(forKey: "landing")
                        sprite.setScale(1)
                        await sprite.run(action)
                        self.landingSquash(sprite)
                    }
                }
            }
        }
    }

    func animateNewSymbols(in columns: [[Symbol]]) async {
        await withTaskGroup(of: Void.self) { taskGroup in
            for array in columns {
                guard let first = array.first else { continue }
                let startRow = first.row + 1
                for (index, symbol) in array.enumerated() {
                    let sprite = symbol.createSpriteNode(zodiac: gameModel.zodiac)
                    configureAmbientMotion(sprite)
                    sprite.size = gameModel.tileSize
                    sprite.position = pointFor(column: symbol.column, row: startRow)
                    symbolsLayer.addChild(sprite)
                    symbol.sprite = sprite
                    let delay = reduceMotion ? 0 : 0.025 * TimeInterval(array.count - index - 1)
                    let duration = reduceMotion ? 0.16 : min(0.34, 0.12 + Double(abs(startRow - symbol.row)) * 0.035)
                    // 6
                    let newPosition = pointFor(column: symbol.column, row: symbol.row)
                    if reduceMotion { sprite.position = newPosition }
                    let moveAction = SKAction.move(to: newPosition, duration: duration)
                    moveAction.timingMode = .easeIn
                    sprite.alpha = 0
                    taskGroup.addTask { @MainActor in
                        await sprite.run(
                            SKAction.sequence([
                                SKAction.wait(forDuration: delay),
                                SKAction.group([
                                    SKAction.fadeIn(withDuration: self.reduceMotion ? 0.16 : 0.06),
                                    moveAction,
                                ]),
                            ]))
                        self.landingSquash(sprite)
                        self.playSound(.landing, volume: 0.45)
                    }
                }
            }
        }
    }

    func animateEnhancedSymbols(for symbols: [Symbol]) async {
        let level = gameModel.level
        let state = gameModel.gameState
        // A short wave, not N sequential animations on high-move victories.
        await withTaskGroup(of: Void.self) { group in
            for (index, symbol) in symbols.enumerated() {
                group.addTask { @MainActor in
                    if !self.reduceMotion { await self.run(.wait(forDuration: min(0.36, Double(index) * 0.025))) }
                    guard self.gameModel.level === level, self.gameModel.gameState == state, !Task.isCancelled else { return }
                    if state == .finishing { self.playFinaleNote(index) }
                    symbol.sprite?.removeFromParent()
                    await self.createSpriteForSymbol(symbol)
                    guard self.gameModel.level === level, self.gameModel.gameState == state, !Task.isCancelled else { return }
                    self.gameModel.decreaseMove()
                }
            }
        }
    }

    func animateBeginGame() async {
        cancelBlastPreview()
        cancelHitStop()
        childNode(withName: "festivalFinale")?.removeFromParent()
        gameLayer.removeAction(forKey: "screenShake")
        gameLayer.removeAction(forKey: "victorySettle")
        gameLayer.isHidden = false
        gameLayer.alpha = 1
        gameLayer.setScale(1)
        // A guardian announces itself with a gong; ordinary levels open with a zither sweep.
        playSound(gameModel.level.boss == nil ? .glissando : .gong, volume: 0.55, ducksMusic: true)
        if reduceMotion {
            gameLayer.position = .zero
            gameLayer.alpha = 0
            await gameLayer.run(.fadeIn(withDuration: 0.15))
            return
        }
        gameLayer.position = CGPoint(x: 0, y: size.height)
        let action = SKAction.move(by: CGVector(dx: 0, dy: -size.height), duration: 0.3)
        action.timingMode = .easeOut
        await gameLayer.run(action)
    }

    func removeAllTiles() {
        cancelBlastPreview()
        maskLayer.removeAllChildren()
        tilesLayer.removeAllChildren()
        deliveryExitLayer.removeAllChildren()
        meadowLayer.removeAllChildren()
        peachBasketLayer.removeAllChildren()
        morningBellLayer.removeAllChildren()
        fortunePathLayer.removeAllChildren()
    }

    func removeAllSymbols() {
        cancelBlastPreview()
        symbolsLayer.removeAllChildren()
        effectsLayer.removeAllChildren()
    }

    func setUserInteraction(enabled: Bool) {
        if !enabled { cancelBlastPreview() }
        isUserInteractionEnabled = enabled
        if enabled { scheduleIdleHint() }
        else { cancelIdleHint() }
    }

    // MARK: - Tutorial hint

    /// Draws pulsing rings around the two hinted tiles plus a hand icon miming the swipe.
    private func showTutorialHint(for swap: Swap) {
        cancelBlastPreview()
        hideTutorialHint()
        guard let spriteA = swap.symbolA.sprite, let spriteB = swap.symbolB.sprite else { return }
        let posA = spriteA.position
        let posB = spriteB.position

        for pos in [posA, posB] {
            let ring = SKShapeNode(circleOfRadius: gameModel.tileSize.width * 0.55)
            ring.strokeColor = .white
            ring.lineWidth = 3
            ring.glowWidth = 4
            ring.fillColor = .clear
            ring.position = pos
            ring.zPosition = 400
            ring.alpha = 0.4
            symbolsLayer.addChild(ring)
            if !reduceMotion { ring.run(SKAction.repeatForever(SKAction.sequence([
                SKAction.group([SKAction.fadeAlpha(to: 0.9, duration: 0.5), SKAction.scale(to: 1.1, duration: 0.5)]),
                SKAction.group([SKAction.fadeAlpha(to: 0.4, duration: 0.5), SKAction.scale(to: 0.95, duration: 0.5)]),
            ]))) }
            tutorialHintNodes.append(ring)
        }

        guard !reduceMotion else { return }
        let hand = SKLabelNode(text: "👆")
        hand.fontSize = gameModel.tileSize.width * 0.7
        hand.zPosition = 401
        hand.position = posA
        symbolsLayer.addChild(hand)
        let moveToB = SKAction.move(to: posB, duration: 0.6)
        moveToB.timingMode = .easeInEaseOut
        let moveToA = SKAction.move(to: posA, duration: 0.6)
        moveToA.timingMode = .easeInEaseOut
        let pause = SKAction.wait(forDuration: 0.3)
        hand.run(SKAction.repeatForever(SKAction.sequence([pause, moveToB, pause, moveToA])))
        tutorialHintNodes.append(hand)
    }

    private func hideTutorialHint() {
        for node in tutorialHintNodes {
            node.removeFromParent()
        }
        tutorialHintNodes.removeAll()
    }

    // MARK: - Level element overlays (jelly, meadow, ice, chocolate, ingredients)

    /// Refreshes positional goals and protected tiles after each batch of clears.
    private func refreshOverlays() {
        overlayLayer.childNode(withName: "bossThreat")?.removeFromParent()
        let activeBoss = gameModel.level.boss.flatMap { $0.health > 0 ? $0 : nil }
        let shieldedRow = activeBoss?.shieldedMeadowRow
        if let boss = activeBoss, boss.configuration.kind == .tiger || shieldedRow != nil {
            let isCloudShield = shieldedRow != nil
            let row = shieldedRow ?? boss.nextAttackLane % gameModel.numRows
            let tint = isCloudShield ? AppTheme.meadowShield : UIColor.cyan
            let marker = SKShapeNode(rectOf: CGSize(width: gameModel.tileSize.width * CGFloat(gameModel.numColumns), height: gameModel.tileSize.height - 2), cornerRadius: 5)
            marker.name = "bossThreat"
            marker.position = CGPoint(x: gameModel.tileSize.width * CGFloat(gameModel.numColumns) / 2,
                                      y: gameModel.tileSize.height * (CGFloat(row) + 0.5))
            marker.strokeColor = !isCloudShield && boss.movesUntilAttack == 1 ? .systemOrange : tint
            marker.fillColor = tint.withAlphaComponent(0.08)
            marker.lineWidth = 2
            marker.zPosition = 10
            overlayLayer.addChild(marker)
        } else if let boss = activeBoss, let column = highlightedBossColumn(boss) {
            let laneTint: UIColor = switch boss.configuration.kind {
            case .snake: UIColor(hex: 0x3FAE8A)
            case .dragon: boss.nextBreathIsFrost ? .cyan : UIColor(hex: 0xFFC947)
            case .horse: UIColor(hex: 0xFFE4A3)
            case .rooster: UIColor(hex: 0xA3E6FF)
            case .dog: UIColor(hex: 0xF49CB2)
            default: .systemPink
            }
            let marker = SKShapeNode(rectOf: CGSize(width: gameModel.tileSize.width - 2, height: gameModel.tileSize.height * CGFloat(gameModel.numRows)), cornerRadius: 5)
            marker.name = "bossThreat"
            marker.position = CGPoint(x: gameModel.tileSize.width * (CGFloat(column) + 0.5),
                                      y: gameModel.tileSize.height * CGFloat(gameModel.numRows) / 2)
            marker.strokeColor = boss.movesUntilAttack == 1 ? .systemOrange : laneTint
            marker.fillColor = laneTint.withAlphaComponent(0.08)
            marker.lineWidth = 2
            marker.zPosition = 10
            overlayLayer.addChild(marker)
        }
        if !gameModel.level.deliveryStations.isEmpty { refreshDeliveryExits() }
        refreshPeachBaskets(boss: activeBoss)
        refreshFortunePaths()
        morningBellLayer.removeAllChildren()
        let hasMorningBells = (gameModel.level.levelGoal.levelTarget.morningBells ?? 0) > 0
        let hasMeadowMarkers = (gameModel.level.levelGoal.levelTarget.meadow ?? 0) > 0 || !meadowLayer.children.isEmpty
        for column in 0 ..< gameModel.numColumns {
            for row in 0 ..< gameModel.numRows {
                if hasMorningBells, let bell = gameModel.level.morningBell(atColumn: column, row: row) {
                    addMorningBellMarker(column: column, row: row, clears: bell.clearsRemaining, moves: bell.movesRemaining)
                }
                if hasMeadowMarkers {
                    refreshMeadowMarker(column: column, row: row, shielded: row == shieldedRow)
                }
                let jellyCount = gameModel.level.tileAt(column: column, row: row)?.jellyCount ?? 0
                let jellyName = "jelly_\(column)_\(row)"
                if jellyCount > 0 {
                    let node = (overlayLayer.childNode(withName: jellyName) as? SKShapeNode)
                        ?? makeJellyNode(name: jellyName, column: column, row: row)
                    node.fillColor = AppTheme.blossom(layers: jellyCount)
                } else {
                    overlayLayer.childNode(withName: jellyName)?.removeFromParent()
                }

                if let symbol = gameModel.level.symbol(atColumn: column, row: row), let sprite = symbol.sprite {
                    sprite.texture = TileArtwork.texture(for: symbol.type, zodiac: gameModel.zodiac, isPeach: symbol.isPeach)
                    refreshArmor(on: symbol, sprite: sprite)
                    sprite.colorBlendFactor = symbol.isFrozen ? 0.55 : 0
                    if symbol.isFrozen {
                        sprite.color = UIColor.cyan
                    }
                }
            }
        }
    }

    private func refreshFortunePaths() {
        fortunePathLayer.removeAllChildren()
        guard let level = gameModel.level else { return }
        for path in level.fortunePaths {
            for (index, cell) in path.cells.enumerated() {
                let repaired = index < path.clearedCount
                let isNext = index == path.clearedCount
                let center = pointFor(column: cell.column, row: cell.row)
                let marker = fortuneSeal(step: index + 1, repaired: repaired, isNext: isNext)
                marker.position = center
                marker.name = "fortune-path-\(cell.column)-\(cell.row)"
                fortunePathLayer.addChild(marker)
                if index > 0 {
                    let previous = path.cells[index - 1]
                    let start = pointFor(column: previous.column, row: previous.row)
                    addFortunePathLink(from: start, to: center, repaired: repaired)
                }
            }
        }
    }

    private func fortuneSeal(step: Int, repaired: Bool, isNext: Bool) -> SKShapeNode {
        let size = gameModel.tileSize
        let unit = min(size.width, size.height)
        let ink = AppTheme.fortunePathInk
        let tint = repaired ? AppTheme.fortunePathJade : AppTheme.fortunePathGold
        let marker = SKShapeNode(rectOf: CGSize(width: size.width * 0.88, height: size.height * 0.88),
                                 cornerRadius: unit * 0.14)
        marker.strokeColor = isNext ? tint : tint.withAlphaComponent(repaired ? 0.6 : 0.44)
        marker.lineWidth = isNext ? 2.6 : 1.2

        let badge = SKShapeNode(circleOfRadius: unit * 0.17)
        badge.position = CGPoint(x: -size.width * 0.27, y: -size.height * 0.27)
        badge.fillColor = isNext ? tint : ink
        badge.strokeColor = tint
        badge.lineWidth = isNext ? 1.5 : 1
        let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        label.text = repaired ? "✓" : "\(step)"
        label.fontSize = unit * 0.24
        label.fontColor = isNext ? ink : tint
        label.verticalAlignmentMode = .center
        badge.addChild(label)
        marker.addChild(badge)
        return marker
    }

    private func addFortunePathLink(from start: CGPoint, to end: CGPoint, repaired: Bool) {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let tip = CGPoint(x: start.x + dx * 0.60, y: start.y + dy * 0.60)
        let shoulder = CGPoint(x: tip.x - dx * 0.13, y: tip.y - dy * 0.13)
        let arrow = CGMutablePath()
        arrow.move(to: CGPoint(x: start.x + dx * 0.40, y: start.y + dy * 0.40))
        arrow.addLine(to: tip)
        arrow.move(to: CGPoint(x: shoulder.x - dy * 0.08, y: shoulder.y + dx * 0.08))
        arrow.addLine(to: tip)
        arrow.addLine(to: CGPoint(x: shoulder.x + dy * 0.08, y: shoulder.y - dx * 0.08))
        let link = SKShapeNode(path: arrow)
        link.strokeColor = repaired ? AppTheme.fortunePathJade : AppTheme.fortunePathGold
        link.lineWidth = 2.2
        link.lineCap = .round
        link.lineJoin = .round
        link.zPosition = 1
        fortunePathLayer.addChild(link)
    }

    private func addMorningBellMarker(column: Int, row: Int, clears: Int, moves: Int?) {
        let size = gameModel.tileSize
        let unit = min(size.width, size.height)
        let tint = AppTheme.morningBell
        let ink = AppTheme.morningBellInk
        let marker = SKShapeNode(rectOf: CGSize(width: size.width * 0.9, height: size.height * 0.9),
                                 cornerRadius: unit * 0.14)
        marker.name = "morning-bell-\(column)-\(row)"
        marker.position = pointFor(column: column, row: row)
        marker.strokeColor = moves == nil ? tint.withAlphaComponent(0.72) : tint
        marker.lineWidth = moves == nil ? 1.4 : 2.4

        let badgeHeight = unit * 0.35
        let badge = SKShapeNode(rectOf: CGSize(width: unit * 0.57, height: badgeHeight), cornerRadius: badgeHeight / 2)
        badge.position = CGPoint(x: -size.width * 0.15, y: -size.height * 0.28)
        badge.fillColor = ink
        badge.strokeColor = tint
        badge.lineWidth = 1
        let config = UIImage.SymbolConfiguration(pointSize: badgeHeight * 0.65, weight: .bold)
        if let bellImage = UIImage(systemName: "bell.fill", withConfiguration: config) {
            let image = bellImage.withTintColor(tint, renderingMode: .alwaysOriginal)
            let icon = SKSpriteNode(texture: SKTexture(image: image))
            icon.size = image.size
            icon.position.x = -unit * 0.12
            badge.addChild(icon)
        }
        let count = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        count.text = "\(clears)"
        count.fontSize = badgeHeight * 0.78
        count.fontColor = tint
        count.verticalAlignmentMode = .center
        count.position.x = unit * 0.12
        badge.addChild(count)
        marker.addChild(badge)

        if let moves {
            for index in 0..<moves {
                let pip = SKShapeNode(circleOfRadius: unit * 0.048)
                pip.position = CGPoint(x: size.width * 0.34 - CGFloat(index) * unit * 0.13, y: size.height * 0.34)
                pip.fillColor = tint
                pip.strokeColor = ink
                pip.lineWidth = 1
                marker.addChild(pip)
            }
        }
        morningBellLayer.addChild(marker)
    }

    private func refreshPeachBaskets(boss: BossEncounter?) {
        peachBasketLayer.removeAllChildren()
        guard let level = gameModel.level, (level.levelGoal.levelTarget.peachDelivery ?? 0) > 0 else { return }
        let size = gameModel.tileSize
        let tint = AppTheme.peachBasket
        let ink = AppTheme.peachBasketInk
        let radius = min(size.width, size.height) * 0.20
        for basket in level.peachBaskets {
            let highlighted = boss?.markedPeachBasket == basket || boss?.revealsPeachBaskets == true
            let marker = SKShapeNode(rectOf: CGSize(width: size.width * 0.9, height: size.height * 0.9),
                                     cornerRadius: size.width * 0.14)
            marker.name = "peach-basket-\(basket.column)-\(basket.row)"
            marker.position = pointFor(column: basket.column, row: basket.row)
            marker.strokeColor = highlighted ? tint : tint.withAlphaComponent(0.65)
            marker.lineWidth = highlighted ? 2.5 : 1.4
            let badge = SKShapeNode(circleOfRadius: radius)
            badge.position = CGPoint(x: size.width * 0.26, y: -size.height * 0.25)
            badge.fillColor = highlighted ? tint : ink
            badge.strokeColor = tint
            badge.lineWidth = 1
            if highlighted {
                let star = SKLabelNode(fontNamed: "AvenirNext-Heavy")
                star.text = "★"
                star.fontSize = radius * 1.22
                star.fontColor = tint
                star.verticalAlignmentMode = .center
                star.position = CGPoint(x: -size.width * 0.29, y: size.height * 0.28)
                marker.addChild(star)
            }
            let config = UIImage.SymbolConfiguration(pointSize: radius * 1.2, weight: .bold)
            if let image = UIImage(systemName: "basket.fill", withConfiguration: config) {
                let artwork = image.withTintColor(highlighted ? ink : tint, renderingMode: .alwaysOriginal)
                let glyph = SKSpriteNode(texture: SKTexture(image: artwork))
                glyph.size = image.size
                glyph.zPosition = 1
                badge.addChild(glyph)
            }
            marker.addChild(badge)
            peachBasketLayer.addChild(marker)
        }
    }

    private func refreshMeadowMarker(column: Int, row: Int, shielded: Bool) {
        let name = "meadow_\(column)_\(row)"
        let existing = meadowLayer.childNode(withName: name) as? SKShapeNode
        let clears = gameModel.level.meadowLayersAt(column: column, row: row)
        guard clears > 0 else {
            existing?.removeFromParent()
            return
        }
        let marker = existing ?? makeMeadowMarker(name: name, column: column, row: row)
        let tint = shielded ? AppTheme.meadowShield : AppTheme.meadowMint
        marker.strokeColor = tint
        let badge = marker.childNode(withName: "counter") as? SKShapeNode
        badge?.strokeColor = tint
        let count = badge?.childNode(withName: "clears") as? SKLabelNode
        count?.fontColor = tint
        count?.text = "\(clears)"
    }

    private func makeMeadowMarker(name: String, column: Int, row: Int) -> SKShapeNode {
        let size = gameModel.tileSize
        let badgeRadius = min(size.width, size.height) * 0.18
        let marker = SKShapeNode(rectOf: CGSize(width: size.width * 0.9, height: size.height * 0.9),
                                 cornerRadius: size.width * 0.14)
        marker.name = name
        marker.position = pointFor(column: column, row: row)
        marker.lineWidth = 1.6
        let badge = SKShapeNode(circleOfRadius: badgeRadius)
        badge.name = "counter"
        badge.position = CGPoint(x: -size.width * 0.27, y: -size.height * 0.27)
        badge.fillColor = AppTheme.meadowInk
        badge.lineWidth = 0.8
        let count = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        count.name = "clears"
        count.fontSize = badgeRadius * 1.55
        count.verticalAlignmentMode = .center
        badge.addChild(count)
        marker.addChild(badge)
        meadowLayer.addChild(marker)
        return marker
    }

    private func highlightedBossColumn(_ boss: BossEncounter) -> Int? {
        switch boss.configuration.kind {
        case .rabbit, .dragon, .snake: boss.nextAttackLane % gameModel.numColumns
        case .horse: boss.chargeInterrupted ? nil : boss.nextStationColumn
        case .rooster: boss.crowInterrupted ? nil : boss.nextAttackLane % gameModel.numColumns
        case .dog: boss.isGateOpen ? nil : boss.nextAttackLane % gameModel.numColumns
        default: nil
        }
    }

    private func makeJellyNode(name: String, column: Int, row: Int) -> SKShapeNode {
        let node = SKShapeNode(rectOf: CGSize(width: gameModel.tileSize.width * 0.9, height: gameModel.tileSize.height * 0.9), cornerRadius: 6)
        node.name = name
        // Moon blossoms peek out around the tile that sits on them.
        node.strokeColor = UIColor.white.withAlphaComponent(0.7)
        node.lineWidth = 1.5
        // Same depth as the tiles, so sibling order draws it after the board and before symbolsLayer.
        node.zPosition = 0
        node.position = pointFor(column: column, row: row)
        overlayLayer.addChild(node)
        return node
    }

    /// A chocolate blocker just consumed an adjacent candy — swap that tile's texture and
    /// give it a small "grow" pop so the spread reads as an event, not a silent swap.
    private func animateChocolateSpread(_ symbol: Symbol) {
        guard let sprite = symbol.sprite else { return }
        let texture = TileArtwork.texture(for: .chocolate, zodiac: gameModel.zodiac)
        if reduceMotion {
            sprite.texture = texture
            return
        }
        sprite.run(SKAction.sequence([
            SKAction.setTexture(texture),
            SKAction.scale(to: 1.3, duration: 0.12),
            SKAction.scale(to: 1.0, duration: 0.12),
        ]))
    }

    /// The HUD owns the delivery flight; fade the original so we don't fly two gifts.
    private func animateIngredientsCollected(_ symbols: [Symbol]) async {
        await withTaskGroup(of: Void.self) { taskGroup in
            for symbol in symbols {
                guard let sprite = symbol.sprite else { continue }
                taskGroup.addTask { @MainActor in
                    await sprite.run(SKAction.sequence([.fadeOut(withDuration: 0.14), .removeFromParent()]))
                }
            }
        }
        playSound(.chime, volume: 0.55)
    }

    // MARK: - Juice helpers

    /// Quick squash-and-stretch settle used when a tile lands (falling, new tiles, swap arrival).
    private func landingSquash(_ sprite: SKSpriteNode) {
        guard !reduceMotion else { return }
        let squash = SKAction.scaleX(to: 1.10, y: 0.90, duration: 0.06)
        let settle = SKAction.scale(to: 1.0, duration: 0.12)
        settle.timingMode = .easeOut
        sprite.run(SKAction.sequence([squash, settle]), withKey: "landing")
    }

    /// Small camera-shake for big explosions/combos — the board itself kicks.
    func screenShake(magnitude: CGFloat = 6, duration: TimeInterval = 0.28) {
        // Never restart mid-shake: the restart would read an already-offset position as the
        // rest position, so a cascade of big matches walks the board permanently off centre.
        guard !reduceMotion, settingModel.screenShakeEnabled, gameLayer.action(forKey: "screenShake") == nil else { return }
        let originalPosition = gameLayer.position
        let kick = SKAction.customAction(withDuration: duration) { node, elapsed in
            let t = min(1, CGFloat(elapsed) / CGFloat(max(0.01, duration)))
            let envelope = (1 - t) * (1 - t)
            node.position = CGPoint(x: originalPosition.x + sin(t * .pi * 4) * magnitude * envelope,
                                    y: originalPosition.y + sin(t * .pi * 3) * magnitude * 0.45 * envelope)
        }
        gameLayer.run(.sequence([kick, .move(to: originalPosition, duration: 0)]), withKey: "screenShake")
    }
}
