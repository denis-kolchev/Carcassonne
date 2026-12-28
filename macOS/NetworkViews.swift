import SwiftUI

struct NetworkSetup: View {
    @ObservedObject var session: Session
    let options: Options
    @State private var address = ""
    @State private var port = "47825"
    @State private var name = ""
    private var validPort: UInt16? { UInt16(port).flatMap { $0 > 0 ? $0 : nil } }

    var body: some View {
        VStack(spacing: 10) {
            Divider()
            Label("Сетевая игра", systemImage: "network").font(.headline)
            TextField("Ваше имя", text: $name)
            HStack {
                TextField("Порт", text: $port).frame(width: 85)
                Button("Создать комнату") {
                    guard let port = validPort else { return }
                    var settings = options
                    if !name.trimmingCharacters(in: .whitespaces).isEmpty { settings.names[0] = String(name.prefix(20)) }
                    session.host(options: settings, port: port)
                }.disabled(validPort == nil || options.emptyDeck || !options.roles[1..<options.count].contains("HUMAN"))
            }
            Text("Вы — игрок 1. Для гостей выберите «Человек» у остальных игроков; боты останутся ботами.")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                TextField("IP или имя компьютера ведущего", text: $address)
                Button("Войти") {
                    guard let port = validPort else { return }
                    session.join(address: address.trimmingCharacters(in: .whitespacesAndNewlines), port: port, name: name)
                }.disabled(validPort == nil || address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            Text("Одна сеть или VPN. Через интернет нужен доступ к TCP-порту ведущего.")
                .font(.caption).foregroundStyle(.secondary)
        }.textFieldStyle(.roundedBorder)
    }
}

struct NetworkLobby: View {
    @ObservedObject var room: NetworkRoom
    @ObservedObject var session: Session

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Label("Сетевая партия", systemImage: "person.3.fill").font(.largeTitle.bold())
            Text(room.status).textSelection(.enabled)
            if room.isHost {
                Text("Адрес: \(ProcessInfo.processInfo.hostName) · порт \(room.port)").textSelection(.enabled)
                if !NetworkRoom.localAddresses.isEmpty {
                    Text("IP: " + NetworkRoom.localAddresses.joined(separator: ", ")).textSelection(.enabled)
                }
                Text("Передайте гостям IP-адрес или имя компьютера и порт.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            ForEach(room.seats) { seat in
                HStack {
                    Image(systemName: seat.connected ? "checkmark.circle.fill" : "clock")
                        .foregroundStyle(seat.connected ? .green : .secondary)
                    Text("\(seat.id + 1). \(seat.name)")
                    Spacer()
                    Text(seat.role == "HUMAN" ? (seat.connected ? "Готов" : "Ждём игрока") : "Бот")
                        .foregroundStyle(.secondary)
                }
            }
            if session.busy { ProgressView("Запускаю партию…") }
            HStack {
                Button("Выйти из комнаты") { session.stop() }
                Spacer()
                if room.isHost {
                    Button("Начать партию") { room.startGame() }
                        .disabled(!room.canStart).buttonStyle(.borderedProminent)
                } else if !room.connected {
                    Button("Подключиться снова") { room.reconnect() }
                } else {
                    Text("Ожидаем запуска ведущим").foregroundStyle(.secondary)
                }
            }
        }.padding(30).frame(width: 560)
    }
}

struct NetworkStatus: View {
    @ObservedObject var room: NetworkRoom
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(room.status, systemImage: "network").font(.caption)
            if !room.allPresent {
                Text("Пауза: ожидаем возвращения игрока.").font(.callout).foregroundStyle(.orange)
            }
            if !room.connected && !room.isHost {
                Button("Подключиться снова") { room.reconnect() }
            }
        }
    }
}
