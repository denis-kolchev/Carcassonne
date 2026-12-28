import SwiftUI
import XCTest
@testable import Carcassonne

final class GlassCityTests: XCTestCase {
    let square = CGRect(x: 0, y: 0, width: 100, height: 100)

    func testCityConnectionsAfterRotation() {
        let probes = [CGPoint(x: 50, y: 1), CGPoint(x: 99, y: 50),
                      CGPoint(x: 50, y: 99), CGPoint(x: 1, y: 50)]
        for (type, layout) in TileArt.layouts {
            for turns in 0..<4 {
                let path = CityShape(type: type, turns: turns).path(in: square)
                for (side, edge) in layout.enumerated() {
                    XCTAssertEqual(path.contains(probes[(side + turns) % 4]), edge == "C",
                                   "\(type) rotation \(turns), side \(side)")
                }
            }
        }
    }

    func testSeparateCitiesLeaveFieldBetweenThem() {
        let path = CityShape(type: "CastleSidesQuad", turns: 0).path(in: square)
        for i in 1..<100 {
            XCTAssertFalse(path.contains(CGPoint(x: i, y: i)))
        }
        XCTAssertTrue(CityShape(type: "CastleTube", turns: 0).path(in: square)
            .contains(CGPoint(x: 50, y: 50)))
    }
}
