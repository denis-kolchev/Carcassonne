import CoreGraphics

struct TileArt {
    let c: CGContext
    let skin: TileSkin
    let turns: Int

    // TileType edge order: north, east, south, west. C = city, R = road, F = field.
    static let layouts = [
        "CastleCenter": "CCCC",
        "CastleCenterEntry": "CCRC",
        "CastleCenterSide": "CCFC",
        "CastleEdge": "CCFF",
        "CastleEdgeRoad": "CCRR",
        "CastleSides": "CFCF",
        "CastleSidesEdge": "CFFC",
        "CastleTube": "FCFC",
        "CastleWall": "CFFF",
        "CastleWallCurveLeft": "CFRR",
        "CastleWallCurveRight": "CRRF",
        "CastleWallJunction": "CRRR",
        "CastleWallRoad": "CRFR",
        "Monastery": "FFFF",
        "MonasteryRoad": "FFRF",
        "Road": "RFRF",
        "RoadCurve": "FFRR",
        "RoadJunctionLarge": "RRRR",
        "RoadJunctionSmall": "FRRR",
        "RoadCrossLarge": "RRRR",
        "RoadCrossSmall": "FRRR",
        "CastleTubeEntries": "RCRC",
        "CastleTubeEntry": "FCRC",
        "MonasteryCastle": "CCCC",
        "MonasteryJunction": "RRRR",
        "CastleSidesRoad": "CRCR",
        "CastleSidesEdgeRoad": "CRRC",
        "CastleSidesQuad": "CCCC",
        "RoadEnd": "FFRF",
        "CastleCenterSides": "FFCF",
        "CastleMini": "FFRF",
        "CastleWallEntryLeft": "CFFR",
        "CastleWallEntryRight": "CRFF",
        "CastleWallEntry": "CFRF",
    ]

    private var nordic: Bool { skin == .nordic }
    private var maps: Bool { skin == .maps }
    private var model: Bool { skin == .diorama }
    private var ink: Int { nordic ? 0x45493B : maps ? 0xADBEC0 : 0x694C33 }
    private var stone: Int { maps ? 0xF8FBFF : nordic ? 0xEFE3BE : 0xFFE1AD }
    private var roof: Int { maps ? 0xFFA986 : nordic ? 0xB55F3E : 0xDB6334 }
    private let square = CGRect(x: 0, y: 0, width: 100, height: 100)

    private func color(_ n: Int, _ alpha: CGFloat = 1) -> CGColor {
        CGColor(red: CGFloat(n >> 16)/255, green: CGFloat(n >> 8 & 255)/255,
                blue: CGFloat(n & 255)/255, alpha: alpha)
    }

    private func paint(_ path: CGPath, _ fill: Int, _ outline: CGFloat = 0) {
        c.setFillColor(color(fill))
        c.addPath(path)
        c.fillPath()
        if outline > 0 { stroke(path, ink, outline) }
    }

    private func stroke(_ path: CGPath, _ tint: Int, _ width: CGFloat) {
        c.setStrokeColor(color(tint))
        c.setLineWidth(width)
        c.addPath(path)
        c.strokePath()
    }

    private func disk(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: x-r, y: y-r, width: r*2, height: r*2), transform: nil)
    }

    private func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGPath {
        CGPath(rect: CGRect(x: x, y: y, width: w, height: h), transform: nil)
    }

    private func shape(_ points: [CGPoint]) -> CGMutablePath {
        let p = CGMutablePath()
        p.addLines(between: points)
        return p
    }

    private func turn(_ i: Int, _ body: () -> Void) {
        c.saveGState()
        c.translateBy(x: 50, y: 50)
        c.rotate(by: CGFloat(i) * .pi/2)
        c.translateBy(x: -50, y: -50)
        body()
        c.restoreGState()
    }

    private func shade(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) {
        guard model || maps else { return }
        c.saveGState()
        c.addPath(disk(x,y,radius))
        c.clip()
        let ramp = CGGradient(colorsSpace: nil, colors: [color(0xFFFFCE, model ? 0.5 : 0.2),
            color(0xFFFFFF,0), color(0x102808,model ? 0.56 : 0.12)] as CFArray, locations: nil)!
        let start = CGPoint(x: x-radius*0.4, y: y-radius*0.5)
        c.drawRadialGradient(ramp, startCenter: start, startRadius: 0, endCenter: start,
                             endRadius: radius*1.5, options: .drawsAfterEndLocation)
        c.restoreGState()
    }

    private func tree(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ light: Bool, side: Int) {
        c.saveGState()
        defer { c.restoreGState() }
        c.translateBy(x:x,y:y)
        c.rotate(by: -CGFloat(turns + side) * .pi/2)
        c.translateBy(x:-x,y:-y)
        if nordic {
            paint(box(x-0.6,y,1.2,r*1.4), ink)
            paint(shape([.init(x:x-r*0.83,y:y+r), .init(x:x,y:y-r*1.5), .init(x:x+r*0.83,y:y+r)]),
                  light ? 0x668064 : 0x395D51)
            return
        }
        c.setFillColor(color(0x20391B, model ? 0.31 : 0.13))
        c.fillEllipse(in: CGRect(x:x-r+1,y:y-r+2,width:2*r,height:2*r))
        let leaf = maps ? (light ? 0x87DC92 : 0x56BE79) : (light ? 0x94BC42 : 0x488438)
        paint(disk(x,y,r), leaf, skin == .atlas ? 0.6 : 0)
        if skin == .atlas {
            paint(disk(x-r*0.27,y-r*0.32,r*0.6),light ? 0xC0D955 : 0x79A942)
            paint(disk(x+r*0.35,y-r*0.22,r*0.36),light ? 0xC0D955 : 0x79A942)
        }
        shade(x,y,r)
    }

    private func house(_ x: CGFloat, _ y: CGFloat, tower: Bool = false, side: Int = 0) {
        if art != nil {
            stamp(tower ? .tower : .cottage,x,y,tower ? 10 : 16,side:side)
            return
        }
        c.saveGState()
        c.translateBy(x:x,y:y)
        c.rotate(by: -CGFloat(turns + side) * .pi/2)
        if model || maps {
            c.setShadow(offset: CGSize(width: 5,height: 8), blur: model ? 9 : 5, color: color(0x2A2919,0.36))
        }
        let line: CGFloat = maps ? 0 : 0.75
        paint(box(-5,-3,10,10),stone,line)
        c.setShadow(offset: .zero,blur: 0,color: nil)
        if !nordic { paint(box(2,-2,3,9),maps ? 0xD1DDE3 : 0xD2AB79) }
        paint(box(-1,3,2,4),ink)
        let peak: CGFloat = tower ? -11 : -7
        let top = shape([.init(x:-6,y:0),.init(x:tower ? 0 : -4,y:peak),
                         .init(x:tower ? 0 : 4,y:peak),.init(x:6,y:0)])
        top.closeSubpath()
        paint(top,roof,line)
        if !nordic {
            paint(shape([.init(x:0,y:peak),.init(x:6,y:0),.init(x:2,y:0)]), maps ? 0xEF937C : 0xAE4227)
        }
        c.restoreGState()
    }

    private func wall(_ p: CGPath) {
        stroke(p,ink,7)
        stroke(p,stone,5.4)
        if !maps && !nordic {
            c.setLineDash(phase:0,lengths:[2,2])
            stroke(p,0xBB9064,1.5)
            c.setLineDash(phase:0,lengths:[])
        }
    }

    private func city(_ p: CGPath) {
        paint(p,maps ? 0xE1E6EA : nordic ? 0xCFBC95 : 0xE6C187)
        wall(p)
    }

    private func cap(_ i: Int) {
        let p = CGMutablePath()
        p.move(to:.init(x:-3,y:-3))
        p.addQuadCurve(to:.init(x:103,y:-3),control:.init(x:50,y:59))
        city(p)
        if art != nil {
            stamp(.cottage,32,9,15,side:i)
            stamp(.cottage,68,9,15,side:i)
            stamp(.village,50,15,34,side:i)
            for x: CGFloat in [23,77] { stamp(.tower,x,17,12,side:i) }
            return
        }
        for x: CGFloat in [20,80] {
            paint(disk(x,17,5),stone,0.8)
            paint(disk(x,16,3.6),roof,0.5)
            shade(x,16,3.6)
        }
        house(31,10,side:i)
        house(67,10,side:i)
        house(50,18,tower:true,side:i)
    }

    func draw(_ type: String, _ layout: String) {
        c.setLineJoin(.round)
        let grass = maps ? 0xC6F1B6 : nordic ? 0xD4D8B8 : model ? 0x91AD48 : 0xC0D966
        c.setFillColor(color(grass))
        c.fill(square)
        let edges = Array(layout)
        let full = type == "CastleCenter" || type == "MonasteryCastle"
        let large = type == "CastleCenterEntry" || type == "CastleCenterSide"
        let tube = type.hasPrefix("CastleTube")
        let corner = type.hasPrefix("CastleEdge")
        let variation = type.utf8.reduce(0) { $0 + Int($1) }
        if skin == .glass {
            // Matte terrain remains visible through the live SwiftUI material.
            paint(box(0, 0, 100, 100), 0x12665F)
            for side in 0..<4 {
                turn(side) {
                    for radius: CGFloat in [14, 23, 32, 41, 50] {
                        stroke(disk(0, 0, radius), 0x23796D, 0.65)
                    }
                    if edges[side] == "C" {
                        paint(disk(50, 7, 4), 0x53BC97)
                    }
                }
            }
        } else if let art {
            drawField(art,seed:variation)
        } else if !maps && !nordic {
            // Stable flecks of grass, independent of redraw and rotation.
            var seed = type.utf8.reduce(0) { $0 + Int($1) }
            for i in 0..<(model ? 1900 : 160) {
                seed = (seed * 48271) % 2147483647
                c.setFillColor(color(i % 2 == 0 ? 0xFFFAAD : 0x365419,0.31))
                c.fillEllipse(in:CGRect(x:CGFloat(seed%1000)/10,y:CGFloat(seed/1000%1000)/10,
                                        width:model ? 0.8 : 1.5,height:0.7))
            }
        }
        for i in 0..<4 where skin != .glass && edges[i] != "C" && edges[(i+3)%4] != "C" {
            turn(i) {
                if art != nil {
                    let variant = (variation + i * (variation % 3 + 1) + i / 2) % 4
                    if type.hasPrefix("Monastery") || type == "CastleMini" {
                        if i % 2 == 0 { stamp(.rocks,11,11,14,side:i) }
                    } else if variant == 0 {
                        stamp(.forest,21,21,38,side:i)
                    } else if variant == 1 {
                        stamp(.rocks,16,17,20,side:i)
                    } else if variant == 2 || !nordic {
                        stamp(.trees,16,17,variant == 2 ? 24 : 13,side:i)
                    } else {
                        c.translateBy(x:17,y:17)
                        c.rotate(by:-CGFloat(i + turns) * .pi / 2)
                        c.translateBy(x:-17,y:-17)
                        for j in -2...2 {
                            let dx = CGFloat(j)
                            let tuft = shape([.init(x:17+dx*1.1,y:20),.init(x:17+dx*2,y:14+abs(dx))])
                            stroke(tuft,0x505C40,1.2)
                        }
                    }
                } else if i % 2 == 0 {
                    tree(12,15,6,false,side:i)
                    tree(23,12,7,true,side:i)
                    tree(18,22,6,false,side:i)
                    tree(29,19,4,true,side:i)
                } else {
                    tree(17,16,4,true,side:i)
                }
            }
        }

        var roads = CGMutablePath()
        for i in 0..<4 where edges[i] == "R" || (i == 0 && type.hasPrefix("CastleWallEntry")) {
            let t = CGAffineTransform(translationX:50,y:50).rotated(by:CGFloat(i) * .pi/2)
                .translatedBy(x:-50,y:-50)
            let arm = CGMutablePath()
            arm.move(to:.init(x:50,y:-2))
            arm.addCurve(to:.init(x:50,y:50), control1:.init(x:50,y:19), control2:.init(x:56,y:29))
            roads.addPath(arm,transform:t)
        }
        if art != nil && edges.filter({ $0 == "R" }).count == 2 && !type.contains("Entry") {
            let points = [CGPoint(x:50,y:-2), CGPoint(x:102,y:50), CGPoint(x:50,y:102), CGPoint(x:-2,y:50)]
            let ends = edges.indices.filter { edges[$0] == "R" }
            let a = points[ends[0]], b = points[ends[1]]
            roads = CGMutablePath()
            roads.move(to:a)
            if ends[1] - ends[0] == 2 {
                roads.addCurve(to:b,control1:.init(x:a.x == 50 ? 33 : 68,y:a.y == 50 ? 33 : 32),
                               control2:.init(x:a.x == 50 ? 67 : 32,y:a.y == 50 ? 67 : 68))
            } else {
                roads.addQuadCurve(to:b,control:.init(x:50,y:50))
            }
        }
        c.setLineCap(.round)
        if skin == .glass {
            stroke(roads, 0x094D50, 9)
            stroke(roads, 0xFFE4AA, 5.5)
            return
        }
        stroke(roads,maps ? 0xBCC6CA : nordic ? ink : 0xC39C60,10)
        stroke(roads,maps ? 0xFFFFFF : 0xFFF5DD,8.2)

        if skin == .atlas {
            stroke(roads,0xF1D5A5,5.7)
            stroke(roads,0xFFF1CE,5)
        }

        if full || large {
            if full { paint(box(-1,-1,102,102),maps ? 0xE1E6EA : 0xE6C187) }
            else {
                let p = shape([.init(x:-5,y:-5),.init(x:105,y:-5),.init(x:105,y:105)])
                p.addQuadCurve(to:.init(x:-5,y:105),control:.init(x:50,y:8))
                city(p)
            }
            if art != nil && large { stamp(.village,47,31,53) }
            for i in 0..<4 where edges[i] == "C" {
                turn(i) { house(18,15,side:i); house(41,14,tower:true,side:i); house(67,18,side:i) }
            }
        } else if tube {
            for i in [0,2] {
                turn(i) {
                    let p = CGMutablePath()
                    p.move(to:.init(x:-5,y:-5))
                    p.addQuadCurve(to:.init(x:105,y:-5),control:.init(x:50,y:69))
                    let area = p.mutableCopy()!
                    area.addLine(to:.init(x:105,y:51))
                    area.addLine(to:.init(x:-5,y:51))
                    paint(area,maps ? 0xE1E6EA : nordic ? 0xCFBC95 : 0xE6C187)
                    wall(p)
                    if art != nil { stamp(.village,19,35,32,side:i) }
                    else { house(24,37,tower:true,side:i) }
                    house(43,42,side:i)
                    house(84,24,side:i)
                }
            }
        } else if corner {
            let p = shape([.init(x:105,y:-5),.init(x:-5,y:-5)])
            p.addQuadCurve(to:.init(x:105,y:105),control:.init(x:77,y:23))
            city(p)
            if art != nil {
                stamp(.village,74,22,47)
                stamp(.tower,45,14,11)
                stamp(.tower,87,52,12)
            } else {
                house(44,12); house(64,21,tower:true); house(85,41); house(90,62)
            }
        } else if type == "CastleMini" && art != nil {
            stamp(.town,50,48,82)
        } else if type == "CastleCenterSides" || type == "CastleMini" {
            let p = disk(50,50,25)
            city(p)
            if type == "CastleCenterSides" {
                let base = shape([.init(x:-4,y:104),.init(x:32,y:63),.init(x:68,y:63),.init(x:104,y:104)])
                city(base)
                paint(box(32,56,36,17),maps ? 0xE1E6EA : nordic ? 0xCFBC95 : 0xE6C187)
                house(50,84)
            }
            if art != nil { stamp(.village,50,51,44) }
            else { house(40,53); house(60,53); house(50,42,tower:true) }
        } else {
            for i in 0..<4 where edges[i] == "C" { turn(i) { cap(i) } }
        }

        if art != nil && type.hasPrefix("CastleWallEntry") { stamp(.gate,50,27,23) }
        if art != nil && type.hasPrefix("Monastery") {
            stamp(.abbey,50,50,full ? 58 : 78)
        } else if type.hasPrefix("Monastery") {
            paint(disk(50,50,23),stone,1)
            c.saveGState()
            c.translateBy(x:50,y:50)
            c.rotate(by: -CGFloat(turns) * .pi/2)
            c.scaleBy(x:1.65,y:1.65)
            house(-5,3,side:-turns); house(5,1,tower:true,side:-turns)
            paint(box(4.4,-15,1.2,6),ink)
            paint(box(3,-14,4,1.2),ink)
            c.restoreGState()
        } else if type.contains("Junction") || type == "RoadEnd" {
            if art != nil { stamp(.cottage,50,50,19) } else { house(50,50) }
        } else if full && art != nil {
            stamp(.village,50,50,58)
        } else if full {
            house(50,50,tower:true)
        }
        if full || large {
            let crest = shape([.init(x:67,y:32),.init(x:81,y:32),.init(x:81,y:43),
                               .init(x:74,y:49),.init(x:67,y:43)])
            crest.closeSubpath()
            paint(crest,0x326DA5,1)
            paint(box(73,33,2,13),0xFFFFFF)
            paint(box(68,37,12,2),0xFFFFFF)
        }
        c.setStrokeColor(color(ink,0.35))
        c.stroke(square,width:0.9)
    }
}
