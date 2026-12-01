import SpriteKit

extension GameScene {
    /// Gifts deliver only at absolute row zero. A higher ledge or board hole has no exit.
    /// These static decorations stay outside the board crop and never receive input.
    func refreshDeliveryExits() {
        deliveryExitLayer.removeAllChildren()
        guard let level = gameModel.level else { return }
        let checkpoint = level.boss.flatMap { boss in
            boss.health > 0 && !boss.chargeInterrupted ? boss.nextStationColumn : nil
        }
        let stationRadius = max(6, min(10, gameModel.tileSize.width * 0.24))
        for (column, kind) in level.deliveryStations {
            let marker = stationBadge(kind, radius: stationRadius, checkpoint: checkpoint == column)
            marker.name = "delivery-station-\(column)"
            marker.position = CGPoint(x: pointFor(column: column, row: 0).x, y: -9)
            deliveryExitLayer.addChild(marker)
        }
        guard (level.levelGoal.levelTarget.ingredient ?? 0) > 0 else { return }
        let width = min(18, gameModel.tileSize.width * 0.5)
        for column in 0..<level.numColumns {
            guard level.deliveryStations[column] == nil else { continue }
            guard let tile = level.tileAt(column: column, row: 0), tile.type != .empty else { continue }
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 0, y: 2))
            path.addLine(to: CGPoint(x: 0, y: -2))
            path.move(to: CGPoint(x: -3, y: 0))
            path.addLine(to: CGPoint(x: 0, y: -3))
            path.addLine(to: CGPoint(x: 3, y: 0))
            path.move(to: CGPoint(x: -width / 2, y: -5))
            path.addLine(to: CGPoint(x: width / 2, y: -5))
            let marker = SKShapeNode(path: path)
            marker.name = "delivery-exit-\(column)"
            marker.position = CGPoint(x: pointFor(column: column, row: 0).x, y: -5)
            marker.strokeColor = UIColor(hex: 0xFFE4A3)
            marker.fillColor = .clear
            marker.lineWidth = 1.8
            marker.lineCap = .round
            marker.isUserInteractionEnabled = false
            deliveryExitLayer.addChild(marker)
        }
    }

    func addStationBadge(to sprite: SKSpriteNode, for symbol: Symbol) {
        guard let kind = symbol.deliveryStation else { return }
        let radius = max(4.5, min(9, sprite.size.width * 0.19))
        let badge = stationBadge(kind, radius: radius)
        badge.name = "station-gift-badge"
        badge.position = CGPoint(x: sprite.size.width * 0.25, y: -sprite.size.height * 0.24)
        badge.zPosition = 20
        sprite.addChild(badge)
    }

    private func stationBadge(_ kind: DeliveryStationKind, radius: CGFloat, checkpoint: Bool = false) -> SKShapeNode {
        let ink = UIColor(hex: 0x292130)
        let badge = SKShapeNode(circleOfRadius: radius)
        badge.fillColor = kind.markerColor
        badge.strokeColor = checkpoint ? .white : ink
        badge.lineWidth = checkpoint ? 2.5 : 1.5
        badge.isUserInteractionEnabled = false
        let config = UIImage.SymbolConfiguration(pointSize: radius * 1.15, weight: .bold)
        if let image = UIImage(systemName: kind.systemImage, withConfiguration: config) {
            let glyph = SKSpriteNode(texture: SKTexture(image: image.withTintColor(ink, renderingMode: .alwaysOriginal)))
            glyph.size = image.size
            glyph.zPosition = 1
            badge.addChild(glyph)
        }
        return badge
    }
}
