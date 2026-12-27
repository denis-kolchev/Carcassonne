import SwiftUI

@main
struct CarcassonneApp: App {
    @StateObject private var session = Session()
    @State private var count = 2
    @State private var hand = 1
    @State private var roles = ["HUMAN", "MODERATE", "MODERATE", "MODERATE", "MODERATE"]
    @State private var confirm = false

    var body: some Scene {
        Window("Carcassonne", id: "game") {
            Group {
                if let game = session.game {
                    HStack(spacing: 0) {
                        Board(game: game, session: session)
                        sidebar(game).padding(20).frame(width: 300)
                    }
                } else {
                    setup
                }
            }
            .frame(minWidth: 880, minHeight: 680)
            .onAppear {
                NSApp.setActivationPolicy(.regular)
                NSApp.activate()
            }
            .onDisappear { session.stop() }
            .alert("Carcassonne", isPresented: Binding(get: { session.message != nil }, set: { _ in session.message = nil })) {
                Button("OK") { session.message = nil }
            } message: { Text(session.message ?? "") }
            .confirmationDialog("Завершить партию и подсчитать очки?", isPresented: $confirm) {
                Button("Завершить партию", role: .destructive) { session.send("abort") }
                Button("Отмена", role: .cancel) {}
            }
        }.defaultSize(width: 1150, height: 780)
    }

    private var setup: some View {
        VStack(spacing: 18) {
            Image(nsImage: NSImage(contentsOf: project.appending(path: "src/main/resources/splash.png")) ?? NSImage())
                .resizable().scaledToFit().frame(width: 350, height: 135)
            Text("Новая партия").font(.largeTitle.bold())
            Stepper("Игроки · \(count)", value: $count, in: 2...5)
            ForEach(0..<count, id: \.self) { index in
                Picker("Игрок \(index + 1)", selection: $roles[index]) {
                    Text("Человек").tag("HUMAN")
                    Text("Бот · легко").tag("EASY")
                    Text("Бот · средне").tag("MODERATE")
                    Text("Бот · сложно").tag("HARD")
                }
            }
            Stepper("Тайлов на руке · \(hand)", value: $hand, in: 1...5)
            if session.busy {
                ProgressView("Запускаю движок…")
            } else {
                Button("Начать игру") {
                    Task { await session.start(hand: hand, roles: Array(roles.prefix(count))) }
                }.keyboardShortcut(.defaultAction).controlSize(.large)
            }
        }.frame(width: 350).disabled(session.busy)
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
            Divider()
            if game.over {
                Label(game.players.filter { game.winners.contains($0.number) }.map(\.name).joined(separator: ", "),
                      systemImage: "trophy.fill").font(.title2.bold())
            } else if session.busy {
                ProgressView("Ход выполняется…")
            } else if game.phase == "PLACING_MEEPLE" {
                Text("Поставьте мипла").font(.title2.bold())
                Text("Нажмите на кружок на тайле или пропустите этот шаг.")
                Button("Без мипла") { session.send("skip") }.keyboardShortcut(.space, modifiers: [])
            } else {
                Text("Положите тайл").font(.title2.bold())
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 74))]) {
                    ForEach(game.handOfTiles.indices, id: \.self) { index in
                        Button { session.send("select \(index)") } label: {
                            game.handOfTiles[index].image.resizable().aspectRatio(1, contentMode: .fit)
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
                    Button("Завершить партию…") { confirm = true }
                }
            }
        }
    }
}
