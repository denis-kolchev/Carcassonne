import SwiftUI

struct Options: Codable {
    var count = 2, hand = 1
    var roles = ["HUMAN", "MODERATE", "MODERATE", "MODERATE", "MODERATE"]
    var names = Array(repeating: "", count: 5)
    var colors = ["BLUE", "RED", "GREEN", "ORANGE", "PURPLE"]
    var width = 45, height = 27, multiplier = 1
    var delay = 400.0
    var shape = "ROUNDED_SQUARE"
    var fortify = false, enclaves = true, split = false
    var excluded = Set<String>()
    var quantities = [String: Int]()

    var arguments: [String] {
        var result = ["players=\(count)", "hand=\(hand)", "width=\(width)", "height=\(height)",
                      "multiplier=\(multiplier)", "delay=\(Int(delay))", "shape=\(shape)",
                      "fortify=\(fortify)", "enclaves=\(enclaves)", "split=\(split)"]
        for i in 0..<count {
            let name = names[i].components(separatedBy: .controlCharacters).joined(separator: " ")
            result += ["role.\(i)=\(roles[i])", "name.\(i)=\(name)", "color.\(i)=\(colors[i])"]
        }
        result += excluded.map { "disable.\($0)=true" }
        result += quantities.map { "tile.\($0.key)=\($0.value)" }
        return result
    }

    var emptyDeck: Bool { !quantities.isEmpty && quantities.values.allSatisfy { $0 == 0 } }
}

final class Preferences: ObservableObject {
    @Published var options: Options {
        didSet {
            UserDefaults.standard.set(try? JSONEncoder().encode(options), forKey: "roundOptions")
        }
    }

    init() {
        let data = UserDefaults.standard.data(forKey: "roundOptions") ?? Data()
        options = (try? JSONDecoder().decode(Options.self, from: data)) ?? Options()
    }
}

struct TileCatalog: Decodable {
    struct Preset: Decodable, Identifiable {
        let id: String
        let counts: [Int]
        var title: String {
            switch id {
            case "AUTHORS_CHOICE": "Авторский набор"
            case "ORIGINAL": "Классический набор"
            case "CASTLE_HEAVY": "Больше городов"
            case "LAND_OF_CATHEDRALS": "Земля соборов"
            case "NO_ROADS": "Без дорог"
            case "NO_MONASTERIES": "Без монастырей"
            default: id
            }
        }
    }
    let tiles: [String]
    let presets: [Preset]

    static func load() async throws -> TileCatalog {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [project.appending(path: "macOS/engine.sh").path, directory.path, "catalog"]
        let output = Pipe()
        process.standardOutput = output
        try process.run()
        let data = try output.fileHandleForReading.readToEnd() ?? Data()
        return try JSONDecoder().decode(Self.self, from: data)
    }
}

struct RolePicker: View {
    let index: Int
    @Binding var role: String
    var body: some View {
        Picker("Игрок \(index + 1)", selection: $role) {
            Text("Человек").tag("HUMAN")
            Text("Бот · легко").tag("EASY")
            Text("Бот · средне").tag("MODERATE")
            Text("Бот · сложно").tag("HARD")
        }
    }
}

struct GameSettingsView: View {
    @AppStorage(TileSkin.key) private var skin = TileSkin.icons
    @AppStorage("roundedTileCorners") private var roundedCorners = true
    @Binding var options: Options
    @State private var reset = false
    private let palette = ["BLUE":"Синий", "RED":"Красный", "GREEN":"Зелёный", "ORANGE":"Оранжевый",
                           "PURPLE":"Фиолетовый", "SKY":"Голубой", "TEAL":"Бирюзовый", "OLIVE":"Оливковый",
                           "BROWN":"Коричневый", "NAVY":"Тёмно-синий", "ROSE":"Розовый", "GRAPHITE":"Графитовый"]

    var body: some View {
        VStack {
            TabView {
                players.tabItem { Label("Игроки", systemImage: "person.2") }
                rules.tabItem { Label("Правила", systemImage: "book") }
                board.tabItem { Label("Поле и боты", systemImage: "square.grid.3x3") }
                VStack(spacing: 16) {
                    SkinPicker(selection: $skin)
                    Toggle("Скруглять свободные углы тайлов", isOn: $roundedCorners)
                    Text("Плавные углы в стиле окон macOS. Стыки тайлов остаются прямыми.")
                        .font(.caption).foregroundStyle(.secondary)
                }.tabItem { Label("Стиль", systemImage: "paintpalette") }
                DeckSettings(options: $options).tabItem { Label("Колода", systemImage: "square.stack") }
            }
            HStack {
                Text("Стиль меняется сразу. Остальные настройки — со следующей партии.").foregroundStyle(.secondary)
                Spacer()
                Button("Сбросить всё…") { reset = true }
                    .confirmationDialog("Вернуть исходные настройки?", isPresented: $reset) {
                        Button("Сбросить", role: .destructive) { options = Options(); skin = .classic; roundedCorners = true }
                    }
            }
        }.padding().frame(width: 620, height: 500)
    }

    private static let swatches: [String: UInt32] = [
        "BLUE": 0x0C54A0, "RED": 0x972527, "GREEN": 0x356C38, "ORANGE": 0xA55506,
        "PURPLE": 0x70306C, "SKY": 0x347CA9, "TEAL": 0x157171, "OLIVE": 0x827525,
        "BROWN": 0x6A4225, "NAVY": 0x213566, "ROSE": 0x984260, "GRAPHITE": 0x3E4348
    ]

    private func customColor(_ i: Int) -> Binding<Color> {
        Binding(get: {
            let code = options.colors[i]
            let rgb = Self.swatches[code] ?? UInt32(code.dropFirst(), radix: 16) ?? 0
            return Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
                         blue: Double(rgb & 255) / 255)
        }, set: { color in
            guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return }
            options.colors[i] = String(format: "#%02X%02X%02X", Int((rgb.redComponent * 255).rounded()),
                                       Int((rgb.greenComponent * 255).rounded()), Int((rgb.blueComponent * 255).rounded()))
        })
    }

    private var players: some View {
        Form {
            Stepper("Количество игроков · \(options.count)", value: $options.count, in: 2...5)
            ForEach(0..<options.count, id: \.self) { i in
                HStack {
                    TextField("Имя", text: $options.names[i], prompt: Text("Игрок \(i + 1)"))
                        .labelsHidden().textFieldStyle(.roundedBorder)
                        .onChange(of: options.names[i]) { _, name in
                            if name.count > 20 { options.names[i] = String(name.prefix(20)) }
                        }
                    RolePicker(index: i, role: $options.roles[i]).labelsHidden().frame(width: 150)
                    Picker("Цвет", selection: $options.colors[i]) {
                        if options.colors[i].hasPrefix("#") {
                            Text("Свой цвет").tag(options.colors[i])
                        }
                        ForEach(palette.keys.sorted(), id: \.self) { key in
                            Text(palette[key] ?? key).tag(key)
                        }
                    }.labelsHidden().frame(width: 135)
                    ColorPicker("Свой цвет", selection: customColor(i), supportsOpacity: false)
                        .labelsHidden().help("Выбрать свой цвет")
                }
            }
            Stepper("Тайлов на руке · \(options.hand)", value: $options.hand, in: 1...5)
        }.formStyle(.grouped)
    }

    private var rules: some View {
        Form {
            Section("Где можно ставить миплов") {
                ForEach([Terrain.castle, .road, .fields, .monastery], id: \.self) { terrain in
                    Toggle(terrain.role, isOn: Binding(get: { !options.excluded.contains(terrain.rawValue) }, set: { enabled in
                        if enabled { options.excluded.remove(terrain.rawValue) }
                        else { options.excluded.insert(terrain.rawValue) }
                    }))
                }
            }
            Section("Дополнительные правила") {
                Toggle("Разрешить окружать пустые клетки", isOn: $options.enclaves)
                Toggle("Разрешить добавлять миплов на свои объекты", isOn: $options.fortify)
                Toggle("Делить очки между лидерами при равенстве сил", isOn: $options.split)
            }
        }.formStyle(.grouped)
    }

    private var board: some View {
        Form {
            Section("Размер поля · \(options.width * options.height) клеток") {
                Stepper("Ширина · \(options.width)", value: $options.width, in: 3...99)
                Stepper("Высота · \(options.height)", value: $options.height, in: 3...99)
            }
            Section("Боты") {
                Picker("Предпочитаемая форма карты", selection: $options.shape) {
                    Text("Компас").tag("COMPASS")
                    Text("Ромб").tag("MANHATTAN")
                    Text("Круг").tag("EUCLIDEAN")
                    Text("Скруглённый квадрат").tag("ROUNDED_SQUARE")
                }
                Slider(value: $options.delay, in: 0...1500, step: 100) {
                    Text("Минимальное время хода · \(Int(options.delay)) мс")
                }
            }
        }.formStyle(.grouped)
    }
}
