import CoreGraphics

/// Resolution-independent pictograms; terrain geometry uses the engine's edge order.
struct IconArt {
    let c: CGContext
    let turns: Int
    private let ink = 0x66694A
    private let field = 0xA7B781
    private let city = 0xF0D9AB
    private let paper = 0xFFF3D5

    private func color(_ value: Int) -> CGColor {
        CGColor(red: CGFloat(value >> 16) / 255, green: CGFloat(value >> 8 & 255) / 255,
                blue: CGFloat(value & 255) / 255, alpha: 1)
    }
    private func fill(_ p: CGPath, _ tint: Int) {
        c.addPath(p); c.setFillColor(color(tint)); c.fillPath()
    }
    private func stroke(_ p: CGPath, _ tint: Int, _ width: CGFloat) {
        c.addPath(p); c.setStrokeColor(color(tint)); c.setLineWidth(width); c.strokePath()
    }
    private func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat = 0) -> CGPath {
        CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil)
    }
    private func line(_ points: [CGPoint]) -> CGMutablePath {
        let p = CGMutablePath(); p.addLines(between: points); return p
    }
    private func rotate(_ side: Int, _ body: () -> Void) {
        c.saveGState(); c.translateBy(x: 50, y: 50); c.rotate(by: CGFloat(side) * .pi / 2)
        c.translateBy(x: -50, y: -50); body(); c.restoreGState()
    }
    private func wall(_ p: CGPath) {
        stroke(p, ink, 4); stroke(p, paper, 2.5)
    }
    private func region(_ p: CGPath) { fill(p, city); wall(p) }

    private func building(_ x: CGFloat, _ y: CGFloat, tower: Bool = false, side: Int = 0, scale: CGFloat = 1) {
        c.saveGState(); defer { c.restoreGState() }
        c.translateBy(x: x, y: y); c.rotate(by: -CGFloat(turns + side) * .pi / 2); c.scaleBy(x: scale, y: scale)
        let body = rect(-5, -2, 10, tower ? 15 : 9, 0.7)
        fill(body, paper); stroke(body, ink, 0.8)
        let roof = tower
            ? line([CGPoint(x: -6, y: -2), CGPoint(x: 0, y: -9), CGPoint(x: 6, y: -2)])
            : line([CGPoint(x: -6, y: -2), CGPoint(x: -3, y: -6), CGPoint(x: 3, y: -6), CGPoint(x: 6, y: -2)])
        roof.closeSubpath(); fill(roof, tower ? 0xB87C59 : 0x597780); stroke(roof, ink, 0.8)
        fill(rect(-2.7, 1, 1.4, 2.8, 0.6), ink); fill(rect(1.3, 1, 1.4, 2.8, 0.6), ink)
        if tower { fill(rect(-1.6, 7, 3.2, 6, 1.5), ink) }
    }
    private func abbey(_ cathedral: Bool) {
        c.saveGState(); defer { c.restoreGState() }
        c.translateBy(x: 50, y: 50); c.rotate(by: -CGFloat(turns) * .pi / 2)
        building(5, 3, side: -turns, scale: 1.6)
        building(-9, -3, tower: true, side: -turns, scale: 1.5)
        if cathedral { building(12, -3, tower: true, side: -turns, scale: 1.5) }
    }
    private func shield() {
        let p = line([CGPoint(x: 72, y: 14), CGPoint(x: 84, y: 14), CGPoint(x: 84, y: 23),
                      CGPoint(x: 78, y: 29), CGPoint(x: 72, y: 23)])
        p.closeSubpath(); fill(p, 0x597780)
        stroke(line([CGPoint(x: 78, y: 17), CGPoint(x: 78, y: 24)]), paper, 1.4)
        stroke(line([CGPoint(x: 75, y: 20), CGPoint(x: 81, y: 20)]), paper, 1.4)
    }
    func draw(_ type: String, _ layout: String) {
        c.setLineCap(.round); c.setLineJoin(.round)
        fill(rect(0, 0, 100, 100), field)
        let edges = Array(layout)
        // Small paired shrub silhouettes stay away from roads and city boundaries.
        for side in 0..<4 where edges[side] != "C" && edges[(side + 3) % 4] != "C" {
            rotate(side) {
                fill(rect(13, 16, 5, 4, 2), 0x879C69)
                fill(rect(17, 13, 6, 7, 3), 0x879C69)
            }
        }
        let ends = [CGPoint(x: 50, y: -3), CGPoint(x: 103, y: 50), CGPoint(x: 50, y: 103), CGPoint(x: -3, y: 50)]
        let roadEdges = edges.indices.filter { edges[$0] == "R" }
        let roads = CGMutablePath()
        if roadEdges.count == 2 && !type.contains("Entry") && !type.contains("Entries") {
            roads.move(to: ends[roadEdges[0]])
            if roadEdges[1] - roadEdges[0] == 2 { roads.addLine(to: ends[roadEdges[1]]) }
            else { roads.addCurve(to: ends[roadEdges[1]], control1: CGPoint(x: 50, y: 50), control2: CGPoint(x: 50, y: 50)) }
        } else {
            for side in roadEdges { roads.move(to: ends[side]); roads.addLine(to: CGPoint(x: 50, y: 50)) }
        }
        if type.hasPrefix("CastleWallEntry") {
            roads.move(to: ends[0]); roads.addLine(to: CGPoint(x: 50, y: 50))
        }
        stroke(roads, ink, 8); stroke(roads, paper, 6.4)

        let full = type == "CastleCenter" || type == "MonasteryCastle"
        let large = type == "CastleCenterEntry" || type == "CastleCenterSide"
        if full {
            fill(rect(0, 0, 100, 100), city)
            if type == "CastleCenter" { building(33, 46, tower: true, scale: 1.6); building(57, 61, scale: 1.5) }
        } else if large {
            let p = line([CGPoint(x: -3, y: 103), CGPoint(x: -3, y: -3), CGPoint(x: 103, y: -3), CGPoint(x: 103, y: 103)])
            p.addCurve(to: CGPoint(x: -3, y: 103), control1: CGPoint(x: 85, y: 37), control2: CGPoint(x: 15, y: 37))
            region(p); building(35, 27, tower: true, scale: 1.3); building(61, 35, scale: 1.4)
        } else if type.hasPrefix("CastleTube") {
            fill(rect(0, 0, 100, 100), city)
            for side in [0, 2] {
                rotate(side) {
                    let p = line([CGPoint(x: -3, y: -3), CGPoint(x: 103, y: -3)])
                    p.addQuadCurve(to: CGPoint(x: -3, y: -3), control: CGPoint(x: 50, y: 66))
                    fill(p, field); wall(p)
                }
            }
            building(26, 49, tower: true); building(69, 49)
        } else if type.hasPrefix("CastleEdge") {
            let p = line([CGPoint(x: -3, y: -3), CGPoint(x: 103, y: -3), CGPoint(x: 103, y: 103)])
            p.addCurve(to: CGPoint(x: -3, y: -3), control1: CGPoint(x: 72, y: 47), control2: CGPoint(x: 28, y: 53))
            region(p); building(47, 13); building(80, 34, tower: true)
        } else if type == "CastleMini" || type == "CastleCenterSides" {
            let p = CGMutablePath()
            p.addRoundedRect(in: CGRect(x: 22, y: 22, width: 56, height: 56), cornerWidth: 22, cornerHeight: 22)
            if type == "CastleCenterSides" {
                let boundary = line([CGPoint(x: -3, y: 103), CGPoint(x: 25, y: 65)])
                boundary.addCurve(to: CGPoint(x: 75, y: 65), control1: CGPoint(x: 5, y: 8), control2: CGPoint(x: 95, y: 8))
                boundary.addLine(to: CGPoint(x: 103, y: 103))
                fill(boundary, city); wall(boundary)
            } else { region(p) }
            building(39, 44, tower: true); building(61, 54)
        } else {
            for side in 0..<4 where edges[side] == "C" {
                rotate(side) {
                    let p = line([CGPoint(x: -3, y: -3), CGPoint(x: 103, y: -3)])
                    p.addQuadCurve(to: CGPoint(x: -3, y: -3), control: CGPoint(x: 50, y: 65))
                    region(p); building(50, 12, side: side, scale: 1.1)
                }
            }
        }
        // The city strip covers the original road arms; restore them up to its gates.
        if type.hasPrefix("CastleTube") {
            for side in roadEdges {
                rotate(side) {
                    let p = line([CGPoint(x: 50, y: -3), CGPoint(x: 50, y: 33)])
                    stroke(p, ink, 8); stroke(p, paper, 6.4)
                }
            }
        }
        if type.hasPrefix("CastleWallEntry") {
            let gate = rect(46.5, 26, 7, 9, 3)
            fill(gate, paper); stroke(gate, ink, 0.8)
        }
        if type.hasPrefix("Monastery") { abbey(full) }
        else if type.contains("Junction") || type == "RoadEnd" {
            building(44, 47); building(56, 53, scale: 0.75)
        }
        if full || large { shield() }
        stroke(rect(0, 0, 100, 100), 0x7D8967, 0.45)
    }
}
