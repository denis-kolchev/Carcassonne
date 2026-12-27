import SwiftUI

struct Board: View {
    let game: Game
    @ObservedObject var session: Session
    @State private var size = 108.0
    @State private var pan = CGSize.zero
    @GestureState private var drag = CGSize.zero
    @State private var hover: Spot?

    private func point(_ x: Int, _ y: Int, in frame: CGSize) -> CGPoint {
        CGPoint(x: frame.width/2 + CGFloat(x - game.gridWidth/2)*size + pan.width + drag.width,
                y: frame.height/2 + CGFloat(y - game.gridHeight/2)*size + pan.height + drag.height)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color(red: 0.06, green: 0.19, blue: 0.17)
                ForEach(game.tiles.indices, id: \.self) { index in
                    let tile = game.tiles[index]
                    tile.image.resizable().frame(width: size, height: size)
                        .position(point(tile.x!, tile.y!, in: geo.size))
                }
                ForEach(game.tilePlacements, id: \.self) { spot in
                    Button { session.send("tile \(spot.x) \(spot.y)") } label: {
                        ZStack {
                            if hover == spot, game.handOfTiles.indices.contains(game.selectedTile) {
                                game.handOfTiles[game.selectedTile].image.resizable().opacity(0.8)
                            } else {
                                RoundedRectangle(cornerRadius: 5).fill(.white.opacity(0.09))
                                Image(systemName: "plus").font(.title2)
                            }
                            RoundedRectangle(cornerRadius: 5).strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5,4]))
                        }.frame(width: size-4, height: size-4).contentShape(Rectangle())
                    }.buttonStyle(.plain).foregroundStyle(.mint)
                        .onHover { hover = $0 ? spot : nil }
                        .accessibilityLabel("Положить тайл \(spot.x), \(spot.y)")
                        .position(point(spot.x, spot.y, in: geo.size))
                }
                ForEach(game.meeples + game.meeplePlacements, id: \.self) { spot in
                    let direction = spot.position ?? "CENTER"
                    let dx = direction.contains("WEST") ? -1.0 : direction.contains("EAST") ? 1.0 : 0
                    let dy = direction.contains("NORTH") ? -1.0 : direction.contains("SOUTH") ? 1.0 : 0
                    Button { session.send("meeple " + direction) } label: {
                        Image(systemName: spot.owner == nil ? "plus" : "person.fill")
                            .font(.system(size: size*0.14, weight: .bold))
                            .frame(width: size*0.27, height: size*0.27)
                            .foregroundStyle(.white)
                            .background(game.players[spot.owner ?? game.activePlayer].tint, in: Circle())
                            .overlay(Circle().stroke(.white, lineWidth: 2)).shadow(radius: 2)
                    }.buttonStyle(.plain).allowsHitTesting(spot.owner == nil)
                        .accessibilityLabel(direction)
                        .offset(x: dx*size/3, y: dy*size/3)
                        .position(point(spot.x, spot.y, in: geo.size))
                }
            }
            .disabled(session.busy || game.over)
            .simultaneousGesture(DragGesture().updating($drag) { value, offset, _ in
                offset = value.translation
            }.onEnded { value in
                pan.width += value.translation.width
                pan.height += value.translation.height
            })
            .clipped()
            .overlay(alignment: .bottomLeading) {
                HStack {
                    Button { pan = .zero; size = 108 } label: { Image(systemName: "scope") }.help("В центр")
                    Image(systemName: "minus")
                    Slider(value: $size, in: 40...190).frame(width: 120)
                    Image(systemName: "plus")
                }.padding(10).background(.regularMaterial, in: Capsule()).padding()
            }
        }
    }
}
