import SwiftUI

extension DeliveryStationKind {
    var displayName: String {
        switch self {
        case .sun: String(localized: "Sun")
        case .moon: String(localized: "Moon")
        case .cloud: String(localized: "Cloud")
        }
    }

    var systemImage: String {
        switch self {
        case .sun: "sun.max.fill"
        case .moon: "moon.fill"
        case .cloud: "cloud.fill"
        }
    }

    var markerColor: UIColor {
        switch self {
        case .sun: UIColor(hex: 0xFFDA73)
        case .moon: UIColor(hex: 0xDDD0FF)
        case .cloud: UIColor(hex: 0xBDEBF6)
        }
    }
}

struct DeliveryStationBadge: View {
    let kind: DeliveryStationKind
    let size: CGFloat

    var body: some View {
        Image(systemName: kind.systemImage)
            .font(.system(size: size * 0.58, weight: .heavy))
            .foregroundStyle(AppTheme.ink)
            .frame(width: size, height: size)
            .background(Color(kind.markerColor), in: Circle())
            .overlay(Circle().strokeBorder(AppTheme.ink, lineWidth: 1))
            .accessibilityHidden(true)
    }
}
