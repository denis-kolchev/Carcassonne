import SwiftUI

struct DeckSettings: View {
    @AppStorage(TileSkin.key) private var skin = TileSkin.icons
    @Binding var options: Options
    @State private var catalog: TileCatalog?
    @State private var failed = false

    var body: some View {
        Group {
            if let catalog, let defaults = catalog.presets.first {
                editor(catalog, defaults: defaults)
            } else if failed {
                Text("Не удалось загрузить наборы тайлов. Проверьте установку JDK 25.")
            } else {
                ProgressView("Загружаю наборы…")
            }
        }.task {
            guard catalog == nil else { return }
            do { catalog = try await TileCatalog.load() }
            catch { failed = true }
        }
    }

    private func editor(_ catalog: TileCatalog, defaults: TileCatalog.Preset) -> some View {
        let tiles = catalog.tiles
        let counts = tiles.indices.map { options.quantities[tiles[$0]] ?? defaults.counts[$0] }
        let total = counts.reduce(0, +) * options.multiplier
        let selected = catalog.presets.first { $0.counts == counts }
        return VStack(spacing: 12) {
            HStack {
                Menu(selected?.title ?? "Свой набор") {
                    ForEach(catalog.presets) { preset in
                        Button(preset.title) {
                            options.quantities = Dictionary(uniqueKeysWithValues: zip(tiles, preset.counts))
                        }
                    }
                }.frame(width: 180)
                Button("Перемешать") {
                    options.quantities = Dictionary(uniqueKeysWithValues: zip(tiles, counts.shuffled()))
                }.help("Случайно распределить количества между типами тайлов")
                Spacer()
                Stepper("Множитель ×\(options.multiplier)", value: $options.multiplier, in: 1...6)
            }
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 14) {
                    ForEach(tiles.indices, id: \.self) { i in
                        VStack {
                            Tile(type: tiles[i], rotation: "UP", x: nil, y: nil).card(skin)
                                .frame(width: 76, height: 76).opacity(counts[i] == 0 ? 0.4 : 1)
                            Stepper("\(counts[i])", value: Binding(get: { counts[i] }, set: { value in
                                if options.quantities.isEmpty {
                                    options.quantities = Dictionary(uniqueKeysWithValues: zip(tiles, counts))
                                }
                                options.quantities[tiles[i]] = value
                            }), in: 0...99).fixedSize()
                        }.help(tiles[i])
                    }
                }.padding(6)
            }
            if total == 0 {
                Text("Добавьте хотя бы один тайл.").foregroundStyle(.red)
            } else {
                Text("Тайлов в колоде · \(total)").bold()
            }
        }.padding()
    }
}
