import SwiftUI

// Shared 100-unit space for the city edge, parapet and towers.
struct WallRoad: View {
    let clear: Bool
    var architecture = false
    private static let rim: Path = {
        var p = Path()
        p.move(to: .zero)
        p.addCurve(to: CGPoint(x:100,y:0), control1: CGPoint(x:34,y:46), control2: CGPoint(x:66,y:46))
        return p
    }()
    private static let parapet = rim.strokedPath(.init(lineWidth:6.2))
    private static let face = parapet.applying(.init(translationX:0,y:-3))
    var card: Card = .CastleWallRoad
    private static let ivory = Color(red:1, green:0.94, blue:0.77)
    private static let honey = Color(red:0.91,green:0.57,blue:0.19)
    private static let cedar = Color(red:0.12,green:0.33,blue:0.26)
    private static let wine = Color(red:0.35,green:0.16,blue:0.14)
    private static let tile = Color(red:0.74,green:0.25,blue:0.15)

    var body: some View {
        ZStack {
            Canvas { c, size in
                c.scaleBy(x:size.width/100,y:size.height/100)
                Self.landscape(&c, card:card)
            }
            // Small-radius lenses exaggerate refraction at tile boundaries.
            // Give the city a single material, with matte walls and opal paths.
            if !card.town.isEmpty {
                let city = Silhouette(source:card.town)
                if !clear {
                    city.fill(LinearGradient(colors:[Self.ivory,Self.honey.opacity(0.88)],
                        startPoint:.topLeading,endPoint:.bottomTrailing))
                }
                Color.clear.glassEffect(clear ? .clear : .regular.tint(.orange.opacity(0.23)), in:city)
                    .opacity(clear ? 0.46 : 0.58)
            }
            if card == .CastleWallRoad || card == .CastleWallJunction {
            if architecture {
                Architecture(junction:card == .CastleWallJunction)
            } else {
                Canvas { c, size in
                    c.scaleBy(x:size.width/100,y:size.height/100)
                    Self.quarter(&c)
                }
                Canvas { c, size in
                    c.scaleBy(x:size.width/100,y:size.height/100)
                    Self.fort(&c)
                }
            }
            }
            if card != .CastleWallRoad {
                District(card:card,projected:architecture)
            }
        }.aspectRatio(1,contentMode:.fit).clipped()
    }

    private static func ramp(_ colors:[Color], _ x: CGFloat,_ y: CGFloat,_ endX: CGFloat,_ endY: CGFloat) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:x,y:y),endPoint:CGPoint(x:endX,y:endY))
    }
    private static func polygon(_ coords: [(CGFloat,CGFloat)]) -> Path {
        var p = Path()
        p.addLines(coords.map { CGPoint(x:$0.0,y:$0.1) })
        p.closeSubpath()
        return p
    }
    private static func rect(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat = 0) -> Path {
        Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r)
    }

    private static func landscape(_ c: inout GraphicsContext, card:Card) {
        let lane = card.road
        let meadow = Color(red:0.65,green:0.81,blue:0.49)
        let mint = Color(red:0.29,green:0.68,blue:0.53)
        c.fill(rect(0,0,100,100),with:ramp([meadow,mint],18,19,79,102))
        var hill = Path()
        hill.move(to:.init(x:0,y:84))
        hill.addCurve(to:.init(x:100,y:58),control1:.init(x:37,y:83),control2:.init(x:61,y:50))
        hill.addLine(to:.init(x:100,y:100))
        hill.addLine(to:.init(x:0,y:100))
        c.fill(hill,with:ramp([ivory.opacity(0.23),mint.opacity(0.1)],52,65,68,98))
        var near = Path()
        near.move(to:.init(x:0,y:66))
        near.addCurve(to:.init(x:100,y:98),control1:.init(x:38,y:66),control2:.init(x:63,y:103))
        near.addLine(to:.init(x:100,y:100))
        near.addLine(to:.init(x:0,y:100))
        c.fill(near,with:ramp([cedar.opacity(0.08),cedar.opacity(0.31)],0,65,20,100))
        c.fill(lane.applying(.init(translationX:0,y:1.1)),with:.color(cedar.opacity(0.18)))
        c.fill(lane,with:ramp([ivory.opacity(0.94),.white.opacity(0.71)],21,42,32,56))
        // One overlapping canopy cluster, with a few outlying cypresses.
        func tree(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ light:Color) {
            c.fill(Path(ellipseIn:.init(x:x-w*0.4,y:y-1.2,width:w*1.4,height:2.5)),with:.color(cedar.opacity(0.2)))
            c.fill(rect(x-0.48,y-4,0.96,4),with:.color(cedar))
            let crown = Path(ellipseIn:.init(x:x-w/2,y:y-h,width:w,height:h-2))
            c.fill(crown,with:ramp([light,cedar],x-w*0.3,y-h,x+w*0.32,y-2))
        }
        func fir(_ x: CGFloat, _ y: CGFloat, _ h: CGFloat) {
            c.fill(rect(x-0.4,y-4,0.8,4),with:.color(cedar))
            for level in 0...2 {
                let k = CGFloat(level), r = h*(0.23-k*0.04), base = y-1-k*h*0.22
                c.fill(polygon([(x-r,base),(x,base-h*0.50),(x+r,base)]),
                       with:ramp([mint,cedar],x-r,base-h*0.25,x+r,base))
            }
        }
        func hedge(_ x:CGFloat,_ y:CGFloat) {
            for (dx,w): (CGFloat,CGFloat) in [(0,4),(3,6),(7,3.5)] {
                let shape = Path(ellipseIn:CGRect(x:x+dx,y:y-w*0.73,width:w,height:w*0.8))
                c.fill(shape,with:ramp([meadow,cedar],x+dx,y-w,x+dx+w,y))
            }
        }
        switch card {
        case .CastleTube:
            hedge(42,15); hedge(57,94)
        case .CastleSides:
            tree(14,55,8,15,mint); tree(20,56,7,10,meadow)
            hedge(22,57); fir(77,56,12); fir(83,57,9)
        case .CastleEdgeRoad:
            fir(14,77,16); fir(21,75,19); fir(26,79,12); hedge(9,80)
            tree(74,85,10,14,meadow); hedge(76,86)
        case .MonasteryRoad:
            for x:CGFloat in [18,23,28] { tree(x,51,4,17,meadow) }
            hedge(13,52); tree(75,36,11,16,mint); tree(81,38,8,11,meadow)
            hedge(66,62); hedge(24,80)
            for x:CGFloat in [68,75,82] {
                for y:CGFloat in [76,83] { tree(x,y,5,7,meadow) }
            }
        case .CastleWallJunction:
            tree(23,78,12,17,mint); hedge(15,79)
            fir(74,83,14); fir(81,84,17); fir(87,85,10)
            hedge(72,66)
        case .CastleWallRoad:
            tree(18,74,6,13,mint); tree(23,74,10,13,meadow)
            tree(13,76,9,11,mint); tree(20,78,8,10,meadow)
            tree(28,77,6,8,meadow)
            tree(78,83,5,14,mint); tree(83,84,4,10,meadow)
        }
    }

    private static func quarter(_ c: inout GraphicsContext) {
        // The roof ridges overlap, leaving a courtyard behind the gate.
        func block(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ rise:CGFloat) {
            c.fill(rect(x,y,w,h),with:ramp([ivory,.orange.opacity(0.52)],x,y,x+w,y+h))
            c.fill(polygon([(x-1,y),(x+2,y-rise),(x+w-3,y-rise),(x+w+1,y)]),with:ramp([.orange,tile],x,y-rise,x+w*0.33,y+1))
            c.fill(polygon([(x+w-3,y-rise),(x+w+1,y),(x+w-4,y)]),with:.color(wine.opacity(0.34)))
            for a in stride(from:x+2,to:x+w-1,by:3.5) {
                c.fill(rect(a,y+1.3,1.1,2.1,0.5),with:.color(wine.opacity(0.64)))
            }
        }
        block(20,9,16,8,4)
        block(58,8,19,9,5)
        block(32,14,14,9,5)
        block(53,16,16,8,4)
        block(41,19,16,10,6)
        c.fill(rect(46,9,7,16),with:ramp([.white,ivory,honey],46,9,54,9))
        c.fill(polygon([(45,9),(49.5,1.2),(54,9)]),with:ramp([.orange,tile,wine],46,4,54,7))
        c.fill(rect(45.5,22,8,1.1),with:.color(ivory))
        c.fill(rect(48,10,1.7,3,0.85),with:.color(wine))
        c.fill(parapet,with:ramp([ivory,honey],0,8,0,37))
        c.fill(face,with:.color(ivory.opacity(0.5)))
    }

    private static func fort(_ c: inout GraphicsContext) {
        func turret(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat) {
            let top = y-w*1.45
            c.fill(rect(x-w/2,top,w,y-top,w*0.19),with:ramp([ivory,.white,ivory,honey],x-w/2,top,x+w/2,top))
            c.fill(rect(x-w*0.1,top+w*0.35,w*0.2,w*0.43,w*0.1),with:.color(wine.opacity(0.82)))
            c.fill(polygon([(x-w*0.64,top+0.5),(x,top-w*0.92),(x+w*0.64,top+0.5)]),with:ramp([.orange,tile,wine],x-w/2,top-2,x+w*0.65,top))
        }
        turret(21,24.5,5.5)
        turret(79,24.5,5.5)
        c.fill(rect(43,27,14,10,1),with:ramp([ivory,honey],44,27,56,37))
        var arch = Path()
        arch.move(to:.init(x:46.8,y:37))
        arch.addLine(to:.init(x:46.8,y:33))
        arch.addArc(center:.init(x:50,y:33),radius:3.2,startAngle:.degrees(180),endAngle:.degrees(360),clockwise:false)
        arch.addLine(to:.init(x:53.2,y:37))
        c.fill(arch,with:ramp([wine,.brown],50,31,50,37))
        turret(42,37,7.5)
        turret(58,37,7.5)
    }
}
