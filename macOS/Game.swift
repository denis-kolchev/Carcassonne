import SwiftUI

let project = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

struct Player: Decodable, Identifiable {
    var id: Int { number }
    struct RGB: Decodable {
        let red, green, blue: Double
    }
    struct TerrainScores: Decodable {
        let castle, road, monastery, fields: Int
    }
    struct ScoreEvent: Decodable {
        let id, points: Int
        let terrain: Terrain
        let spots: [Spot]
    }
    let scoreEvents: [ScoreEvent]?
    let terrainScores: TerrainScores
    let number, score, freeMeeples: Int
    let name: String
    let color: RGB
    var tint: Color { Color(red: color.red/255, green: color.green/255, blue: color.blue/255) }
}

struct Tile: Decodable {
    let type, rotation: String
    let x, y: Int?

    static let rotations = ["UP", "TILTED_RIGHT", "UPSIDE_DOWN", "TILTED_LEFT"]

    func image(_ skin: TileSkin, at spot: Spot? = nil) -> Image {
        let index = Self.rotations.firstIndex(of: rotation) ?? 0
        if let art = skin.artwork(type, turns: index, x: spot?.x ?? x ?? 0, y: spot?.y ?? y ?? 0) {
            return Image(decorative: art, scale: 2)
        }
        let base = project.appending(path: "src/main/resources/tiles/\(type)")
        for i in [index, index % 2, 0] {
            let path = base.path + "\(i).png"
            let key = NSImage.Name(path)
            if let cached = NSImage(named: key) { return Image(nsImage: cached) }
            if let image = NSImage(contentsOfFile: path) {
                image.setName(key)
                return Image(nsImage: image)
            }
        }
        return Image(systemName: "questionmark.square")
    }
}

struct Spot: Decodable, Hashable {
    let x, y: Int
    let position: String?
    let owner: Int?
    let terrain: Terrain?
}

enum Terrain: String, Decodable, CaseIterable {
    case castle = "CASTLE", road = "ROAD", fields = "FIELDS", monastery = "MONASTERY", other = "OTHER"

    var role: String {
        switch self {
        case .castle: "Рыцарь"
        case .road: "Разбойник"
        case .fields: "Крестьянин"
        case .monastery: "Монах"
        case .other: "Мипл"
        }
    }

    private static let icons = Dictionary(uniqueKeysWithValues: allCases.map { terrain in
        let path = project.appending(path: "src/main/resources/meeple/meeple_\(terrain.rawValue.lowercased()).png")
        return (terrain, NSImage(contentsOf: path))
    })

    var icon: NSImage? { Self.icons[self] ?? nil }
}

struct Game: Decodable {
    let phase: String
    let activePlayer, stackSize, selectedTile, gridWidth, gridHeight: Int
    let players: [Player]
    let tiles, handOfTiles: [Tile]
    let tilePlacements, meeplePlacements, meeples: [Spot]
    let winners: [Int]
    var over: Bool { phase == "GAME_OVER" }
}

@MainActor
final class Session: ObservableObject {
    @Published var game: Game?
    @Published var scoreQueue: [ScoreNotice] = []
    @Published var busy = false
    @Published var message: String?
    @Published var room: NetworkRoom?
    var canPlay: Bool { !busy && game?.over == false && (room?.canPlay ?? true) }
    var canEnd: Bool { game?.over == false && !busy && (room?.isHost ?? true) }
    private var engine: Process?
    private var input: FileHandle?

    func stop() {
        room?.close()
        room = nil
        stopEngine()
    }

    private func stopEngine() {
        try? input?.close()
        input = nil
        if engine?.isRunning == true { engine?.terminate() }
        engine = nil
        game = nil
        scoreQueue = []
        busy = false
    }

    func start(options: Options, keepingRoom: Bool = false) async {
        if keepingRoom { stopEngine() } else { stop() }
        busy = true
        let process = Process()
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [project.appending(path: "macOS/engine.sh").path, directory.path] + options.arguments
        let commands = Pipe(), output = Pipe()
        process.standardInput = commands
        process.standardOutput = output
        input = commands.fileHandleForWriting
        engine = process
        do {
            try process.run()
            let decoder = JSONDecoder()
            for try await line in output.fileHandleForReading.bytes.lines {
                guard engine === process else { return }
                if line == "ready" {
                    busy = false
                    room?.publish(busy: false)
                } else if line.hasPrefix("\"") {
                    message = try decoder.decode(String.self, from: Data(line.utf8))
                } else {
                    try applyState(line)
                    room?.publish(line, busy: busy)
                }
            }
            if engine === process {
                stop()
                message = "Движок остановился. Проверьте установку JDK 25 или новее и журнал запуска."
            }
        } catch {
            if engine === process {
                stop()
                message = error.localizedDescription
            }
        }
    }

    func host(options: Options, port: UInt16) {
        stop()
        let room = NetworkRoom(session: self, host: true, options: options)
        self.room = room
        do { try room.host(port: port) }
        catch { stop(); message = error.localizedDescription }
    }

    func join(address: String, port: UInt16, name: String) {
        stop()
        let room = NetworkRoom(session: self, host: false)
        self.room = room
        room.join(address: address, port: port, name: name)
    }

    func applyState(_ line: String) throws {
        let next = try JSONDecoder().decode(Game.self, from: Data(line.utf8))
        for player in next.players {
            let previous = game?.players.first { $0.id == player.id }?.scoreEvents?.count ?? 0
            for event in (player.scoreEvents ?? []).dropFirst(previous) {
                scoreQueue.append(ScoreNotice(player: player, event: event))
            }
        }
        game = next
    }

    func send(_ command: String) {
        guard command == "abort" ? canEnd : canPlay else { return }
        if let room, !room.isHost {
            busy = true
            room.sendCommand(command)
        } else {
            writeCommand(command)
        }
    }

    func writeCommand(_ command: String) {
        guard !busy, let input else { return }
        busy = true
        room?.publish(busy: true)
        do { try input.write(contentsOf: Data((command + "\n").utf8)) }
        catch { stop(); message = error.localizedDescription }
    }
}

struct ScoreNotice: Identifiable {
    let id = UUID()
    let player: Player
    let event: Player.ScoreEvent
}
