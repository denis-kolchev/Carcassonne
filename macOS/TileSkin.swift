import SwiftUI

enum TileSkin: String, CaseIterable {
    case icons = "Icons", classic = "Classic", atlas = "Atlas", nordic = "Nordic", diorama = "Diorama", maps = "Apple Maps", glass = "Liquid Glass"

    static var supported: [TileSkin] {
        if #available(macOS 26, *) { return allCases }
        return allCases.filter { $0 != .glass }
    }
    static let key = "tileSkin"
    private static let cache = NSCache<NSString, CGImage>()

    func artwork(_ type: String, turns: Int, x: Int = 0, y: Int = 0) -> CGImage? {
        guard self != .classic, let layout = TileArt.layouts[type] else { return nil }
        let variant = self == .nordic ? NordicArt.variant(x, y) : 0
        let key = "\(rawValue)/\(type)/\(turns)/\(variant)" as NSString
        if let image = Self.cache.object(forKey: key) { return image }
        guard let context = CGContext(data: nil, width: 384, height: 384, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.translateBy(x: 0, y: 384)
        context.scaleBy(x: 1, y: -1)
        context.scaleBy(x: 3.84, y: 3.84)
        context.translateBy(x: 50, y: 50)
        context.rotate(by: CGFloat(turns) * .pi / 2)
        context.translateBy(x: -50, y: -50)
        if self == .icons {
            IconArt(c: context, turns: turns).draw(type, layout)
        } else if self == .nordic, let art = NordicArt.shared {
            art.draw(context, type, layout, turns, variant)
        } else {
            TileArt(c: context, skin: self, turns: turns).draw(type, layout)
        }
        guard let image = context.makeImage() else { return nil }
        Self.cache.totalCostLimit = 64 * 1024 * 1024
        Self.cache.setObject(image, forKey: key, cost: image.bytesPerRow * image.height)
        return image
    }
}

struct SkinPicker: View {
    @Binding var selection: TileSkin
    static let sample = [
        ("CastleMini", 0), ("RoadCurve", 3), ("MonasteryRoad", 1),
        ("RoadJunctionSmall", 3), ("RoadCrossLarge", 0), ("RoadCurve", 0),
        ("RoadCurve", 2), ("RoadJunctionSmall", 2), ("RoadCurve", 1)
    ]

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 14) {
            ForEach(TileSkin.supported, id: \.self) { skin in
                Button { selection = skin } label: {
                    VStack {
                        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
                            ForEach(0..<3) { row in
                                GridRow {
                                    ForEach(0..<3) { col in
                                        let item = skin == .glass && row == 0
                                            ? [("CastleEdgeRoad", 1), ("CastleTube", 0), ("CastleEdgeRoad", 2)][col]
                                            : Self.sample[row * 3 + col]
                                        Tile(type: item.0, rotation: Tile.rotations[item.1], x: col, y: row)
                                            .card(skin).frame(width: 44, height: 44)
                                    }
                                }
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .padding(3)
                        .overlay(RoundedRectangle(cornerRadius: 11)
                            .stroke(selection == skin ? Color.accentColor : .clear, lineWidth: 3))
                        HStack {
                            Image(systemName: selection == skin ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(selection == skin ? Color.accentColor : .secondary)
                            Text(skin.rawValue)
                        }
                    }
                }.buttonStyle(.plain).accessibilityLabel(skin.rawValue)
                    .accessibilityAddTraits(selection == skin ? .isSelected : [])
            }
        }.padding(.horizontal)
    }
}
