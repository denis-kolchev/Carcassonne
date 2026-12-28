import CoreGraphics

struct NordicArt {
    static let shared = NordicArt()
    private let town: CGImage
    private let meadow: CGImage
    private let details: [CGImage]
    private enum Detail: Int { case abbey, chapel, hamlet, forest, grove, sheep, gate, tower, cottage }

    private init?() {
        guard let city = Illustrations.load("NordicTown"),
              let field = Illustrations.load("NordicMeadow"),
              let sheet = Illustrations.load("NordicDetails") else { return nil }
        town = city
        meadow = field
        let rects = [
            [29,36,400,364], [473,53,326,356], [871,106,351,276],
            [40,463,370,352], [475,491,298,282], [876,496,329,273],
            [52,914,331,283], [519,859,221,355], [858,933,346,260]
        ]
        details = rects.compactMap { r in sheet.cropping(to: CGRect(x:r[0],y:r[1],width:r[2],height:r[3])) }
        guard details.count == rects.count else { return nil }
    }

    // Repeat 2x2 town and 3x3 meadow textures, varying the decoration over a larger area.
    static func variant(_ x: Int, _ y: Int) -> Int {
        ((x % 6 + 6) % 6) + 6 * ((y % 6 + 6) % 6)
    }

    func draw(_ c: CGContext, _ type: String, _ layout: String, _ turns: Int, _ variant: Int) {
        let edge = Array(layout)
        let seed = type.utf8.reduce(variant * 13) { $0 + Int($1) }
        let ink = CGColor(red:0.20,green:0.24,blue:0.15,alpha:1)
        let ivory = CGColor(red:0.99,green:0.94,blue:0.81,alpha:1)
        let sandstone = CGColor(red:0.87,green:0.77,blue:0.59,alpha:1)
        let square = CGRect(x:0,y:0,width:100,height:100)
        c.setLineCap(.round)
        c.setLineJoin(.round)
        c.interpolationQuality = .high

        func rotated(_ n: Int, _ body: () -> Void) {
            c.saveGState()
            c.translateBy(x:50,y:50)
            c.rotate(by:CGFloat(n) * .pi/2)
            c.translateBy(x:-50,y:-50)
            body()
            c.restoreGState()
        }

        func texture(_ image: CGImage, side: Int = 0) {
            let count = image === town ? 2 : 3
            let size = image.width / count
            let rect = CGRect(x:variant % count * size,y:variant / 6 % count * size,width:size,height:size)
            guard let patch = image.cropping(to:rect) else { return }
            rotated(-turns-side) {
                c.translateBy(x:0,y:100)
                c.scaleBy(x:1,y:-1)
                c.draw(patch,in:square)
            }
        }

        func stamp(_ detail: Detail, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, side: Int = 0) {
            let image = details[detail.rawValue]
            let h = width * CGFloat(image.height) / CGFloat(image.width)
            c.saveGState()
            c.translateBy(x:x,y:y)
            c.rotate(by:-CGFloat(turns+side) * .pi/2)
            if detail == .gate {
                c.setFillColor(ink)
                c.fill(CGRect(x:-width*0.092,y:h*0.18,width:width*0.184,height:h*0.27))
            }
            c.scaleBy(x:1,y:-1)
            c.draw(image,in:CGRect(x:-width/2,y:-h/2,width:width,height:h))
            c.restoreGState()
        }

        func stroke(_ path: CGPath, _ color: CGColor, _ width: CGFloat) {
            c.setStrokeColor(color)
            c.setLineWidth(width)
            c.addPath(path)
            c.strokePath()
        }

        texture(meadow)
        let abbey = type.hasPrefix("Monastery")
        let mini = type == "CastleMini"
        let tube = type.hasPrefix("CastleTube")
        let large = type == "CastleCenterEntry" || type == "CastleCenterSide"
        let full = type == "CastleCenter" || type == "MonasteryCastle"
        let entry = type.hasPrefix("CastleWallEntry")
        if !abbey && !mini && !large && !tube {
            for i in 0..<4 where edge[i] != "C" && edge[(i+3)%4] != "C" {
                rotated(i) {
                    let choice = (seed * 7 + i * 5 + variant * variant + i * variant) % 11
                    let x = CGFloat(17 + (seed + i * 3) % 6)
                    switch choice {
                    case 0,1: stamp(.forest,22,22,CGFloat(28 + seed % 13),side:i)
                    case 2: stamp(.sheep,x,18,27,side:i)
                    case 3,4,5: stamp(.grove,x,19,CGFloat(17 + seed % 10),side:i)
                    default: break
                    }
                }
            }
        }

        let exits = edge.indices.filter { edge[$0] == "R" || ($0 == 0 && entry) }
        let road = CGMutablePath()
        let points = [CGPoint(x:50,y:-2),CGPoint(x:102,y:50),CGPoint(x:50,y:102),CGPoint(x:-2,y:50)]
        let bend = CGFloat(6 + seed % 8) * (seed % 3 == 0 ? -1 : 1)
        if exits.count == 2 && !tube {
            let a = exits[0], b = exits[1]
            road.move(to:points[a])
            if b-a == 2 {
                let t = CGAffineTransform(translationX:50,y:50).rotated(by:CGFloat(a) * .pi/2).translatedBy(x:-50,y:-50)
                road.addCurve(to:CGPoint(x:50,y:50).applying(t),control1:CGPoint(x:50,y:21).applying(t),
                              control2:CGPoint(x:50+bend,y:25).applying(t))
                road.addCurve(to:points[b],control1:CGPoint(x:50-bend,y:75).applying(t),
                              control2:CGPoint(x:50,y:79).applying(t))
            } else {
                let u = points[a], v = points[b]
                road.addCurve(to:v,control1:.init(x:u.x*0.16+42,y:u.y*0.16+42),
                              control2:.init(x:v.x*0.16+42,y:v.y*0.16+42))
            }
        } else {
            for i in exits {
                let t = CGAffineTransform(translationX:50,y:50).rotated(by:CGFloat(i) * .pi/2).translatedBy(x:-50,y:-50)
                road.move(to:points[i])
                road.addCurve(to:.init(x:50,y:50),control1:CGPoint(x:50,y:19).applying(t),
                              control2:CGPoint(x:50+bend*0.55,y:32).applying(t))
            }
        }
        stroke(road,ink,7.6)
        stroke(road,ivory,6.3)

        // Clip the same upright district to each city, then build a stone parapet along its boundary.
        func district(_ area: CGPath, _ wall: CGPath, side: Int = 0) {
            c.saveGState()
            c.addPath(area)
            c.clip()
            texture(town,side:side)
            c.restoreGState()
            stroke(wall,ink,8.5)
            stroke(wall,sandstone,7)
            c.saveGState()
            c.setLineCap(.butt)
            c.setLineDash(phase:0,lengths:[0.45,4.2])
            stroke(wall,CGColor(gray:0.42,alpha:0.62),7)
            c.restoreGState()
            stroke(wall,ink,3.5)
            stroke(wall,ivory,2.4)
            c.saveGState()
            c.setLineCap(.butt)
            c.setLineDash(phase:0,lengths:[2.5,3])
            stroke(wall,ivory,4.8)
            c.restoreGState()
        }
        func arc(_ start: CGPoint, _ end: CGPoint, _ control: CGPoint, through: [CGPoint], side: Int = 0) {
            let wall = CGMutablePath()
            wall.move(to:start)
            wall.addQuadCurve(to:end,control:control)
            let area = wall.mutableCopy()!
            for p in through { area.addLine(to:p) }
            area.closeSubpath()
            district(area,wall,side:side)
        }
        if full {
            texture(town)
        } else if large {
            arc(.init(x:-4,y:104),.init(x:104,y:104),.init(x:50,y:7),
                through:[.init(x:104,y:-4),.init(x:-4,y:-4)])
            stamp(type == "CastleCenterEntry" ? .gate : .tower,50,53,type == "CastleCenterEntry" ? 24 : 13)
        } else if tube {
            for i in [0,2] {
                rotated(i) {
                    arc(.init(x:-4,y:-4),.init(x:104,y:-4),.init(x:50,y:67),
                        through:[.init(x:104,y:51),.init(x:-4,y:51)],side:i)
                    if edge[i] == "R" { stamp(.gate,50,31,23,side:i) }
                }
            }
        } else if type.hasPrefix("CastleEdge") {
            arc(.init(x:-4,y:-2),.init(x:102,y:104),.init(x:76,y:24),through:[.init(x:104,y:-4)])
            stamp(.tower,64,36,16)
        } else if mini || type == "CastleCenterSides" {
            let wall = CGMutablePath()
            if mini {
                wall.addEllipse(in:CGRect(x:16,y:21,width:68,height:58))
            } else {
                wall.move(to:.init(x:-4,y:104))
                wall.addLine(to:.init(x:27,y:68))
                wall.addCurve(to:.init(x:73,y:68),control1:.init(x:-4,y:4),control2:.init(x:104,y:4))
                wall.addLine(to:.init(x:104,y:104))
            }
            district(wall,wall)
            if mini { stamp(.gate,50,76,22) }
        } else {
            for i in 0..<4 where edge[i] == "C" {
                rotated(i) {
                    arc(.init(x:-4,y:-4),.init(x:104,y:-4),.init(x:50,y:62),through:[],side:i)
                    if entry { stamp(.gate,50,29,28,side:i) }
                    else { stamp(.tower,seed % 2 == 0 ? 36 : 64,26,15,side:i) }
                }
            }
        }

        if abbey {
            stamp(full || seed % 3 == 0 ? .chapel : .abbey,50,50,full ? 56 : 70)
        } else if type.contains("Junction") || type == "RoadEnd" {
            stamp(type == "RoadEnd" ? .cottage : .hamlet,50,50,type == "RoadEnd" ? 20 : 30)
        }
        if large || full {
            c.saveGState()
            if large { c.translateBy(x:-27.5,y:3) }
            c.translateBy(x:77.5,y:19)
            c.rotate(by:-CGFloat(turns) * .pi/2)
            c.translateBy(x:-77.5,y:-19)
            do {
                let badge = CGMutablePath()
                badge.addLines(between:[.init(x:69,y:10),.init(x:86,y:10),.init(x:86,y:21),
                                        .init(x:77.5,y:29),.init(x:69,y:21)])
                badge.closeSubpath()
                c.setFillColor(CGColor(red:0.57,green:0.19,blue:0.12,alpha:1))
                c.addPath(badge)
                c.fillPath()
                stroke(badge,ink,1.8)
                stroke(badge,ivory,0.9)
                c.setFillColor(ivory)
                c.fill(CGRect(x:76,y:11,width:3,height:15))
                c.fill(CGRect(x:70,y:16,width:15,height:3))
            }
            c.restoreGState()
        }
        c.setStrokeColor(CGColor(gray:0.16,alpha:0.35))
        c.stroke(square,width:0.7)
    }
}
