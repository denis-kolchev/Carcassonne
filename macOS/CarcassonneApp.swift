import SwiftUI

@main
struct CarcassonneApp: App {
    @AppStorage(TileSkin.key) private var skin = TileSkin.icons
    @StateObject private var session = Session()
    @StateObject private var preferences = Preferences()
    @State private var confirm = false
    @State private var showStatistics = false

    init() {
        // Apply the new art direction once, then respect subsequent skin choices.
        if !UserDefaults.standard.bool(forKey: "iconsStyleApplied") {
            UserDefaults.standard.set(TileSkin.icons.rawValue, forKey: TileSkin.key)
            UserDefaults.standard.set(true, forKey: "iconsStyleApplied")
        }
    }

    var body: some Scene {
        Window("Carcassonne", id: "game") {
            Group {
                if let game = session.game {
                    HStack(spacing: 0) {
                        Board(game: game, session: session)
                        sidebar(game).padding(20).frame(width: 300)
                    }
                } else if let room = session.room {
                    NetworkLobby(room: room, session: session)
                } else {
                    ScrollView { setup.padding(24).frame(maxWidth: .infinity) }
                }
            }
            .frame(minWidth: 880, minHeight: 680)
            .onAppear {
                NSApp.setActivationPolicy(.regular)
                NSApp.activate()
            }
            .onDisappear { session.stop() }
            .onChange(of: session.game?.over) { _, over in
                showStatistics = over == true && session.scoreQueue.isEmpty
            }
            .onChange(of: session.scoreQueue.isEmpty) { _, empty in
                if empty && session.game?.over == true { showStatistics = true }
            }
            .sheet(isPresented: $showStatistics) {
                if let game = session.game {
                    ScoreSummary(game: game)
                }
            }
            .alert("Carcassonne", isPresented: Binding(get: { session.message != nil }, set: { _ in session.message = nil })) {
                Button("OK") { session.message = nil }
            } message: { Text(session.message ?? "") }
            .confirmationDialog("Завершить партию и подсчитать очки?", isPresented: $confirm) {
                Button("Завершить партию", role: .destructive) { session.send("abort") }
                Button("Отмена", role: .cancel) {}
            }
        }.defaultSize(width: 1150, height: 780)
        .commands {
            CommandMenu("Игра") {
                SettingsLink { Text("Настройки партии…") }
                Toggle("Автомасштаб", isOn: $automatic)
                Divider()
                Button("Завершить партию…") { confirm = true }
                    .disabled(!session.canEnd)
            }
        }
        Settings {
            GameSettingsView(options: $preferences.options)
        }
    }

    @AppStorage("automaticBoardFit") private var automatic = false

    private var setup: some View {
        VStack(spacing: 12) {
            Image(nsImage: NSImage(contentsOf: project.appending(path: "src/main/resources/splash.png")) ?? NSImage())
                .resizable().scaledToFit().frame(width: 350, height: 135)
            Text("Новая партия").font(.largeTitle.bold())
            Stepper("Игроки · \(preferences.options.count)", value: $preferences.options.count, in: 2...5)
            ForEach(0..<preferences.options.count, id: \.self) { index in
                RolePicker(index: index, role: $preferences.options.roles[index])
            }
            Stepper("Тайлов на руке · \(preferences.options.hand)", value: $preferences.options.hand, in: 1...5)
            SettingsLink { Label("Настройки партии…", systemImage: "gearshape") }
            if preferences.options.emptyDeck {
                Text("Добавьте тайлы в настройках колоды.").foregroundStyle(.red)
            }
            if session.busy {
                ProgressView("Запускаю движок…")
            } else {
                Button("Начать игру") {
                    Task { await session.start(options: preferences.options) }
                }.disabled(preferences.options.emptyDeck).keyboardShortcut(.defaultAction).controlSize(.large)
            }
            NetworkSetup(session: session, options: preferences.options)
        }.frame(width: 400).disabled(session.busy)
    }

    private func sidebar(_ game: Game) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(game.over ? "Итоги" : "Игроки").font(.title.bold())
                Spacer()
                Label("\(game.stackSize)", systemImage: "square.stack.3d.up").help("Тайлов в стопке")
            }
            ForEach(game.players, id: \.number) { player in
                HStack {
                    Circle().fill(player.tint).frame(width: 14)
                    Text(player.name).bold()
                    Spacer()
                    Label("\(player.freeMeeples)", systemImage: "person.fill").foregroundStyle(.secondary)
                    Text("\(player.score)").font(.title2.monospacedDigit()).frame(minWidth: 40)
                }.padding(9).background(player.number == game.activePlayer && !game.over ? player.tint.opacity(0.17) : .clear,
                                         in: RoundedRectangle(cornerRadius: 9))
            }
            Button { showStatistics = true } label: {
                Label("Сводная таблица", systemImage: "tablecells")
            }
            Divider()
            if let room = session.room { NetworkStatus(room: room) }
            if game.over {
                Label(game.players.filter { game.winners.contains($0.number) }.map(\.name).joined(separator: ", "),
                      systemImage: "trophy.fill").font(.title2.bold())
            } else if session.busy {
                ProgressView("Ход выполняется…")
            } else if !session.canPlay {
                Text("Ожидаем ход игрока").font(.title2.bold())
                Text(game.players.first { $0.number == game.activePlayer }?.name ?? "")
                    .foregroundStyle(.secondary)
            } else if game.phase == "PLACING_MEEPLE" {
                Text("Поставьте мипла").font(.title2.bold())
                Text("Выберите фигурку на тайле или пропустите этот шаг.")
                Button("Без мипла") { session.send("skip") }.keyboardShortcut(.space, modifiers: [])
            } else {
                Text("Положите тайл").font(.title2.bold())
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 74))]) {
                    ForEach(game.handOfTiles.indices, id: \.self) { index in
                        Button { session.send("select \(index)") } label: {
                            game.handOfTiles[index].card(skin).aspectRatio(1, contentMode: .fit)
                                .padding(4).overlay(RoundedRectangle(cornerRadius: 6)
                                    .stroke(index == game.selectedTile ? Color.accentColor : .clear, lineWidth: 3))
                        }.buttonStyle(.plain).accessibilityLabel("Тайл \(index + 1)")
                    }
                }
                HStack {
                    Button { session.send("rotate LEFT") } label: { Image(systemName: "rotate.left") }
                        .keyboardShortcut(.leftArrow, modifiers: [])
                    Button { session.send("rotate RIGHT") } label: { Image(systemName: "rotate.right") }
                        .keyboardShortcut(.rightArrow, modifiers: [])
                    Spacer()
                    Button("Пропустить ход") { session.send("skip") }
                }
                Text(game.tilePlacements.isEmpty ? "Нет места. Поверните тайл или смените его." : "Нажмите на + на поле. Поворачивайте тайл стрелками ← →.")
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if game.over {
                Button("Новая партия") { session.stop() }.buttonStyle(.borderedProminent)
            } else {
                if session.busy {
                    Button("Прервать без подсчёта очков", role: .destructive) { session.stop() }
                } else {
                    Button("Завершить партию…") { confirm = true }.disabled(!session.canEnd)
                }
                if session.room != nil {
                    Button("Покинуть сетевую игру", role: .destructive) { session.stop() }
                }
            }
        }
    }
}


private struct ScoreSummary: View {
    let game: Game
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(game.over ? "Итоги партии" : "Текущий счёт").font(.title.bold())
            if game.over {
                Label(game.players.filter { game.winners.contains($0.number) }.map(\.name).joined(separator: ", "),
                      systemImage: "trophy.fill")
                    .font(.headline)
            }
            Table(game.players) {
                TableColumn("Игрок") { player in
                    HStack {
                        Circle().fill(player.tint).frame(width: 10, height: 10)
                        Text(player.name).lineLimit(1).help(player.name)
                    }
                }.width(min: 140, ideal: 180)
                TableColumn("Города") { Text("\($0.terrainScores.castle)") }
                TableColumn("Дороги") { Text("\($0.terrainScores.road)") }
                TableColumn("Монастыри") { Text("\($0.terrainScores.monastery)") }
                TableColumn("Поля") { Text("\($0.terrainScores.fields)") }
                TableColumn("Всего") { Text("\($0.score)").bold() }
            }
            .monospacedDigit()
            .frame(height: CGFloat(game.players.count * 32 + 40))
            Text("Очки за каждый тип территории и общий счёт.")
                .font(.callout).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Закрыть") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 760)
    }
}
