import XCTest
@testable import Carcassonne

final class SessionTests: XCTestCase {
    func testExposedCorners() {
        let center = TilePosition(x: 2, y: 2)
        let isolated = TileCorners(position: center, occupied: [center])
        XCTAssertTrue(isolated.topLeft && isolated.topRight && isolated.bottomLeft && isolated.bottomRight)
        let joined = TileCorners(position: center, occupied: [center, TilePosition(x: 3, y: 2)])
        XCTAssertTrue(joined.topLeft && joined.bottomLeft)
        XCTAssertFalse(joined.topRight || joined.bottomRight)
        let surrounded = TileCorners(position: center, occupied: [center, TilePosition(x: 2, y: 1), TilePosition(x: 2, y: 3)])
        XCTAssertFalse(surrounded.topLeft || surrounded.topRight || surrounded.bottomLeft || surrounded.bottomRight)
    }

    func testScoreEventDecoding() throws {
        let json = #"{"id":0,"points":6,"terrain":"FIELDS","spots":[{"x":1,"y":2},{"x":2,"y":2}]}"#
        let event = try JSONDecoder().decode(Player.ScoreEvent.self, from: Data(json.utf8))
        XCTAssertEqual(event.points, 6)
        XCTAssertEqual(event.terrain, .fields)
        XCTAssertEqual(event.spots.count, 2)
    }

    func testBoardFit() {
        let bounds = CGRect(x: 8.5, y: 3.5, width: 10, height: 5)
        let narrow = BoardFit(bounds: bounds, frame: CGSize(width: 512, height: 900))
        XCTAssertEqual(narrow.center, CGPoint(x: 13.5, y: 6))
        XCTAssertEqual(narrow.size, 49.6)
        let short = BoardFit(bounds: bounds, frame: CGSize(width: 1200, height: 354))
        XCTAssertEqual(short.size, 67.6)
        let start = BoardFit(bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                             frame: CGSize(width: 900, height: 700))
        XCTAssertEqual(start.size, 190)

        let move = Spot(x: 19, y: 5, position: nil, owner: nil, terrain: nil)
        let expanded = BoardFit(bounds: bounds, placements: [move], frame: CGSize(width: 566, height: 900))
        XCTAssertEqual(expanded.center, CGPoint(x: 14, y: 6))
        XCTAssertEqual(expanded.size, 50)
    }

    func testMeepleIcons() throws {
        for terrain in Terrain.allCases {
            XCTAssertNotNil(terrain.icon, terrain.rawValue)
        }
    }

    @MainActor
    func testScoringEventsMatchTotals() async throws {
        let session = Session()
        var options = Options()
        options.roles = Array(repeating: "EASY", count: 5)
        options.delay = 0
        let task = Task { await session.start(options: options) }
        defer { session.stop(); task.cancel() }
        for _ in 0..<2000 {
            if session.game?.over == true { break }
            if let message = session.message { XCTFail(message); return }
            try await Task.sleep(for: .milliseconds(30))
        }
        let game = try XCTUnwrap(session.game)
        XCTAssertTrue(game.over)
        XCTAssertGreaterThan(game.players.reduce(0) { $0 + $1.score }, 0)
        for player in game.players {
            let events = try XCTUnwrap(player.scoreEvents)
            XCTAssertEqual(events.reduce(0) { $0 + $1.points }, player.score)
            XCTAssertEqual(Set(events.map(\.id)).count, events.count)
            XCTAssertTrue(events.allSatisfy { !$0.spots.isEmpty })
        }
        XCTAssertEqual(session.scoreQueue.count, game.players.reduce(0) { $0 + ($1.scoreEvents?.count ?? 0) })
    }

    @MainActor
    func testLocalRound() async throws {
        let session = Session()
        var options = Options()
        options.roles[1] = "HUMAN"
        options.names[0] = "Аня = 1"
        options.colors[0] = "GREEN"
        options.colors[1] = "#40AF09"
        options.width = 31
        options.height = 19
        options.hand = 2
        options.multiplier = 2
        let catalog = try await TileCatalog.load()
        let preset = try XCTUnwrap(catalog.presets.first { $0.id == "ORIGINAL" })
        options.quantities = Dictionary(uniqueKeysWithValues: zip(catalog.tiles, preset.counts))
        let task = Task { await session.start(options: options) }
        defer { session.stop() }
        func waitForTurn() async throws {
            for _ in 0..<500 {
                if !session.busy && session.game != nil { return }
                if let message = session.message { XCTFail(message); return }
                try await Task.sleep(for: .milliseconds(30))
            }
            XCTFail("No response from the engine")
        }
        try await waitForTurn()
        XCTAssertEqual(session.game?.players.first?.terrainScores.castle, 0)
        XCTAssertEqual(session.game?.players.first?.terrainScores.road, 0)
        XCTAssertEqual(session.game?.players.first?.terrainScores.monastery, 0)
        XCTAssertEqual(session.game?.players.first?.terrainScores.fields, 0)
        XCTAssertEqual(session.game?.gridWidth, 31)
        XCTAssertEqual(session.game?.gridHeight, 19)
        XCTAssertEqual(session.game?.players.first?.name, "Аня = 1")
        XCTAssertEqual(session.game?.players.first?.color.green, 108)
        XCTAssertEqual(session.game?.players.last?.color.green, 175)
        XCTAssertEqual(session.game?.stackSize, preset.counts.reduce(0, +) * 2 - 4)
        XCTAssertEqual(session.game?.handOfTiles.count, 2)
        session.send("select 1")
        try await waitForTurn()
        XCTAssertEqual(session.game?.selectedTile, 1)
        session.send("rotate RIGHT")
        try await waitForTurn()
        session.send("skip")
        try await waitForTurn()
        XCTAssertEqual(session.game?.activePlayer, 1)
        session.send("abort")
        try await waitForTurn()
        XCTAssertEqual(session.game?.over, true)
        session.stop()
        await task.value
    }
}
