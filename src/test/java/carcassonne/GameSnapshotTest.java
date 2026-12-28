package carcassonne;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.util.ArrayList;
import java.util.List;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import carcassonne.control.MainController;
import carcassonne.control.snapshot.GamePhase;
import carcassonne.control.snapshot.GameSnapshot;
import carcassonne.control.snapshot.GridPosition;
import carcassonne.control.snapshot.MeeplePlacement;
import carcassonne.control.snapshot.PlacedMeeple;
import carcassonne.control.snapshot.PlacedTile;
import carcassonne.control.snapshot.TileSnapshot;
import carcassonne.control.state.StateGameOver;
import carcassonne.control.state.StateManning;
import carcassonne.model.Player;
import carcassonne.model.grid.GridDirection;
import carcassonne.model.grid.GridSpot;
import carcassonne.model.terrain.RotationDirection;
import carcassonne.model.terrain.TerrainType;
import carcassonne.view.tertiary.GameStatisticsModel;
import carcassonne.model.tile.Tile;
import carcassonne.settings.GameSettings;
import carcassonne.testutils.TestGame;

/**
 * Tests regarding the immutable game snapshots for user interfaces.
 */
public class GameSnapshotTest extends CarcassonneTest {

    private static final int GRID_SIZE = 5;

    @Test
    @DisplayName("No game is running before the first round")
    void testIdleSnapshot() {
        assertSame(GameSnapshot.IDLE, game.getSnapshot());
        assertSame(GameSnapshot.IDLE, new MainController(new GameSettings()).getFacade().getSnapshot());
    }

    @Test
    @DisplayName("Snapshot of a new round")
    void testNewRound() {
        game.newRound(2, GRID_SIZE, GRID_SIZE);
        GameSnapshot snapshot = game.getSnapshot();

        assertEquals(GamePhase.PLACING_TILE, snapshot.phase());
        assertEquals(GRID_SIZE, snapshot.gridWidth());
        assertEquals(GRID_SIZE, snapshot.gridHeight());
        assertEquals(game.getTileStack().getSize(), snapshot.stackSize());
        assertEquals(2, snapshot.players().size());
        assertEquals(0, snapshot.activePlayer());
        GridSpot foundation = game.getGrid().getFoundation();
        Tile foundationTile = foundation.getTile();
        assertEquals(List.of(new PlacedTile(foundation.getX(), foundation.getY(), foundationTile.getType(), foundationTile.getRotation())),
                snapshot.tiles());
        assertTrue(snapshot.meeples().isEmpty());
        assertTrue(snapshot.winners().isEmpty());

        Player player = game.getRound().getActivePlayer();
        assertEquals(player.getHandOfTiles().stream().map(it -> new TileSnapshot(it.getType(), it.getRotation())).toList(), snapshot.handOfTiles());
        assertEquals(0, snapshot.selectedTile());
        assertTilePlacementsMatchGrid(snapshot);
    }

    @Test
    @DisplayName("Score breakdown matches the original statistics table and remains immutable")
    void testScoreBreakdown() {
        game.newRound(2, GRID_SIZE, GRID_SIZE);
        Player player = game.getRound().getPlayer(0);
        player.addPoints(12, TerrainType.CASTLE);
        player.addPoints(5, TerrainType.ROAD);
        player.addPoints(9, TerrainType.MONASTERY);
        player.addPoints(6, TerrainType.FIELDS);
        game.state().rotateTile(RotationDirection.RIGHT);
        GameSnapshot snapshot = game.getSnapshot();
        var scores = snapshot.players().getFirst().terrainScores();
        GameStatisticsModel original = new GameStatisticsModel(game.getRound());
        assertEquals(original.getValueAt(0, 1), scores.castle());
        assertEquals(original.getValueAt(0, 2), scores.road());
        assertEquals(original.getValueAt(0, 3), scores.monastery());
        assertEquals(original.getValueAt(0, 4), scores.fields());
        assertEquals(original.getValueAt(0, 5), snapshot.players().getFirst().score());
        assertEquals(0, snapshot.players().get(1).terrainScores().castle());
        player.addPoints(3, TerrainType.FIELDS);
        game.abort();
        assertEquals(6, scores.fields());
        assertEquals(9, game.getSnapshot().players().getFirst().terrainScores().fields());
        assertEquals(35, game.getSnapshot().players().getFirst().score());
    }

    @Test
    @DisplayName("Selecting and rotating a tile updates the snapshot")
    void testSelectionAndRotation() {
        settings.setTilesPerPlayer(3);
        game.newRound(2, GRID_SIZE, GRID_SIZE);
        assertEquals(3, game.getSnapshot().handOfTiles().size());

        game.state().selectTile(1);
        assertEquals(1, game.getSnapshot().selectedTile());
        assertTilePlacementsMatchGrid(game.getSnapshot());

        TileSnapshot before = game.getSnapshot().handOfTiles().get(1);
        game.state().rotateTile(RotationDirection.RIGHT);
        TileSnapshot after = game.getSnapshot().handOfTiles().get(1);
        assertEquals(before.type(), after.type());
        assertNotEquals(before.rotation(), after.rotation());
        assertTilePlacementsMatchGrid(game.getSnapshot());
    }

    @Test
    @DisplayName("Placing a tile and a meeple through the offered placements")
    void testPlacingThroughSnapshot() {
        game.newRound(2, GRID_SIZE, GRID_SIZE);
        for (int rotations = 0; game.getSnapshot().tilePlacements().isEmpty() && rotations < 4; rotations++) {
            game.state().rotateTile(RotationDirection.RIGHT); // next to the starting tile, every tile fits in some rotation
        }
        GameSnapshot snapshot = game.getSnapshot();
        GridPosition position = snapshot.tilePlacements().getFirst();

        game.state().placeTile(position.x(), position.y());
        assertState(StateManning.class);
        snapshot = game.getSnapshot();
        assertEquals(GamePhase.PLACING_MEEPLE, snapshot.phase());
        assertEquals(2, snapshot.tiles().size());
        assertTrue(snapshot.handOfTiles().isEmpty());
        assertTrue(snapshot.tilePlacements().isEmpty());
        Tile placedTile = game.getGrid().getSpot(position.x(), position.y()).getTile();
        List<GridDirection> expectedPositions = placedTile.getMeeplePositions(game.getRound().getActivePlayer(), settings);
        assertEquals(expectedPositions.stream().map(it -> new MeeplePlacement(position.x(), position.y(), it, placedTile.getTerrain(it))).toList(),
                snapshot.meeplePlacements());
        assertFalse(snapshot.meeplePlacements().isEmpty(), "Every tile offers at least one meeple position on an almost empty grid.");

        MeeplePlacement meeple = snapshot.meeplePlacements().getFirst();
        int freeMeeples = snapshot.players().getFirst().freeMeeples();
        game.state().placeMeeple(meeple.position());
        snapshot = game.getSnapshot();
        assertEquals(GamePhase.PLACING_TILE, snapshot.phase());
        assertEquals(1, snapshot.activePlayer());
        assertTrue(snapshot.meeplePlacements().isEmpty());
        if (snapshot.meeples().isEmpty()) { // the pattern was completed right away and the meeple returned
            assertEquals(freeMeeples, snapshot.players().getFirst().freeMeeples());
        } else {
            assertEquals(List.of(new PlacedMeeple(meeple.x(), meeple.y(), meeple.position(), 0, meeple.terrain())), snapshot.meeples());
            assertEquals(freeMeeples - 1, snapshot.players().getFirst().freeMeeples());
        }
    }

    @Test
    @DisplayName("Snapshot of an aborted game")
    void testGameOver() {
        game.newRound(2, GRID_SIZE, GRID_SIZE);
        game.abort();
        assertState(StateGameOver.class);
        GameSnapshot snapshot = game.getSnapshot();
        assertEquals(GamePhase.GAME_OVER, snapshot.phase());
        assertTrue(snapshot.handOfTiles().isEmpty());
        assertTrue(snapshot.tilePlacements().isEmpty());
        assertEquals(game.getRound().getWinningPlayers().stream().map(Player::getNumber).toList(), snapshot.winners());

        game.skipPostGameStatistics();
        assertSame(GameSnapshot.IDLE, game.getSnapshot());
    }

    @Test
    @DisplayName("Snapshots can't be modified")
    void testImmutability() {
        game.newRound(2, GRID_SIZE, GRID_SIZE);
        GameSnapshot snapshot = game.getSnapshot();
        assertThrows(UnsupportedOperationException.class, () -> snapshot.tiles().clear());
        assertThrows(UnsupportedOperationException.class, () -> snapshot.handOfTiles().clear());
        assertThrows(UnsupportedOperationException.class, () -> snapshot.players().clear());

        List<GridPosition> positions = new ArrayList<>(List.of(new GridPosition(0, 0)));
        GameSnapshot copy = new GameSnapshot(GamePhase.PLACING_TILE, 1, 1, 0, List.of(), 0, List.of(), List.of(), List.of(), -1, positions, List.of(),
                List.of());
        positions.clear();
        assertEquals(1, copy.tilePlacements().size());
    }

    @Test
    @DisplayName("The user interface receives the snapshots of a computer-only game")
    void testSnapshotsOfComputerGame() {
        List<GameSnapshot> snapshots = new ArrayList<>();
        TestGame computerGame = new TestGame(false, snapshots::add);
        computerGame.getSettings().setPlayerComputerControlled(true, 0);
        computerGame.getSettings().setPlayerComputerControlled(true, 1);
        computerGame.newRound(2, 4, 4);

        assertEquals(StateGameOver.class, computerGame.getState());
        assertSame(computerGame.getSnapshot(), snapshots.getLast());
        assertEquals(GamePhase.GAME_OVER, snapshots.getLast().phase());
        assertFalse(snapshots.getLast().winners().isEmpty());
        assertTrue(snapshots.stream().filter(it -> it.phase() == GamePhase.PLACING_TILE).count() > 1, "Every computer move should be published.");
        for (GameSnapshot snapshot : snapshots) {
            assertTrue(snapshot.handOfTiles().isEmpty() && snapshot.tilePlacements().isEmpty() && snapshot.meeplePlacements().isEmpty(),
                    "Computer players have no choices for the user interface.");
        }
        for (int i = 1; i < snapshots.size(); i++) {
            assertTrue(snapshots.get(i - 1).tiles().size() <= snapshots.get(i).tiles().size(), "Snapshots should be published in order.");
        }
    }

    private void assertTilePlacementsMatchGrid(GameSnapshot snapshot) {
        Tile selectedTile = List.copyOf(game.getRound().getActivePlayer().getHandOfTiles()).get(snapshot.selectedTile());
        List<GridPosition> expected = new ArrayList<>();
        for (int x = 0; x < game.getGrid().getWidth(); x++) {
            for (int y = 0; y < game.getGrid().getHeight(); y++) {
                if (game.getGrid().getSpot(x, y).isPlaceable(selectedTile, settings.isAllowingEnclaves())) {
                    expected.add(new GridPosition(x, y));
                }
            }
        }
        assertEquals(expected, snapshot.tilePlacements());
    }
}
