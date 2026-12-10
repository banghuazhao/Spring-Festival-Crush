import SwiftUI

struct BoardScoutingCellView: View {
    let cell: BoardScoutingLayout.Cell
    let size: CGFloat
    let spokenLabel: String
    let readingPriority: Double

    var body: some View {
        ZStack {
            // A transparent backing gives holes a spatial accessibility target while
            // leaving the authored board artwork unchanged.
            Color.clear
            if cell.kind != .empty {
                RoundedRectangle(cornerRadius: size * 0.2)
                    .fill(Color(UIColor(hex: 0x2E4A50)))
                artwork
                if cell.blossomLayers > 0 {
                    RoundedRectangle(cornerRadius: size * 0.2)
                        .stroke(Color(AppTheme.blossom(layers: cell.blossomLayers)), lineWidth: max(1, size * 0.1))
                    Text(verbatim: "\(cell.blossomLayers)")
                        .font(.system(size: size * 0.23, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(width: size * 0.33, height: size * 0.33)
                        .background(Color(AppTheme.blossom(layers: cell.blossomLayers)), in: Circle())
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                }
                if cell.armorLayers > 0 {
                    RoundedRectangle(cornerRadius: size * 0.2)
                        .stroke(AppTheme.festivalGold, lineWidth: max(1.5, size * 0.08))
                        .padding(size * 0.03)
                    RoundedRectangle(cornerRadius: size * 0.15)
                        .stroke(AppTheme.festivalGold.opacity(0.7), lineWidth: 0.8)
                        .padding(size * 0.13)
                }
                if cell.iceLayers > 0 {
                    RoundedRectangle(cornerRadius: size * 0.2)
                        .fill(Color.cyan.opacity(0.25))
                    RoundedRectangle(cornerRadius: size * 0.2)
                        .stroke(Color.cyan, lineWidth: max(1, size * 0.06))
                    Image(systemName: "snowflake")
                        .font(.system(size: size * 0.36, weight: .bold))
                        .foregroundStyle(.white)
                }
                if let station = cell.stationGift {
                    DeliveryStationBadge(kind: station, size: size * 0.42)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                }
                if cell.meadowLayers > 0 {
                    meadowMarker
                }
                if cell.hasPeachBasket {
                    peachBasketMarker
                }
                if cell.morningBellClears > 0 {
                    morningBellMarker
                }
                if let seal = cell.fortuneSeal {
                    fortuneSealMarker(seal)
                }
            }
        }
        .frame(width: size, height: size)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: spokenLabel))
        .accessibilityAddTraits(.isStaticText)
        .accessibilitySortPriority(readingPriority)
        .accessibilityIdentifier("board-scout-row-\(cell.row)-column-\(cell.column)")
    }

    private var meadowMarker: some View {
        let mint = Color(AppTheme.meadowMint)
        return RoundedRectangle(cornerRadius: size * 0.2)
            .strokeBorder(mint, lineWidth: max(1, size * 0.08))
            .overlay(alignment: .bottomLeading) {
                Text(verbatim: "\(cell.meadowLayers)")
                    .font(.system(size: size * 0.29, weight: .heavy, design: .rounded))
                    .foregroundStyle(mint)
                    .frame(width: size * 0.40, height: size * 0.40)
                    .background(Color(AppTheme.meadowInk), in: Circle())
            }
    }

    private var peachBasketMarker: some View {
        let peach = Color(AppTheme.peachBasket)
        return RoundedRectangle(cornerRadius: size * 0.2)
            .strokeBorder(peach, lineWidth: max(1, size * 0.06))
            .overlay(alignment: .bottomTrailing) {
                Image(systemName: "basket.fill")
                    .font(.system(size: size * 0.22, weight: .bold))
                    .foregroundStyle(peach)
                    .frame(width: size * 0.43, height: size * 0.43)
                    .background(Color(AppTheme.peachBasketInk), in: Circle())
            }
    }

    private var morningBellMarker: some View {
        let tint = Color(AppTheme.morningBell)
        return RoundedRectangle(cornerRadius: size * 0.2)
            .strokeBorder(tint, lineWidth: max(1, size * 0.06))
            .overlay(alignment: .bottomLeading) {
                HStack(spacing: size * 0.035) {
                    Image(systemName: "bell.fill")
                    Text(verbatim: "\(cell.morningBellClears)")
                        .monospacedDigit()
                }
                .font(.system(size: size * 0.24, weight: .heavy, design: .rounded))
                .foregroundStyle(tint)
                .frame(width: size * 0.57, height: size * 0.35)
                .background(Color(AppTheme.morningBellInk), in: Capsule())
            }
    }

    private func fortuneSealMarker(_ seal: BoardScoutingLayout.FortuneSeal) -> some View {
        let isFirst = seal.stepNumber == 1
        let tint = Color(AppTheme.fortunePathGold)
        let ink = Color(AppTheme.fortunePathInk)
        return RoundedRectangle(cornerRadius: size * 0.2)
            .strokeBorder(tint.opacity(isFirst ? 1 : 0.65), lineWidth: max(1, size * (isFirst ? 0.09 : 0.05)))
            .overlay {
                HStack(spacing: size * 0.06) {
                    Text(verbatim: "\(seal.stepNumber)")
                        .monospacedDigit()
                    Image(systemName: seal.nextArrow ?? "gift.fill")
                }
                .font(.system(size: size * 0.26, weight: .heavy, design: .rounded))
                .foregroundStyle(isFirst ? ink : tint)
                .frame(width: size * 0.8, height: size * 0.52)
                .background(isFirst ? tint : ink, in: Capsule())
            }
    }

    @ViewBuilder
    private var artwork: some View {
        switch cell.kind {
        case .empty:
            EmptyView()
        case .normal:
            Circle()
                .fill(AppTheme.creamHighlight.opacity(0.5))
                .frame(width: size * 0.16, height: size * 0.16)
        case .lock:
            PictoTile(asset: "LockTile", size: size)
        case .doubleLock:
            PictoTile(asset: "LockTile", overlay: .lockStrength(2), size: size)
        case .vaultLock:
            PictoTile(asset: "LockTile", overlay: .lockStrength(3), size: size)
        case .five:
            PictoTile(asset: "FiveTile", size: size)
        case .lightning:
            PictoTile(asset: "LightningTile", size: size)
        case .enhanced:
            PictoTile(asset: "firecracker", overlay: .enhanced, size: size)
        case .chocolate:
            Text(verbatim: "🍫")
                .font(.system(size: size * 0.68))
        case .ingredient:
            Text(verbatim: cell.hasPeach ? "🍑" : "🎁")
                .font(.system(size: size * 0.68))
        }
    }
}
