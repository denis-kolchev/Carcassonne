package carcassonne.control;

import java.io.PrintStream;
import java.lang.reflect.Proxy;
import java.util.List;
import java.util.StringJoiner;

import carcassonne.model.ai.Difficulty;
import carcassonne.model.grid.GridDirection;
import carcassonne.model.terrain.RotationDirection;
import carcassonne.settings.GameSettings;

/** Local, line-oriented adapter. All controller calls run on the stdin reader thread. */
public final class SwiftBridge {
    private static final PrintStream OUTPUT = System.out;

    private SwiftBridge() {
    }

    public static void main(String[] args) throws Exception {
        System.setOut(System.err); // Keep model diagnostics out of the protocol.
        GameSettings settings = new GameSettings();
        settings.setTilesPerPlayer(Integer.parseInt(args[0]));
        settings.setNumberOfPlayers(args.length - 1);
        for (int i = 0; i < args.length - 1; i++) {
            String role = args[i + 1];
            boolean ai = !role.equals("HUMAN");
            settings.setPlayerComputerControlled(ai, i);
            settings.setPlayerName((ai ? "Бот " : "Игрок ") + (i + 1), i);
            if (ai) {
                settings.setDifficulty(Difficulty.valueOf(role), i);
            }
        }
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
