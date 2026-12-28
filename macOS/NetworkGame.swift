import Foundation
import Network
import Combine
import Darwin

// One authoritative engine on the host. Guests send intentions, never game state.
struct RoomSeat: Codable, Identifiable {
    var id: Int
    var name: String
    var role: String
    var connected: Bool
}

struct RoomPacket: Codable {
    var kind: String
    var version: Int = 1
    var token: String?
    var name: String?
    var seat: Int?
    var seats: [RoomSeat]?
    var state: String?
    var busy: Bool?
    var revision: Int?
    var command: String?
    var message: String?
}

struct PacketBuffer {
    static let limit = 16 * 1024 * 1024
    private var data = Data()

    mutating func append(_ bytes: Data) throws -> [RoomPacket] {
        data.append(bytes)
        var packets: [RoomPacket] = []
        while let end = data.firstIndex(of: 10) {
            guard data.distance(from: data.startIndex, to: end) <= Self.limit else { throw NetworkFailure.invalidPacket }
            packets.append(try JSONDecoder().decode(RoomPacket.self, from: data[..<end]))
            data.removeSubrange(...end)
        }
        guard data.count <= Self.limit else { throw NetworkFailure.invalidPacket }
        return packets
    }
}

enum NetworkFailure: Error { case invalidPacket }

@MainActor
final class GameConnection {
    let id = UUID()
    private let connection: NWConnection
    private var buffer = PacketBuffer()
    private var timer: Timer?
    private var heard = Date()
    private var closed = false
    private var pendingBytes = 0
    var receive: ((RoomPacket) -> Void)?
    var disconnected: (() -> Void)?
    var ready: (() -> Void)?

    init(_ connection: NWConnection) { self.connection = connection }

    func start() {
        connection.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                guard let self, !self.closed else { return }
                switch state {
                case .ready: self.ready?()
                case .failed, .cancelled: self.finish()
                default: break
                }
            }
        }
        connection.start(queue: .main)
        read()
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if Date().timeIntervalSince(self.heard) > 15 { self.finish() }
                else { self.send(RoomPacket(kind: "ping")) }
            }
        }
    }

    func send(_ packet: RoomPacket) {
        guard !closed, var bytes = try? JSONEncoder().encode(packet) else { return }
        bytes.append(10)
        guard pendingBytes + bytes.count <= PacketBuffer.limit * 2 else { finish(); return }
        let count = bytes.count
        pendingBytes += count
        connection.send(content: bytes, completion: .contentProcessed { [weak self] error in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.pendingBytes -= count
                if error != nil { self.finish() }
            }
        })
    }

    func close() {
        closed = true
        timer?.invalidate()
        timer = nil
        connection.stateUpdateHandler = nil
        connection.cancel()
    }

    private func finish() {
        guard !closed else { return }
        close()
        disconnected?()
    }

    private func read() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] bytes, _, complete, error in
            MainActor.assumeIsolated {
                guard let self, !self.closed else { return }
                if let bytes, !bytes.isEmpty {
                    self.heard = Date()
                    do {
                        for packet in try self.buffer.append(bytes) where packet.kind != "ping" {
                            self.receive?(packet)
                        }
                    } catch { self.finish(); return }
                }
                if complete || error != nil { self.finish() }
                else { self.read() }
            }
        }
    }
}

@MainActor
final class NetworkRoom: ObservableObject {
    @Published var seats: [RoomSeat] = []
    @Published var localSeat: Int?
    @Published var status = "Подключение…"
    @Published var connected = false
    @Published var started = false
    @Published var port: UInt16 = 0
    let isHost: Bool
    private weak var session: Session?
    private var options: Options
    private var listener: NWListener?
    private var peers: [UUID: GameConnection] = [:]
    private var assignments: [UUID: Int] = [:]
    private var tokens: [Int: String] = [:]
    private var server: GameConnection?
    private var token: String?
    private var address = ""
    private(set) var listenerError: NWError?
    private(set) var revision = 0
    private var snapshot: String?
    private var engineBusy = true
    private var observation: AnyCancellable?

    init(session: Session, host: Bool, options: Options = Options()) {
        self.session = session
        self.isHost = host
        self.options = options
        observation = objectWillChange.sink { [weak session] _ in session?.objectWillChange.send() }
    }

    static var localAddresses: [String] {
        var interfaces: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&interfaces) == 0 else { return [] }
        defer { freeifaddrs(interfaces) }
        var addresses: [String] = []
        var current = interfaces
        while let entry = current {
            defer { current = entry.pointee.ifa_next }
            guard let address = entry.pointee.ifa_addr,
                  address.pointee.sa_family == UInt8(AF_INET),
                  entry.pointee.ifa_flags & UInt32(IFF_UP) != 0,
                  entry.pointee.ifa_flags & UInt32(IFF_LOOPBACK) == 0 else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if getnameinfo(address, socklen_t(address.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 {
                addresses.append(String(cString: host))
            }
        }
        return Array(Set(addresses)).sorted()
    }

    var allPresent: Bool { seats.allSatisfy { $0.connected } }
    var canStart: Bool { isHost && connected && !started && allPresent }
    var canPlay: Bool {
        connected && started && allPresent && localSeat == session?.game?.activePlayer
    }

    func host(port: UInt16) throws {
        self.port = port
        localSeat = 0
        options.roles[0] = "HUMAN"
        seats = (0..<options.count).map { i in
            RoomSeat(id: i, name: options.names[i].isEmpty ? "Игрок \(i + 1)" : options.names[i],
                     role: options.roles[i], connected: i == 0 || options.roles[i] != "HUMAN")
        }
        let listener = try NWListener(using: .tcp, on: NWEndpoint.Port(rawValue: port)!)
        self.listener = listener
        listener.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                guard let self, self.listener != nil else { return }
                switch state {
                case .ready:
                    self.port = listener.port?.rawValue ?? port
                    self.connected = true
                    self.status = "Комната открыта · порт \(self.port)"
                case .waiting(let error):
                    self.listenerError = error
                    self.status = "Не удалось открыть комнату: \(error.localizedDescription)"
                case .failed(let error):
                    self.listenerError = error
                    self.session?.message = error.localizedDescription
                    self.session?.stop()
                default: break
                }
            }
        }
        listener.newConnectionHandler = { [weak self] connection in
            MainActor.assumeIsolated { self?.accept(connection) }
        }
        listener.start(queue: .main)
    }

    func join(address: String, port: UInt16, name: String) {
        self.address = address
        self.port = port
        options.names[0] = String(name.prefix(20))
        reconnect()
    }

    func reconnect() {
        guard !isHost else { return }
        server?.close()
        connected = false
        status = "Подключение к \(address):\(port)…"
        let peer = GameConnection(NWConnection(host: NWEndpoint.Host(address), port: NWEndpoint.Port(rawValue: port)!, using: .tcp))
        server = peer
        peer.ready = { [weak self, weak peer] in
            guard let self else { return }
            peer?.send(RoomPacket(kind: "hello", token: self.token, name: self.options.names[0]))
        }
        peer.receive = { [weak self] packet in self?.receiveFromHost(packet) }
        peer.disconnected = { [weak self] in
            guard let self else { return }
            self.connected = false
            self.status = "Связь потеряна. Проверьте адрес и доступность ведущего."
            self.session?.busy = false
        }
        peer.start()
    }

    func startGame() {
        guard canStart, let session else { return }
        started = true
        for seat in seats { options.names[seat.id] = seat.name }
        Task { [weak self] in
            guard let self, session.room === self else { return }
            await session.start(options: self.options, keepingRoom: true)
        }
    }

    func close() {
        listener?.stateUpdateHandler = nil
        listener?.newConnectionHandler = nil
        listener?.cancel()
        listener = nil
        for peer in peers.values { peer.close() }
        peers.removeAll()
        server?.close()
        server = nil
        connected = false
    }

    func publish(_ state: String? = nil, busy: Bool) {
        guard isHost else { return }
        if let state { snapshot = state }
        engineBusy = busy
        revision += 1
        broadcast(currentState)
    }

    func sendCommand(_ command: String) {
        server?.send(RoomPacket(kind: "command", revision: revision, command: command))
    }

    private var currentState: RoomPacket {
        RoomPacket(kind: "state", state: snapshot, busy: engineBusy, revision: revision)
    }

    private func broadcast(_ packet: RoomPacket) {
        for (id, peer) in peers where assignments[id] != nil { peer.send(packet) }
    }

    private func lobby() {
        broadcast(RoomPacket(kind: "lobby", seats: seats))
    }

    private func accept(_ connection: NWConnection) {
        guard peers.count < 12 else { connection.cancel(); return }
        let peer = GameConnection(connection)
        peers[peer.id] = peer
        peer.receive = { [weak self, weak peer] packet in
            guard let peer else { return }
            self?.receive(packet, from: peer)
        }
        peer.disconnected = { [weak self, weak peer] in
            guard let self, let peer else { return }
            self.peers.removeValue(forKey: peer.id)
            if let seat = self.assignments.removeValue(forKey: peer.id) {
                self.seats[seat].connected = false
                if !self.started { self.tokens.removeValue(forKey: seat) }
                self.lobby()
            }
        }
        peer.start()
        Task { [weak self, weak peer] in
            try? await Task.sleep(for: .seconds(10))
            guard let self, let peer, self.assignments[peer.id] == nil else { return }
            peer.close()
            self.peers.removeValue(forKey: peer.id)
        }
    }

    private func receive(_ packet: RoomPacket, from peer: GameConnection) {
        if assignments[peer.id] == nil {
            guard packet.kind == "hello", packet.version == 1 else {
                peer.send(RoomPacket(kind: "error", message: "Несовместимая версия сетевой игры.")); return
            }
            let returning = packet.token.flatMap { token in tokens.first { $0.value == token }?.key }
            let vacant = started ? nil : seats.first { $0.id != 0 && $0.role == "HUMAN" && !$0.connected }?.id
            guard let seat = returning ?? vacant else {
                peer.send(RoomPacket(kind: "error", message: "Нет свободных мест или партия уже началась.")); return
            }
            // A reconnect replaces the previous socket for this seat.
            for (id, assigned) in assignments where assigned == seat {
                peers.removeValue(forKey: id)?.close()
                assignments.removeValue(forKey: id)
            }
            if returning == nil {
                tokens[seat] = UUID().uuidString
                let name = String((packet.name ?? "").filter { !$0.isNewline && !$0.isASCIIControl }.prefix(20))
                if !name.trimmingCharacters(in: .whitespaces).isEmpty { seats[seat].name = name }
            }
            assignments[peer.id] = seat
            seats[seat].connected = true
            peer.send(RoomPacket(kind: "welcome", token: tokens[seat], seat: seat))
            lobby()
            if started { peer.send(currentState) }
            return
        }
        guard packet.kind == "command", let seat = assignments[peer.id], let session else { return }
        guard started, allPresent, !session.busy, packet.revision == revision,
              session.game?.activePlayer == seat, let game = session.game,
              let command = packet.command, Self.valid(command, game: game) else {
            peer.send(RoomPacket(kind: "rejected", message: "Ход отклонён: дождитесь своего хода и актуального состояния."))
            peer.send(currentState)
            return
        }
        session.writeCommand(command)
    }

    private func receiveFromHost(_ packet: RoomPacket) {
        guard packet.version == 1 else { session?.message = "Несовместимая версия сетевой игры."; close(); return }
        switch packet.kind {
        case "welcome":
            token = packet.token
            localSeat = packet.seat
            connected = true
            status = "Вы — игрок \((localSeat ?? 0) + 1)"
        case "lobby": seats = packet.seats ?? []
        case "state":
            revision = packet.revision ?? revision
            if let state = packet.state {
                do { try session?.applyState(state) }
                catch { session?.message = "Не удалось прочитать состояние партии."; close(); return }
                started = true
            }
            session?.busy = packet.busy ?? false
        case "error":
            status = packet.message ?? "Подключение отклонено."
            server?.close()
            connected = false
            session?.busy = false
        case "rejected": session?.message = packet.message
        default: break
        }
    }

    // Validate the complete command before it reaches the Java stdin parser.
    static func valid(_ command: String, game: Game) -> Bool {
        guard !game.over else { return false }
        let words = command.split(separator: " ").map(String.init)
        guard words.joined(separator: " ") == command else { return false }
        switch words.first {
        case "skip": return words.count == 1
        case "rotate": return game.phase == "PLACING_TILE" && words.count == 2 && ["LEFT", "RIGHT"].contains(words[1])
        case "select":
            return game.phase == "PLACING_TILE" && words.count == 2 && Int(words[1]).map { game.handOfTiles.indices.contains($0) } == true
        case "tile":
            return game.phase == "PLACING_TILE" && words.count == 3 && game.tilePlacements.contains { $0.x == Int(words[1]) && $0.y == Int(words[2]) }
        case "meeple":
            return game.phase == "PLACING_MEEPLE" && words.count == 2 && game.meeplePlacements.contains { $0.position == words[1] }
        default: return false
        }
    }
}

private extension Character {
    var isASCIIControl: Bool { asciiValue.map { $0 < 32 || $0 == 127 } ?? false }
}
