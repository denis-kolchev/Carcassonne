import XCTest
@testable import Carcassonne

final class SessionTests: XCTestCase {
    @MainActor
    func testLocalRound() async throws {
        let session = Session()
        let task = Task { await session.start(hand: 2, roles: ["HUMAN", "HUMAN"]) }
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
