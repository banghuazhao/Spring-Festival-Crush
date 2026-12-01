import SwiftUI

/// Proportional spacing keeps even rectangular authored maps inside the proposed width.
struct BoardScoutingGridView: View {
    let layout: BoardScoutingLayout
    private let spacingFraction: CGFloat = 0.08
    private var widthUnits: CGFloat { CGFloat(layout.columns) + CGFloat(layout.columns - 1) * spacingFraction }
    private var showsExitRow: Bool { !layout.exitColumns.isEmpty || !layout.stations.isEmpty }
    private var heightUnits: CGFloat {
        CGFloat(layout.rows) + CGFloat(layout.rows - 1) * spacingFraction
            + (showsExitRow ? spacingFraction + 0.45 : 0)
    }

    var body: some View {
        GeometryReader { geometry in
            let cellSize = max(0, geometry.size.width / widthUnits)
            let accessibility = BoardScoutingAccessibility(layout: layout)
            VStack(spacing: cellSize * spacingFraction) {
                ForEach((0..<layout.rows).reversed(), id: \.self) { row in
                    HStack(spacing: cellSize * spacingFraction) {
                        ForEach(0..<layout.columns, id: \.self) { column in
                            if let cell = layout.cell(column: column, row: row) {
                                BoardScoutingCellView(
                                    cell: cell, size: cellSize,
                                    spokenLabel: accessibility.label(column: column, row: row) ?? "",
                                    readingPriority: accessibility.sortPriority(column: column, row: row)
                                )
                            }
                        }
                    }
                }
                if showsExitRow {
                    HStack(spacing: cellSize * spacingFraction) {
                        ForEach(0..<layout.columns, id: \.self) { column in
                            Group {
                                if let station = layout.stations[column] {
                                    DeliveryStationBadge(kind: station, size: cellSize * 0.44)
                                } else if layout.exitColumns.contains(column) {
                                    Image(systemName: "arrow.down.to.line")
                                        .font(.system(size: cellSize * 0.34, weight: .heavy))
                                        .foregroundStyle(AppTheme.festivalGoldDark)
                                } else {
                                    Color.clear
                                }
                            }
                                .frame(width: cellSize, height: cellSize * 0.45)
                                .accessibilityHidden(true)
                        }
                    }
                }
            }
        }
        .aspectRatio(widthUnits / heightUnits, contentMode: .fit)
        .frame(maxWidth: min(280, widthUnits * 34))
    }
}
