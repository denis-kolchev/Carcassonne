import SwiftUI

// City edges share the same endpoints, leaving fields between independent caps.
struct CityShape: Shape {
    let type: String
    let turns: Int

    func path(in rect: CGRect) -> Path {
        var result = Path()
        func add(_ shape: Path, side: Int = 0) {
            let transform = CGAffineTransform(translationX: rect.midX, y: rect.midY)
                .scaledBy(x: rect.width / 100, y: rect.height / 100)
                .rotated(by: CGFloat(turns + side) * .pi / 2)
                .translatedBy(x: -50, y: -50)
            result.addPath(shape, transform: transform)
        }
        var p = Path()
        func line(_ x: CGFloat, _ y: CGFloat) { p.addLine(to: CGPoint(x: x, y: y)) }
        func curve(_ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat) {
            p.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: a, y: b), control2: CGPoint(x: c, y: d))
        }
        p.move(to: CGPoint(x: 12, y: 0))
        switch type {
        case "CastleCenter", "MonasteryCastle":
            return RoundedRectangle(cornerRadius: rect.width * 0.12).path(in: rect)
        case "CastleCenterEntry", "CastleCenterSide":
            line(88, 0)
            curve(100, 12, 95, 0, 100, 5)
            line(100, 88)
            curve(50, 57, 81, 88, 79, 57)
            curve(0, 88, 21, 57, 19, 88)
            line(0, 12)
            curve(12, 0, 0, 5, 5, 0)
        case "CastleEdge", "CastleEdgeRoad":
            line(88, 0)
            curve(100, 12, 95, 0, 100, 5)
            line(100, 88)
            curve(12, 0, 50, 88, 12, 50)
        case "CastleTube", "CastleTubeEntry", "CastleTubeEntries":
            p = Path()
            p.move(to: CGPoint(x: 0, y: 12))
            curve(50, 30, 21, 12, 27, 30)
            curve(100, 12, 73, 30, 79, 12)
            line(100, 88)
            curve(50, 70, 79, 88, 73, 70)
            curve(0, 88, 27, 70, 21, 88)
        case "CastleMini":
            add(Path(ellipseIn: CGRect(x: 23, y: 23, width: 54, height: 54)))
            return result
        case "CastleCenterSides":
            p = Path()
            p.move(to: CGPoint(x: 12, y: 100))
            curve(50, 24, 12, 64, 16, 24)
            curve(88, 100, 84, 24, 88, 64)
        default:
            line(88, 0)
            curve(50, 26, 84, 16, 71, 26)
            curve(12, 0, 29, 26, 16, 16)
            p.closeSubpath()
            for (side, edge) in (TileArt.layouts[type] ?? "").enumerated() where edge == "C" {
                add(p, side: side)
            }
            return result
        }
        p.closeSubpath()
        add(p)
        return result
    }
}

@available(macOS 26, *)
struct GlassCity: View {
    let tile: Tile

    var body: some View {
        let type = tile.type
        let turns = Tile.rotations.firstIndex(of: tile.rotation) ?? 0
        let city = CityShape(type: type, turns: turns)
        if type.hasPrefix("Castle") || type == "MonasteryCastle" {
            Color.clear.glassEffect(.regular.tint(.indigo.opacity(0.48)), in: city)
        }
    }
}

struct TileSymbols: View {
    let tile: Tile

    var body: some View {
        let type = tile.type
        let turns = Tile.rotations.firstIndex(of: tile.rotation) ?? 0
        ZStack {
            if type.hasPrefix("Monastery") || type == "RoadEnd" || type.contains("Junction") || type == "CastleMini" {
                let symbol = type.hasPrefix("Monastery") ? "building.columns.fill" :
                    type == "CastleMini" ? "shield.fill" : "house.fill"
                Image(systemName: symbol).resizable().scaledToFit()
                    .foregroundStyle(.white).scaleEffect(type.hasPrefix("Monastery") ? 0.32 : 0.17)
            }
            if ["CastleCenter", "CastleCenterEntry", "CastleCenterSide", "MonasteryCastle"].contains(type) {
                GeometryReader { geo in
                    let width = geo.size.width
                    Image(systemName: "shield.lefthalf.filled").resizable().scaledToFit()
                        .foregroundStyle(.white).frame(width: width * 0.17, height: width * 0.2)
                        .position(x: width * [0.72, 0.71, 0.28, 0.29][turns],
                                  y: width * [0.29, 0.72, 0.71, 0.28][turns])
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

extension Tile {
    func card(_ skin: TileSkin, at spot: Spot? = nil) -> some View {
        image(skin, at: spot).resizable().overlay {
            if #available(macOS 26, *), skin == .glass {
                GlassCity(tile: self)
                TileSymbols(tile: self)
            }
        }
    }
}
