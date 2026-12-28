import SwiftUI

struct BoardFit {
    let size: CGFloat
    let center: CGPoint

    init(bounds: CGRect, placements: [Spot] = [], frame: CGSize) {
        let visible = placements.reduce(bounds) { rect, spot in
            rect.union(CGRect(x: CGFloat(spot.x) - 0.5, y: CGFloat(spot.y) - 0.5, width: 1, height: 1))
        }
        center = CGPoint(x: visible.midX, y: visible.midY)
        let width = max(1, frame.width - 16) / visible.width
        let height = max(1, frame.height - 16) / visible.height
        size = min(190, width, height)
    }
}

struct Board: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("roundedTileCorners") private var roundedCorners = true
    @State private var scoreVisible = false
    @AppStorage(TileSkin.key) private var skin = TileSkin.icons
    let game: Game
    @ObservedObject var session: Session
    @AppStorage("automaticBoardFit") private var automatic = false
    @State private var manualSize: CGFloat = 108
    @State private var pan = CGSize.zero
    @GestureState private var drag = CGSize.zero
    @State private var hover: Spot?

    private var tileBounds: CGRect {
        game.tiles.reduce(CGRect.null) { bounds, tile in
            guard let x = tile.x, let y = tile.y else { return bounds }
            return bounds.union(CGRect(x: CGFloat(x) - 0.5, y: CGFloat(y) - 0.5, width: 1, height: 1))
        }
    }

    var body: some View {
        GeometryReader { geo in
            let origin = CGPoint(x: game.gridWidth / 2, y: game.gridHeight / 2)
            let fit = BoardFit(bounds: tileBounds, placements: game.tilePlacements, frame: geo.size)
            let size = automatic ? fit.size : manualSize
            let center = automatic && !game.tiles.isEmpty ? fit.center : origin
            let offset = automatic ? CGSize.zero : CGSize(width: pan.width + drag.width, height: pan.height + drag.height)
            let point: (Int, Int) -> CGPoint = { x, y in
                CGPoint(x: geo.size.width / 2 + (CGFloat(x) - center.x) * size + offset.width,
                        y: geo.size.height / 2 + (CGFloat(y) - center.y) * size + offset.height)
            }
            ZStack {
                Color(red: 0.06, green: 0.19, blue: 0.17)
                let occupied = Set(game.tiles.map { TilePosition(x: $0.x!, y: $0.y!) })
                ForEach(game.tiles, id: \.boardID) { tile in
                    PlacedTileCard(tile: tile, skin: skin, size: size,
                                   corners: TileCorners(position: tile.boardID, occupied: occupied),
                                   rounded: roundedCorners)
                        .position(point(tile.x!, tile.y!))
                }
                ForEach(game.tilePlacements, id: \.self) { spot in
                    Button { session.send("tile \(spot.x) \(spot.y)") } label: {
                        ZStack {
                            if hover == spot, game.handOfTiles.indices.contains(game.selectedTile) {
                                game.handOfTiles[game.selectedTile].card(skin, at: spot).opacity(skin == .glass ? 1 : 0.8)
                            } else {
                                RoundedRectangle(cornerRadius: 5).fill(.white.opacity(0.09))
                                Image(systemName: "plus").font(.title2)
                            }
                            RoundedRectangle(cornerRadius: 5).strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5,4]))
                        }.frame(width: size-4, height: size-4).contentShape(Rectangle())
                    }.buttonStyle(.plain).foregroundStyle(.mint)
                        .onHover { hover = $0 ? spot : nil }
                        .accessibilityLabel("Положить тайл \(spot.x), \(spot.y)")
                        .position(point(spot.x, spot.y))
                }
                ForEach(game.meeples + game.meeplePlacements, id: \.self) { spot in
                    let terrain = spot.terrain ?? .other
                    let direction = spot.position ?? "CENTER"
                    let dx = direction.contains("WEST") ? -1.0 : direction.contains("EAST") ? 1.0 : 0
                    let dy = direction.contains("NORTH") ? -1.0 : direction.contains("SOUTH") ? 1.0 : 0
                    Button { session.send("meeple " + direction) } label: {
                        Group {
                            if let icon = terrain.icon {
                                Image(nsImage: icon).renderingMode(.template).resizable().scaledToFit()
                            } else {
                                Image(systemName: "person.fill").resizable().scaledToFit()
                            }
                        }
                            .foregroundStyle(.white)
                            .frame(width: size*0.19, height: size*0.19)
                            .frame(width: size*0.30, height: size*0.30)
                            .background(game.players[spot.owner ?? game.activePlayer].tint, in: Circle())
                            .overlay(Circle().stroke(.white, lineWidth: spot.owner == nil ? 2 : 0)).shadow(radius: 2)
                    }.buttonStyle(.plain).allowsHitTesting(spot.owner == nil)
                        .help(terrain.role)
                        .accessibilityLabel("\(terrain.role), \(direction)")
                        .offset(x: dx*size/3, y: dy*size/3)
                        .position(point(spot.x, spot.y))
                }
            }
            .overlay {
                if let notice = session.scoreQueue.first {
                    scoreOverlay(notice, size: size, frame: geo.size, point: point)
                        .allowsHitTesting(false)
                }
            }
            .task(id: session.scoreQueue.first?.id) {
                guard let id = session.scoreQueue.first?.id else { return }
                scoreVisible = false
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.35)) { scoreVisible = true }
                do {
                    try await Task.sleep(for: .seconds(2.1))
                    withAnimation(reduceMotion ? nil : .easeIn(duration: 0.3)) { scoreVisible = false }
                    try await Task.sleep(for: .seconds(0.35))
                    if session.scoreQueue.first?.id == id { session.scoreQueue.removeFirst() }
                } catch { }
            }
            .disabled(session.busy || game.over)
            .simultaneousGesture(DragGesture().updating($drag) { value, offset, _ in
                if !automatic { offset = value.translation }
            }.onEnded { value in
                guard !automatic else { return }
                pan.width += value.translation.width
                pan.height += value.translation.height
            })
            .clipped()
            .overlay(alignment: .bottomLeading) {
                if !automatic { manualControls }
            }
            .toolbar {
                ToolbarItem {
                    Toggle(isOn: $automatic) {
                        Label("Авто", systemImage: "viewfinder")
                    }
                    .labelStyle(.titleAndIcon)
                    .toggleStyle(.button)
                    .help(automatic ? "Вернуть ручной масштаб и положение" : "Держать всё поле в центре окна")
                }
            }
        }
    }

    private func scoreOverlay(_ notice: ScoreNotice, size: CGFloat, frame: CGSize,
                              point: @escaping (Int, Int) -> CGPoint) -> some View {
        let spots = notice.event.spots
        let source = spots.first.map { point($0.x, $0.y) } ?? .zero
        let anchor = CGPoint(x: min(max(140, source.x), max(140, frame.width - 140)),
                             y: min(max(90, source.y), max(90, frame.height - 70)))
        return ZStack {
            ForEach(spots, id: \.self) { spot in
                RoundedRectangle(cornerRadius: 8)
                    .fill(notice.player.tint.opacity(0.25))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(0.9), lineWidth: 3))
                    .frame(width: size - 4, height: size - 4)
                    .position(point(spot.x, spot.y))
            }
            VStack(spacing: 3) {
                Text("+\(notice.event.points)").font(.system(size: 28, weight: .bold, design: .rounded))
                Text("\(notice.player.name) · \(notice.event.terrain.scoreTitle)").font(.callout.weight(.semibold))
            }
            .foregroundStyle(.white).padding(12)
            .background(notice.player.tint.gradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(radius: 8)
            .offset(y: reduceMotion ? 0 : (scoreVisible ? -22 : 0))
            .position(anchor)
        }
        .opacity(scoreVisible ? 1 : 0)
        .accessibilityElement(children: .combine)
    }

    private var manualControls: some View {
        HStack {
            Button { pan = .zero; manualSize = 108 } label: { Image(systemName: "scope") }.help("В центр")
            Image(systemName: "minus")
            Slider(value: $manualSize, in: 40...190).frame(width: 120)
            Image(systemName: "plus")
        }.padding(10).background(.regularMaterial, in: Capsule()).padding()
    }
}

struct TilePosition: Hashable {
    let x, y: Int
}

extension Tile {
    var boardID: TilePosition { TilePosition(x: x ?? 0, y: y ?? 0) }
}

struct TileCorners {
    let topLeft, topRight, bottomLeft, bottomRight: Bool

    init(position: TilePosition, occupied: Set<TilePosition>) {
        let north = occupied.contains(TilePosition(x: position.x, y: position.y - 1))
        let south = occupied.contains(TilePosition(x: position.x, y: position.y + 1))
        let west = occupied.contains(TilePosition(x: position.x - 1, y: position.y))
        let east = occupied.contains(TilePosition(x: position.x + 1, y: position.y))
        topLeft = !north && !west
        topRight = !north && !east
        bottomLeft = !south && !west
        bottomRight = !south && !east
    }

    func shape(radius: CGFloat) -> UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: topLeft ? radius : 0,
                               bottomLeadingRadius: bottomLeft ? radius : 0,
                               bottomTrailingRadius: bottomRight ? radius : 0,
                               topTrailingRadius: topRight ? radius : 0, style: .continuous)
    }
}

private struct PlacedTileCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false
    let tile: Tile
    let skin: TileSkin
    let size: CGFloat
    let corners: TileCorners
    let rounded: Bool

    var body: some View {
        tile.card(skin)
            .frame(width: size, height: size)
            .clipShape(corners.shape(radius: rounded ? size * 0.15 : 0))
            .scaleEffect(appeared || reduceMotion ? 1 : 0.75)
            .opacity(appeared ? 1 : 0)
            .onAppear {
                withAnimation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.78)) {
                    appeared = true
                }
            }
    }
}

extension Terrain {
    var scoreTitle: String {
        switch self {
        case .castle: "Город"
        case .road: "Дорога"
        case .fields: "Поле"
        case .monastery: "Монастырь"
        case .other: "Объект"
        }
    }
}
