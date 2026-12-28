import Foundation
import ImageIO

struct Illustrations {
    enum Motif: Int { case town, abbey, forest, village, tower, gate, trees, rocks, cottage }
    let field: CGImage?
    let motifs: [CGImage]
    static let maps = Illustrations(.maps)
    static let atlas = Illustrations(.atlas)
    static let nordic = Illustrations(.nordic)

    static func load(_ name: String) -> CGImage? {
        let url = project.appending(path: "src/main/resources/skins/\(name).png")
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    private init?(_ skin: TileSkin) {
        let atlas = skin == .atlas
        guard let sheet = Self.load(skin.rawValue) else { return nil }
        if skin == .maps {
            field = nil // Maps uses the plain green base drawn by TileArt.
        } else {
            guard let ground = Self.load("Fields")?.cropping(to: CGRect(x: atlas ? 0 : 889,y:0,width:884,height:884))
            else { return nil }
            field = ground
        }
        // Each sheet has different margins around the same nine subjects.
        let bounds = skin == .maps ? [
            [43,95,376,328],[476,95,327,323],[846,85,340,336],
            [63,490,338,322],[548,490,150,314],[882,527,278,277],
            [135,933,218,198],[495,966,249,126],[847,910,303,222]
        ] : atlas ? [
            [14,38,427,324],[475,38,351,321],[854,50,390,310],
            [14,460,417,326],[522,441,207,348],[894,531,287,262],
            [22,898,385,277],[472,981,310,155],[874,934,337,244]
        ] : [
            [32,87,389,305],[469,85,349,302],[864,85,349,302],
            [49,485,342,297],[564,470,133,317],[866,542,346,239],
            [90,920,252,224],[480,981,265,145],[925,948,225,185]
        ]
        motifs = bounds.compactMap { b in
            guard let image = sheet.cropping(to: CGRect(x:b[0],y:b[1],width:b[2],height:b[3])) else { return nil }
            return atlas ? Self.keyWhite(image) : image
        }
        guard motifs.count == bounds.count else { return nil }
    }

    // The Atlas sheet includes a neutral white matte behind the ink.
    private static func keyWhite(_ image: CGImage) -> CGImage? {
        let w = image.width, h = image.height
        guard let ctx = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,
                                  space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue),
              let bytes = ctx.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        ctx.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
        for i in stride(from:0,to:w*h*4,by:4) {
            if Int(bytes[i+3]) - Int(min(bytes[i],bytes[i+1],bytes[i+2])) < 22 {
                for j in 0..<4 { bytes[i+j] = 0 }
            }
        }
        return ctx.makeImage()
    }
}

extension TileArt {
    var art: Illustrations? {
        switch skin {
        case .maps: return .maps
        case .atlas: return .atlas
        case .nordic: return .nordic
        default: return nil
        }
    }

    func drawField(_ art: Illustrations, seed: Int) {
        let rect = CGRect(x:seed*37 % 360,y:seed*53 % 360,width:520,height:520)
        guard let patch = art.field?.cropping(to:rect) else { return }
        c.saveGState()
        c.interpolationQuality = .high
        c.translateBy(x:0,y:100)
        c.scaleBy(x:1,y:-1)
        c.draw(patch,in:CGRect(x:0,y:0,width:100,height:100))
        c.restoreGState()
    }

    func stamp(_ motif: Illustrations.Motif, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, side: Int = 0) {
        guard let image = art?.motifs[motif.rawValue] else { return }
        let height = width * CGFloat(image.height) / CGFloat(image.width)
        c.saveGState()
        c.translateBy(x:x,y:y)
        c.rotate(by: -CGFloat(turns+side) * .pi/2)
        c.scaleBy(x:1,y:-1)
        c.interpolationQuality = .high
        if skin == .atlas { c.setShadow(offset: CGSize(width:1,height:-3),blur:4,color:CGColor(gray:0,alpha:0.28)) }
        if skin == .maps && motif != .forest && motif != .trees {
            c.setShadow(offset: CGSize(width: 4, height: -6), blur: 8, color: CGColor(gray: 0.12, alpha: 0.23))
        }
        c.draw(image,in:CGRect(x:-width/2,y:-height/2,width:width,height:height))
        c.restoreGState()
    }
}
