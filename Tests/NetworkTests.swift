import XCTest
import Network
@testable import Carcassonne

final class NetworkTests: XCTestCase {
    func testFraming() throws {
        var buffer = PacketBuffer()
        var data = try JSONEncoder().encode(RoomPacket(kind: "hello", name: "Аня\nИгрок"))
        data.append(10)
        XCTAssertTrue(try buffer.append(data.prefix(9)).isEmpty)
        var rest = Data(data.dropFirst(9))
        rest.append(data)
        let packets = try buffer.append(rest)
        XCTAssertEqual(packets.count, 2)
        XCTAssertEqual(packets[0].name, "Аня\nИгрок")
        XCTAssertThrowsError(try buffer.append(Data(repeating: 65, count: PacketBuffer.limit + 1)))
    }

    @MainActor
    private func wait(_ description: String, until predicate: () -> Bool) async throws {
        for _ in 0..<1000 {
            if predicate() { return }
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTFail("Timed out: \(description)")
        throw NetworkFailure.invalidPacket
    }

    @MainActor
    func testCommandValidationAgainstEngine() async throws {
        let session = Session()
        var options = Options()
        options.roles = Array(repeating: "HUMAN", count: 5)
        options.hand = 2
        let task = Task { await session.start(options: options) }
        defer { session.stop(); task.cancel() }
        try await wait("engine ready") { session.game != nil && !session.busy }
        var game = try XCTUnwrap(session.game)
        XCTAssertTrue(NetworkRoom.valid("select 1", game: game))
        for invalid in ["select -1", "select 2", "rotate UP", "rotate RIGHT\nabort", "abort", "tile 99999 99999", "meeple CENTER", "skip extra", " skip"] {
            XCTAssertFalse(NetworkRoom.valid(invalid, game: game), invalid)
        }
        for _ in 0..<4 where session.game?.tilePlacements.isEmpty == true {
            session.send("rotate RIGHT")
            try await wait("rotation") { !session.busy }
        }
        game = try XCTUnwrap(session.game)
        let spot = try XCTUnwrap(game.tilePlacements.first)
        let command = "tile \(spot.x) \(spot.y)"
        XCTAssertTrue(NetworkRoom.valid(command, game: game))
        session.send(command)
        try await wait("meeple phase") { !session.busy }
        game = try XCTUnwrap(session.game)
        XCTAssertEqual(game.phase, "PLACING_MEEPLE")
        XCTAssertFalse(NetworkRoom.valid(command, game: game))
        XCTAssertFalse(NetworkRoom.valid("rotate RIGHT", game: game))
        let position = try XCTUnwrap(game.meeplePlacements.first?.position)
        XCTAssertTrue(NetworkRoom.valid("meeple " + position, game: game))
        session.send("meeple " + position)
        try await wait("next turn") { !session.busy }
        XCTAssertEqual(session.game?.activePlayer, 1)
        session.send("abort")
        try await wait("game over") { !session.busy }
        XCTAssertFalse(NetworkRoom.valid("skip", game: try XCTUnwrap(session.game)))
        session.stop()
        await task.value
    }

    @MainActor
    func testNetworkRoundAndReconnect() async throws {
        let host = Session(), guest = Session(), third = Session()
        defer { guest.stop(); third.stop(); host.stop() }
        var options = Options()
        options.count = 3
        options.roles = Array(repeating: "HUMAN", count: 5)
        host.host(options: options, port: 0)
        let room = try XCTUnwrap(host.room)
        try await wait("listener ready") { room.connected || host.message != nil || room.status.hasPrefix("Не удалось") }
        if case .posix(.EPERM) = room.listenerError {
            throw XCTSkip("The execution sandbox prohibits opening TCP sockets. Run this test in Xcode or an unrestricted local terminal.")
        }
        XCTAssertTrue(room.connected, "\(host.message ?? room.status)")
        guard room.connected else { return }
        XCTAssertFalse(room.canStart)
        guest.join(address: "127.0.0.1", port: room.port, name: "Гость")
        try await wait("guest ready") { guest.room?.connected == true }
        XCTAssertFalse(room.canStart)
        third.join(address: "127.0.0.1", port: room.port, name: "Третий")
        try await wait("lobby ready") { room.canStart && third.room?.seats.count == 3 }
        XCTAssertEqual(guest.room?.localSeat, 1)
        XCTAssertEqual(third.room?.localSeat, 2)
        room.startGame()
        try await wait("initial snapshot") { host.game != nil && guest.game != nil && third.game != nil && !host.busy && !guest.busy && !third.busy }
        XCTAssertTrue(host.canPlay)
        XCTAssertFalse(guest.canPlay)
        XCTAssertEqual(guest.game?.players[1].name, "Гость")
        XCTAssertEqual(host.game?.tiles.count, guest.game?.tiles.count)
        let firstGame = try XCTUnwrap(host.game)
        XCTAssertFalse(NetworkRoom.valid("abort", game: firstGame))
        XCTAssertFalse(NetworkRoom.valid("tile 99999 99999", game: firstGame))
        XCTAssertFalse(NetworkRoom.valid("select -1", game: firstGame))
        XCTAssertFalse(NetworkRoom.valid("skip\nabort", game: firstGame))
        guest.room?.sendCommand("skip") // Bypass UI: host must reject another player's command.
        try await wait("rejection") { guest.message != nil }
        XCTAssertEqual(host.game?.activePlayer, 0)
        guest.message = nil
        host.send("skip")
        try await wait("guest turn") { guest.canPlay && !host.busy }
        XCTAssertEqual(host.game?.activePlayer, 1)
        XCTAssertFalse(host.canPlay)
        let before = guest.game?.handOfTiles.first?.rotation
        guest.send("rotate RIGHT")
        try await wait("rotation sync") { !guest.busy && guest.game?.handOfTiles.first?.rotation != before }
        XCTAssertEqual(host.game?.handOfTiles.first?.rotation, guest.game?.handOfTiles.first?.rotation)
        for _ in 0..<3 where guest.game?.tilePlacements.isEmpty == true {
            let revision = guest.room?.revision
            guest.send("rotate RIGHT")
            try await wait("find a valid orientation") { !guest.busy && guest.room?.revision != revision }
        }
        let placement = try XCTUnwrap(guest.game?.tilePlacements.first)
        guest.send("tile \(placement.x) \(placement.y)")
        try await wait("tile sync") { !guest.busy && guest.game?.phase == "PLACING_MEEPLE" }
        XCTAssertEqual(host.game?.tiles.count, guest.game?.tiles.count)
        guest.send("skip")
        try await wait("third turn") { third.canPlay }
        let guestRoom = try XCTUnwrap(guest.room)
        guestRoom.close() // Preserve the in-memory seat token for reconnection.
        try await wait("disconnect pause") { !room.allPresent && !third.canPlay }
        guestRoom.reconnect()
        try await wait("reconnected") { guestRoom.connected && room.allPresent && third.canPlay }
        XCTAssertEqual(guestRoom.localSeat, 1)
        third.send("skip")
        try await wait("host turn again") { host.canPlay && guest.game?.activePlayer == 0 }
        host.send("abort")
        try await wait("final results") { host.game?.over == true && guest.game?.over == true && third.game?.over == true && !guest.busy }
        XCTAssertEqual(host.game?.players.map(\.score), guest.game?.players.map(\.score))
        host.stop()
        try await wait("host departure") { !guestRoom.connected }
    }
}
