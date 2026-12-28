import SwiftUI

// Ground coordinates use the same 100-unit grid as WallRoad.
struct Architecture: View {
    private struct Tower {
        let x, width, height: CGFloat
        var y: CGFloat { edge(x) }
        var shell: Path {
            Path(roundedRect: CGRect(x:x-width/2,y:y-height,width:width,height:height+1.3),
                 cornerSize:CGSize(width:width/2,height:1.6))
        }
    }
    private static let towers = [
        Tower(x:19,width:5.3,height:8), Tower(x:35,width:7,height:11),
        Tower(x:60,width:6.3,height:9), Tower(x:80,width:5.2,height:7.8)
    ]
    private static func edge(_ x: CGFloat) -> CGFloat {
        138 * (x/100) * (1-x/100)
    }
    private static func band(_ top: CGFloat,_ bottom: CGFloat) -> Path {
        var p = Path()
        p.move(to:.init(x:0,y:top))
        p.addQuadCurve(to:.init(x:100,y:top),control:.init(x:50,y:69+top))
        p.addLine(to:.init(x:100,y:bottom))
        p.addQuadCurve(to:.init(x:0,y:bottom),control:.init(x:50,y:69+bottom))
        p.closeSubpath()
        return p
    }
    let junction: Bool
    private static let pearl = Color(red:1,green:0.95,blue:0.82)
    private static let sand = Color(red:0.81,green:0.60,blue:0.41)
    private static let shade = Color(red:0.33,green:0.22,blue:0.21)
    private static let clay = Color(red:0.71,green:0.32,blue:0.23)
    private static let apricot = Color(red:0.99,green:0.66,blue:0.38)

    var body: some View {
        ZStack {
            Canvas { c,s in
                c.scaleBy(x:s.width/100,y:s.height/100)
                Self.village(&c,junction:junction)
                Self.curtain(&c)
            }

            Canvas { c,s in
                c.scaleBy(x:s.width/100,y:s.height/100)
                Self.crowns(&c)
            }
        }
    }
    private static func gradient(_ colors:[Color],_ a:CGPoint,_ b:CGPoint) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors:colors),startPoint:a,endPoint:b)
    }
    private static func panel(_ pts:[CGPoint]) -> Path {
        var p = Path()
        p.addLines(pts)
        p.closeSubpath()
        return p
    }
    private static func slot(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat) -> Path {
        Path(roundedRect:CGRect(x:x-w/2,y:y,width:w,height:h),cornerRadius:w/2)
    }
    private static func village(_ c: inout GraphicsContext, junction: Bool) {
        if junction {
            house(&c,30,12,13,7,6,21,.arcade)
            house(&c,40,15,9,7,8,-18,.keep)
            house(&c,63,13,16,6,4,-12,.cottage)
            house(&c,56,21,14,8,6,17,.timber)
            return
        }
        // Rotate each footprint on the same plane, then project the verticals.
        house(&c,26,10,11,6,4,-24)
        house(&c,62,9,12,6,4.2,17)
        house(&c,72,12,8,5,4.4,-34)
        house(&c,35,15,12,7,5,22,.timber)
        house(&c,49,16,8,8,8.6,-21,.keep)
        house(&c,61,18,10,7,5.4,-24)
        house(&c,43,22,12,6,4.3,13,.arcade)
    }
    enum Kind { case cottage, arcade, keep, timber }
    static func house(_ c: inout GraphicsContext,_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ depth:CGFloat,_ h:CGFloat,_ angle:CGFloat,_ kind:Kind = .cottage) {
            let a = angle * .pi/180
            func v(_ i:CGFloat,_ j:CGFloat,_ z:CGFloat) -> CGPoint {
                let u = (i-0.5)*w, d = (j-0.5)*depth
                return .init(x:x+u*cos(a)-d*sin(a),y:y+0.62*(u*sin(a)+d*cos(a))-z)
            }
            let end: CGFloat = angle > 0 ? 1 : 0
            let e = h+depth*0.44
            let body = panel([v(0,1,0),v(1,1,0),v(1,1,h),v(0,1,h)])
            let gable = panel([v(end,0,0),v(end,1,0),v(end,1,h),v(end,0.5,e),v(end,0,h)])
            let roof = panel([v(-0.06,1.08,h),v(1.06,1.08,h),v(1.06,0.5,e),v(-0.06,0.5,e)])
            let rear = panel([v(-0.06,-0.08,h),v(1.06,-0.08,h),v(1.06,0.5,e),v(-0.06,0.5,e)])
            let footprint = panel([v(0,0,0),v(1,0,0),v(1,1,0),v(0,1,0)])
            c.drawLayer { shadow in
                shadow.addFilter(.blur(radius:0.85))
                shadow.translateBy(x:1.25,y:1.4)
                shadow.fill(footprint,with:.color(shade.opacity(0.38)))
            }
            c.fill(body,with:gradient([sand,pearl],v(0,1,h),v(0,1,0)))
            c.fill(gable,with:gradient(end == 1 ? [sand,shade.opacity(0.72)] : [pearl,sand],v(end,0,h),v(end,1,0)))
            let timber = Color(red:0.44,green:0.27,blue:0.18)
            func beam(_ a:CGPoint,_ b:CGPoint) {
                var p = Path()
                p.move(to:a); p.addLine(to:b)
                c.stroke(p,with:.color(timber.opacity(0.72)),lineWidth:0.48)
            }
            if kind == .timber {
                beam(v(0,1,h*0.47),v(1,1,h*0.47))
                for i:CGFloat in [0,0.5,1] { beam(v(i,1,0),v(i,1,h)) }
                beam(v(0,1,0),v(0.5,1,h*0.47))
            }
            let count = kind == .arcade ? max(3,Int(w/4)) : (w < 10 ? 1 : 2)
            for i in 0..<count {
                let t = (CGFloat(i)+0.5)/CGFloat(count)
                let pt = v(t,1,h*0.78)
                if kind == .arcade {
                    let r = w*0.34/CGFloat(count)
                    var arch = Path(roundedRect:.init(x:pt.x-r,y:pt.y,width:2*r,height:h*0.78+r),cornerRadius:r)
                    arch = arch.intersection(body)
                    c.fill(arch,with:gradient([shade,sand],pt,v(t,1,0)))
                } else {
                    c.fill(slot(pt.x,pt.y,1.1,min(2,h*0.34)),with:.color(shade.opacity(0.73)))
                }
            }
            if kind == .keep {
                let apex = v(0.5,0.5,h+depth*0.79)
                let left = v(-0.09,1.09,h), right = v(1.09,1.09,h)
                let slate = Color(red:0.23,green:0.34,blue:0.37)
                c.fill(panel([left,right,apex]),with:gradient([.mint.opacity(0.68),slate],apex,right))
                c.fill(panel([v(end,0,h),end == 1 ? right : left,apex]),with:.color(slate))
                beam(v(0,1,h*0.38),v(1,1,h*0.38))
                c.fill(slot(v(0.5,1,0).x,v(0.5,1,h*0.32).y,1.9,h*0.32),with:.color(shade))
            } else {
                c.fill(rear,with:.color(clay))
                let palette = kind == .timber ? [sand,timber] : [apricot,clay]
                c.fill(roof,with:gradient(palette,v(0,0.5,e),v(0.3,1,h)))
                if kind == .cottage {
                    let p = v(0.72,0.66,e)
                    c.fill(slot(p.x,p.y-1.4,1.45,3.1),with:.color(timber))
                }
            }
    }
    private static func curtain(_ c: inout GraphicsContext) {
        c.drawLayer { shadow in
            shadow.addFilter(.blur(radius:0.95))
            shadow.translateBy(x:0.9,y:1.35)
            shadow.fill(band(-4,0),with:.color(shade.opacity(0.32)))
        }
        c.fill(band(-6,0),with:gradient([pearl,sand,pearl,sand],.init(x:15,y:0),.init(x:87,y:0)))
        c.fill(band(-7,-4.3),with:.color(pearl.opacity(0.74)))
        for x: CGFloat in [10,14,24,28,32,39,43,47,51,55,65,69,73,76,85,89] {
            let y = edge(x)
            c.fill(slot(x,y-8,2.2,3),with:.color(pearl))
        }
        for x: CGFloat in [26,41,55,70] {
            let y = edge(x)
            c.fill(panel([.init(x:x-0.8,y:y-4.8),.init(x:x+0.8,y:y-4.8),.init(x:x+1.6,y:y+0.5),.init(x:x-1.2,y:y+0.5)]),
                   with:gradient([pearl,sand],.init(x:x-1,y:y),.init(x:x+1,y:y)))
        }
        for t in towers {
            let a = CGPoint(x:t.x-t.width/2,y:t.y)
            let b = CGPoint(x:t.x+t.width/2,y:t.y)
            c.fill(t.shell,with:gradient([sand,pearl,pearl.opacity(0.76),sand],a,b))
        }
    }
    private static func crowns(_ c: inout GraphicsContext) {
        for t in towers {
            let x = t.x, y = t.y-t.height, r = t.width*0.63
            var roof = Path()
            roof.move(to:.init(x:x-r,y:y))
            roof.addQuadCurve(to:.init(x:x+r,y:y),control:.init(x:x,y:y+r*0.78))
            roof.addLine(to:.init(x:x,y:y-r*1.45))
            roof.closeSubpath()
            c.fill(roof,with:gradient([apricot,clay,shade],.init(x:x-r,y:y-1),.init(x:x+r,y:y)))
            c.fill(slot(x-0.3,y+2.5,1.15,2.25),with:.color(shade.opacity(0.73)))
        }
        let gate = Path(roundedRect:CGRect(x:45,y:28,width:6.3,height:6.5),cornerRadius:0.8)
        c.fill(gate,with:gradient([pearl,sand],.init(x:45,y:28),.init(x:51,y:30)))
        var opening = Path()
        opening.move(to:.init(x:46.4,y:34.5))
        opening.addLine(to:.init(x:46.4,y:32))
        opening.addCurve(to:.init(x:50,y:32),control1:.init(x:46.4,y:29.3),control2:.init(x:50,y:29.3))
        opening.addLine(to:.init(x:50,y:34.5))
        c.fill(opening,with:gradient([shade,sand],.init(x:48,y:30),.init(x:48,y:35)))
    }
}

// Additional districts in the six-card comparison.
struct District: View {
    let card: Card
    let projected: Bool

    private var walls: Path {
        guard card != .CastleWallJunction && card != .MonasteryRoad else { return Path() }
        let inset: CGFloat = 2.6
        return card.town.strokedPath(.init(lineWidth:5))
            .intersection(Path(CGRect(x:inset,y:inset,width:100-2*inset,height:100-2*inset)))
    }

    var body: some View {
        ZStack {
            Canvas { c,s in
                c.scaleBy(x:s.width/100,y:s.height/100)
                c.fill(walls.applying(.init(translationX:0,y:1.5)),with:.color(.brown.opacity(0.38)))
                c.fill(walls,with:.color(Color(red:0.88,green:0.72,blue:0.51)))
                c.fill(walls.applying(.init(translationX:0,y:-1.8)),with:.color(Color(red:1,green:0.94,blue:0.78)))
            }

            Canvas { c,s in
                c.scaleBy(x:s.width/100,y:s.height/100)
                draw(&c)
            }
        }
    }

    private func draw(_ c: inout GraphicsContext) {
        func block(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ a:CGFloat,_ kind:Architecture.Kind = .cottage) {
            let d = w*0.62
            if projected {
                Architecture.house(&c,x,y,w,d,h,a,kind)
            } else {
                let base = y+d*0.25
                let eave = base-h
                let facade = CGRect(x:x-w/2,y:eave,width:w,height:h)
                c.fill(Path(facade),with:.linearGradient(Gradient(colors:[.white,.orange.opacity(0.6)]),startPoint:facade.origin,endPoint:.init(x:facade.maxX,y:base)))
                var roof = Path()
                roof.addLines([.init(x:x-w*0.56,y:eave),.init(x:x-w*0.3,y:eave-d*0.58),.init(x:x+w*0.34,y:eave-d*0.58),.init(x:x+w*0.56,y:eave)])
                c.fill(roof,with:.linearGradient(Gradient(colors:[.orange,.red,.brown]),startPoint:facade.origin,endPoint:.init(x:facade.maxX,y:eave)))
                for dx:CGFloat in [-0.22,0.22] {
                    c.fill(Path(roundedRect:CGRect(x:x+w*dx-0.6,y:eave+1,width:1.2,height:2),cornerRadius:0.6),with:.color(.brown))
                }
            }
        }
        func tower(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat = 6) {
            let top = y-w*1.35
            let body = CGRect(x:x-w/2,y:top,width:w,height:y-top+1)
            c.fill(Path(roundedRect:body,cornerRadius:w*0.2),with:.linearGradient(Gradient(colors:[.white,Color(red:1,green:0.91,blue:0.69),.brown]),startPoint:body.origin,endPoint:.init(x:x+w*0.68,y:top)))
            var roof = Path()
            roof.move(to:.init(x:x-w*0.64,y:top))
            roof.addQuadCurve(to:.init(x:x+w*0.64,y:top),control:.init(x:x,y:top+w*0.43))
            roof.addLine(to:.init(x:x,y:top-w*0.87))
            c.fill(roof,with:.linearGradient(Gradient(colors:[.orange,Color(red:0.63,green:0.23,blue:0.16)]),startPoint:body.origin,endPoint:.init(x:x+w*0.33,y:top)))
            c.fill(Path(roundedRect:CGRect(x:x-0.65,y:top+2,width:1.3,height:2.6),cornerRadius:0.65),with:.color(.brown))
        }
        switch card {
        case .CastleEdgeRoad:
            block(34,12,13,5,23); block(61,12,15,5,-19,.arcade)
            block(48,20,13,8,-25,.keep); block(78,22,14,7,28)
            block(62,30,14,6,21); block(84,38,12,7,-27,.timber)
            block(87,53,10,6,31)
            tower(21,26); tower(49,42,7); tower(78,60,7); tower(92,78)
        case .CastleTube:
            for x: CGFloat in [22,78] { tower(x,15,5.4) }
            block(17,34,13,7,-24); block(62,36,14,5,22)
            block(38,40,15,7,18,.arcade); block(81,44,12,6,-30)
            block(52,50,13,11,-22,.keep); block(28,54,11,6,-35,.timber)
            block(66,58,14,6,18); block(43,66,14,6,25,.arcade)
            block(17,70,12,7,24); block(80,71,13,7,-21,.timber)
            tower(20,85); tower(48,78,7); tower(80,85)
        case .CastleSides:
            block(33,11,12,5,18); block(60,12,14,6,-21)
            block(45,19,12,6,-23,.arcade); tower(25,26); tower(68,30)
            tower(23,75); tower(56,66,7); tower(78,76)
            block(43,81,13,5,25); block(63,86,14,6,-21,.timber)
            block(29,91,11,6,18); block(48,94,13,5,-20,.keep)
        case .CastleWallJunction:
            block(43,53,10,4,20,.timber); block(57,56,9,4,-25); block(49,62,10,5,16,.arcade)
        case .MonasteryRoad:
            block(54,52,26,10,22,.arcade)
            block(43,55,14,13,-22)
            // Square bell tower with an open belfry and a recessed entrance.
            let stone = Color(red:1,green:0.90,blue:0.72)
            let umber = Color(red:0.36,green:0.23,blue:0.18)
            c.fill(Path(CGRect(x:33,y:31,width:13,height:26)),with:.linearGradient(Gradient(colors:[stone,.white,stone,.brown]),startPoint:.init(x:33,y:33),endPoint:.init(x:48,y:33)))
            for x:CGFloat in [35,39.4] {
                c.fill(Path(roundedRect:CGRect(x:x,y:33,width:2.6,height:6),cornerRadius:1.3),with:.color(umber))
            }
            c.fill(Path(CGRect(x:32,y:40,width:15,height:1.6)),with:.color(stone))
            c.fill(Path(roundedRect:CGRect(x:36,y:46,width:6,height:13),cornerRadius:3),with:.linearGradient(Gradient(colors:[umber,.brown]),startPoint:.init(x:39,y:46),endPoint:.init(x:39,y:58)))
            var spire = Path()
            spire.addLines([.init(x:30,y:32),.init(x:39,y:21),.init(x:48,y:31),.init(x:43,y:33)])
            c.fill(spire,with:.linearGradient(Gradient(colors:[.orange,umber]),startPoint:.init(x:33,y:26),endPoint:.init(x:46,y:31)))
            let cross = Path(CGRect(x:38.4,y:16,width:1.2,height:7))
            c.fill(cross,with:.color(.brown))
            c.fill(Path(CGRect(x:36,y:18,width:6,height:1.2)),with:.color(.brown))
        case .CastleWallRoad: break
        }
    }
}
