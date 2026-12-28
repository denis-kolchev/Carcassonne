import XCTest
import AppKit
@testable import Carcassonne

final class SkinTests: XCTestCase {
    func testIllustrationSheets() throws {
        for art in [Illustrations.atlas, Illustrations.nordic, Illustrations.maps] {
            let sheet = try XCTUnwrap(art)
            XCTAssertEqual(sheet.motifs.count, 9)
            for image in sheet.motifs {
                let pixels = NSBitmapImageRep(cgImage: image)
                XCTAssertLessThan(try XCTUnwrap(pixels.colorAt(x: 0, y: 0)).alphaComponent, 0.1)
            }
        }
    }

    func testTileArtwork() throws {
        let dir = project.appending(path: "src/main/resources/tiles")
        let names = try FileManager.default.contentsOfDirectory(atPath: dir.path)
            .filter { $0.hasSuffix("0.png") && $0 != "Null0.png" }
            .map { String($0.dropLast(5)) }
        XCTAssertEqual(Set(names), Set(TileArt.layouts.keys))
        for style in TileSkin.allCases where style != .classic {
            for name in names {
                for i in Tile.rotations.indices {
                    let image = try XCTUnwrap(style.artwork(name, turns: i))
                    XCTAssertEqual(image.width, image.height)
                }
            }
        }
    }

    func testNordicLandscape() throws {
        XCTAssertNotNil(NordicArt.shared)
        XCTAssertEqual(NordicArt.variant(-1, -1), NordicArt.variant(5, 5))
        let field = try XCTUnwrap(TileSkin.nordic.artwork("Road", turns: 0, x: 1, y: 1))
        let other = try XCTUnwrap(TileSkin.nordic.artwork("Road", turns: 0, x: 2, y: 1))
        XCTAssertFalse(field === other)
        let points = [(192, 378), (5, 192), (192, 5), (378, 192)]
        for turn in Tile.rotations.indices {
            let image = try XCTUnwrap(TileSkin.nordic.artwork("RoadEnd", turns: turn))
            let pixels = NSBitmapImageRep(cgImage: image)
            for (edge, point) in points.enumerated() {
                let pixel = try XCTUnwrap(pixels.colorAt(x: point.0, y: point.1))
                XCTAssertEqual(pixel.redComponent > 0.95, edge == turn)
            }
        }
    }

    func testRoadEndRotation() throws {
        // The single road starts on the south edge and rotates clockwise.
        let points = [(192, 378), (5, 192), (192, 5), (378, 192)]
        for turn in Tile.rotations.indices {
            let image = try XCTUnwrap(TileSkin.maps.artwork("RoadEnd", turns: turn))
            let pixels = NSBitmapImageRep(cgImage: image)
            for (edge, point) in points.enumerated() {
                let pixel = try XCTUnwrap(pixels.colorAt(x: point.0, y: point.1))
                XCTAssertEqual(pixel.redComponent > 0.95, edge == turn)
            }
        }
    }
}
