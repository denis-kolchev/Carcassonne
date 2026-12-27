package carcassonne.control;

import java.io.PrintStream;
import java.lang.reflect.Proxy;
import java.util.ArrayList;
import java.util.List;
import java.util.Properties;
import java.util.StringJoiner;

import carcassonne.model.ai.Difficulty;
import carcassonne.model.grid.GridDirection;
import carcassonne.model.terrain.RotationDirection;
import carcassonne.model.terrain.TerrainType;
import carcassonne.model.tile.TileDistribution;
import carcassonne.model.tile.TileDistributionPreset;
import carcassonne.model.tile.TileType;
import carcassonne.settings.GameSettings;
import carcassonne.settings.PlayerColor;
import carcassonne.settings.PlayerColorPreset;
import carcassonne.util.MinkowskiDistance;

/** Local, line-oriented adapter. All controller calls run on the stdin reader thread. */
public final class SwiftBridge {
    private static final PrintStream OUTPUT = System.out;

    private SwiftBridge() {
    }

    public static void main(String[] args) throws Exception {
        System.setOut(System.err); // Keep model diagnostics out of the protocol.
        if (args.length == 1 && args[0].equals("catalog")) {
            OUTPUT.println(json(catalog()));
            return;
        }
        GameSettings settings = settings(args);
        MainController controller = new MainController(settings);
        // SwiftUI redraws from immutable snapshots and needs no incremental Swing callbacks.
        controller.connect((GameUserInterface) Proxy.newProxyInstance(GameUserInterface.class.getClassLoader(),
                new Class<?>[]{GameUserInterface.class}, (proxy, method, values) -> {
                    switch (method.getName()) {
                        case "stateChanged" -> OUTPUT.println(json(values[0]));
                        case "showMessage" -> OUTPUT.println(json(values[1]));
                        default -> { }
                    }
                    return null;
                }));
        controller.requestNewRound();
        OUTPUT.println("ready");
        var input = new java.io.BufferedReader(new java.io.InputStreamReader(System.in));
        for (String line; (line = input.readLine()) != null;) {
            String[] parts = line.split(" ");
            switch (parts[0]) {
                case "tile" -> controller.requestTilePlacement(Integer.parseInt(parts[1]), Integer.parseInt(parts[2]));
                case "select" -> controller.requestTileSelection(Integer.parseInt(parts[1]));
                case "rotate" -> controller.requestTileRotation(RotationDirection.valueOf(parts[1]));
                case "meeple" -> controller.requestMeeplePlacement(GridDirection.valueOf(parts[1]));
                case "skip" -> controller.requestSkip();
                case "abort" -> controller.requestAbortGame();
                default -> throw new IllegalArgumentException(line);
            }
            OUTPUT.println("ready");
        }
    }

    private record Preset(TileDistributionPreset id, List<Integer> counts) {}
    private record Catalog(List<TileType> tiles, List<Preset> presets) {}

    private static Catalog catalog() {
        var tiles = TileType.enabledTiles();
        var presets = new ArrayList<Preset>();
        for (var preset : TileDistributionPreset.values()) {
            var distribution = new TileDistribution();
            preset.applyTo(distribution);
            presets.add(new Preset(preset, tiles.stream().map(distribution::getQuantity).toList()));
        }
        return new Catalog(tiles, presets);
    }

    static GameSettings settings(String[] args) {
        Properties options = new Properties();
        for (String arg : args) {
            String[] pair = arg.split("=", 2);
            options.setProperty(pair[0], pair[1]);
        }
        var settings = new GameSettings();
        settings.setTilesPerPlayer(Integer.parseInt(options.getProperty("hand")));
        settings.setNumberOfPlayers(Integer.parseInt(options.getProperty("players")));
        settings.setGridWidth(Integer.parseInt(options.getProperty("width")));
        settings.setGridHeight(Integer.parseInt(options.getProperty("height")));
        settings.setStackSizeMultiplier(Integer.parseInt(options.getProperty("multiplier")));
        settings.setAIMoveDelay(Integer.parseInt(options.getProperty("delay")));
        settings.setDistanceMeasure(MinkowskiDistance.valueOf(options.getProperty("shape")));
        settings.setAllowFortifying(Boolean.parseBoolean(options.getProperty("fortify")));
        settings.setAllowEnclaves(Boolean.parseBoolean(options.getProperty("enclaves")));
        settings.setSplitPatternScore(Boolean.parseBoolean(options.getProperty("split")));
        for (var terrain : TerrainType.basicTerrain()) {
            if (options.containsKey("disable." + terrain.name())) {
                settings.toggleMeepleRule(terrain);
            }
        }
        for (var tile : TileType.enabledTiles()) {
            String count = options.getProperty("tile." + tile.name());
            if (count != null) {
                settings.getTileDistribution().setQuantity(tile, Integer.parseInt(count));
            }
        }
        for (int i = 0; i < settings.getNumberOfPlayers(); i++) {
            String role = options.getProperty("role." + i);
            boolean ai = !role.equals("HUMAN");
            settings.setPlayerComputerControlled(ai, i);
            String name = options.getProperty("name." + i);
            settings.setPlayerName(name.isBlank() ? (ai ? "Бот " : "Игрок ") + (i + 1) : name, i);
            String color = options.getProperty("color." + i);
            if (color.startsWith("#")) {
                int rgb = Integer.parseInt(color.substring(1), 16);
                settings.setPlayerColor(new PlayerColor(rgb >> 16, (rgb >> 8) & 255, rgb & 255), i);
            } else {
                settings.setPlayerColor(PlayerColorPreset.valueOf(color).getColor(), i);
            }
            if (ai) {
                settings.setDifficulty(Difficulty.valueOf(role), i);
            }
        }
        return settings;
    }

    // Only the primitive, enum, list and record types in GameSnapshot cross this boundary.
    private static String json(Object value) throws ReflectiveOperationException {
        return switch (value) {
            case String s -> "\"" + s.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", "\\n")
                    .replace("\r", "\\r").replace("\t", "\\t") + "\"";
            case Enum<?> e -> json(e.name());
            case Integer i -> i.toString();
            case Boolean b -> b.toString();
            case List<?> list -> {
                var items = new StringJoiner(",", "[", "]");
                for (Object item : list) {
                    items.add(json(item));
                }
                yield items.toString();
            }
            case Record record -> {
                var fields = new StringJoiner(",", "{", "}");
                for (var field : record.getClass().getRecordComponents()) {
                    fields.add(json(field.getName()) + ":" + json(field.getAccessor().invoke(record)));
                }
                yield fields.toString();
            }
            default -> throw new IllegalArgumentException(value.toString());
        };
    }
}
