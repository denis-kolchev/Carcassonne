import SwiftUI

private struct Roof: Shape {
    var facet = false
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: .init(x:rect.minX,y:rect.maxY))
        p.addLine(to:.init(x:rect.midX,y:rect.minY))
        p.addLine(to:.init(x:facet ? rect.midX + rect.width*0.14 : rect.maxX,y:rect.maxY))
        p.closeSubpath()
        return p
    }
}

private struct Lodge: View {
    var tower: Bool
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let r = h * (tower ? 0.39 : 0.46)
            let dark = Color(red:0.31,green:0.16,blue:0.15)
            ZStack(alignment:.top) {
                RoundedRectangle(cornerRadius:w*0.09)
                    .fill(LinearGradient(colors:[.white,Color(red:1,green:0.91,blue:0.71),Color(red:0.89,green:0.60,blue:0.33)],startPoint:.leading,endPoint:.trailing))
                    .frame(width:w*0.8,height:h-r+w*0.08).offset(y:r-w*0.08)
                UnevenRoundedRectangle(topLeadingRadius:w*0.11,topTrailingRadius:w*0.11)
                    .fill(dark.gradient).frame(width:w*0.22,height:w*0.32)
                    .offset(x:-w*0.06,y:h-w*0.32)
                if tower {
                    Capsule().fill(dark).frame(width:w*0.19,height:w*0.31).offset(y:r+w*0.09)
                    Capsule().fill(.white.opacity(0.9)).frame(width:w*0.9,height:w*0.07).offset(y:r+w*0.48)
                } else {
                    Circle().fill(dark).frame(width:w*0.1).offset(x:w*0.22,y:r+w*0.12)
                }
                Roof().fill(LinearGradient(colors:[.orange,Color(red:0.85,green:0.13,blue:0.09)],startPoint:.topLeading,endPoint:.bottomTrailing))
                    .frame(width:w,height:r)
                Color.clear.frame(width:w,height:r)
                    .glassEffect(.clear.tint(.orange.opacity(0.23)),in:Roof(facet:true))
            }.frame(width:w,height:h,alignment:.top)
        }.shadow(color:.brown.opacity(0.27),radius:1,y:1)
    }
}

private struct Orchard: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                Capsule().fill(.brown).frame(width:w*0.075,height:w*0.45).offset(y:w*0.29)
                Ellipse().fill(LinearGradient(colors:[.yellow,.green,.teal],startPoint:.topLeading,endPoint:.bottomTrailing))
                    .frame(width:w*0.68,height:w*0.87).offset(x:w*0.09,y:-w*0.14)
                Circle().fill(Color(red:0.04,green:0.41,blue:0.24)).frame(width:w*0.54).offset(x:-w*0.23,y:w*0.04)
                Color.clear.frame(width:w*0.68,height:w*0.68)
                    .glassEffect(.clear.tint(.green.opacity(0.32)),in:Circle()).offset(x:w*0.16,y:w*0.06)
            }.frame(width:w,height:w)
        }
    }
}

struct IconDetails: View {
    let card: Card
    // One path for the frosted parapet. Exclude the open edges of the tile.
    private var rampart: Path {
        card.town.strokedPath(.init(lineWidth:3.6))
            .intersection(Path(CGRect(x:2,y:2,width:96,height:96)))
    }
    var body: some View {
        GeometryReader { geo in
            content(geo.size.width/100)
        }.allowsHitTesting(false)
    }
    private func content(_ u: CGFloat) -> some View {
            func home(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat, tower:Bool = false) -> some View {
                let h = w * (tower ? 1.78 : 0.94)
                return Lodge(tower:tower).frame(width:w*u,height:h*u).position(x:x*u,y:(y-h/2)*u)
            }
            func trees(_ x:CGFloat,_ y:CGFloat) -> some View {
                ZStack {
                    Orchard().frame(width:10*u,height:10*u).position(x:x*u,y:y*u)
                    Orchard().frame(width:7*u,height:7*u).position(x:(x+6)*u,y:(y+3)*u)
                }
            }
            func town(_ y:CGFloat) -> some View {
                ZStack {
                    home(32,y-4,10)
                    home(66,y-3,11)
                    home(42,y+1,12)
                    home(57,y+2,12)
                    home(49,y,10,tower:true)
                }
            }
            return ZStack {
                if !card.town.isEmpty {
                    let wall = Silhouette(source:rampart)
                    wall.fill(.white.opacity(0.32))
                    Color.clear.glassEffect(.clear.tint(.white.opacity(0.31)),in:wall)
                }
                switch card {
                case .CastleEdgeRoad:
                    town(23)
                    home(76,34,13)
                    home(87,24,9,tower:true)
                    home(88,49,11)
                    home(23,26,7,tower:true)
                    home(53,43,8,tower:true)
                    home(82,66,8,tower:true)
                    trees(18,76)
                    trees(73,84)
                case .CastleTube:
                    town(50)
                    home(14,45,11,tower:true)
                    home(83,44,13)
                    home(26,62,13)
                    home(68,66,11,tower:true)
                    home(49,68,13)
                    ForEach([22,78],id:\.self) { x in
                        home(CGFloat(x),18,7,tower:true)
                        home(CGFloat(x),87,8,tower:true)
                    }
                case .CastleSides,.CastleWallRoad,.CastleWallJunction:
                    town(24)
                    home(24,28,7,tower:true)
                    home(76,28,7,tower:true)
                    if card == .CastleSides {
                        town(91)
                        home(24,77,7,tower:true)
                        home(76,77,7,tower:true)
                        trees(14,51)
                        trees(76,47)
                    } else {
                        trees(17,76)
                        trees(77,82)
                        if card == .CastleWallJunction {
                            home(44,55,11)
                            home(57,57,10)
                            home(50,64,12)
                        }
                    }
                case .MonasteryRoad:
                    trees(17,33)
                    trees(73,69)
                    trees(70,19)
                    home(56,59,30)
                    home(40,59,21,tower:true)
                    Image(systemName:"cross.fill").resizable().scaledToFit()
                        .foregroundStyle(.brown).frame(width:6*u,height:8*u).position(x:40*u,y:19*u)
                }
            }
    }
}
