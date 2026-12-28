import XCTest
import AppKit
@testable import Carcassonne

final class IconArtTests: XCTestCase {
    func testTerrainEdgesAcrossEveryRotation() throws {
        let probes = [(192, 5), (378, 192), (192, 378), (5, 192)]
        let palette: [Character: (CGFloat, CGFloat, CGFloat)] = [
            "C": (240, 217, 171), "F": (167, 183, 129), "R": (255, 243, 213)
        ]
        for (type, layout) in TileArt.layouts {
            for turns in 0..<4 {
                let image = try XCTUnwrap(TileSkin.icons.artwork(type, turns: turns))
                let pixels = NSBitmapImageRep(cgImage: image)
                for (side, edge) in layout.enumerated() {
                    let point = probes[(side + turns) % 4]
                    var pixel = [Int](repeating: 0, count: 4)
                    pixels.getPixel(&pixel, atX: point.0, y: point.1)
                    let rgb = try XCTUnwrap(palette[edge])
                    let expected = try XCTUnwrap(NSColor(cgColor: CGColor(red: rgb.0 / 255,
                        green: rgb.1 / 255, blue: rgb.2 / 255, alpha: 1))?.usingColorSpace(.deviceRGB))
                    let message = "\(type), rotation \(turns), edge \(side)"
                    XCTAssertEqual(CGFloat(pixel[0]), expected.redComponent * 255, accuracy: 2, message)
                    XCTAssertEqual(CGFloat(pixel[1]), expected.greenComponent * 255, accuracy: 2, message)
                    XCTAssertEqual(CGFloat(pixel[2]), expected.blueComponent * 255, accuracy: 2, message)
                }
            }
        }
    }
}
