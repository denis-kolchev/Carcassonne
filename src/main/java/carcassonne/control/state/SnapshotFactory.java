package carcassonne.control.state;

import java.util.ArrayList;
import java.util.List;

import carcassonne.control.snapshot.GamePhase;
import carcassonne.control.snapshot.GameSnapshot;
import carcassonne.control.snapshot.GridPosition;
import carcassonne.control.snapshot.MeeplePlacement;
import carcassonne.control.snapshot.PlacedMeeple;
import carcassonne.control.snapshot.PlacedTile;
import carcassonne.control.snapshot.PlayerSnapshot;
import carcassonne.control.snapshot.TileSnapshot;
import carcassonne.model.Meeple;
import carcassonne.model.Player;
import carcassonne.model.Round;
import carcassonne.model.grid.Grid;
import carcassonne.model.grid.GridSpot;
import carcassonne.model.terrain.TerrainType;
import carcassonne.model.tile.Tile;
import carcassonne.model.tile.TileStack;
import carcassonne.settings.GameSettings;

/**
 * Creates immutable {@link GameSnapshot snapshots} from the mutable game model. Must be called on the game logic thread.
 */
final class SnapshotFactory {

    private SnapshotFactory() {
        // static factory only
    }

    /**
     * Creates a snapshot of the current game.
     * @param phase is the current phase of the game.
     * @param round is the current round.
     * @param grid is the current grid.
     * @param tileStack is the current tile stack.
     * @param tileSelection is the tile choice of human players.
     * @param settings are the game settings.
     * @return the snapshot.
     */
    static GameSnapshot create(GamePhase phase, Round round, Grid grid, TileStack tileStack, TileSelection tileSelection, GameSettings settings) {
        if (phase == GamePhase.IDLE || round == null) {
            return GameSnapshot.IDLE;
        }
        Player activePlayer = round.getActivePlayer();
        boolean humanTurn = !activePlayer.isComputerControlled() && !tileSelection.getTiles().isEmpty();
        List<TileSnapshot> handOfTiles = List.of();
        int selectedTile = -1;
        List<GridPosition> tilePlacements = List.of();
        List<MeeplePlacement> meeplePlacements = List.of();
        List<Integer> winners = List.of();
        if (phase == GamePhase.PLACING_TILE && humanTurn) {
            handOfTiles = tileSelection.getTiles().stream().map(it -> new TileSnapshot(it.getType(), it.getRotation())).toList();
            selectedTile = tileSelection.getSelectedIndex();
            tilePlacements = grid.getPlaceableSpots(tileSelection.getSelected()).stream().map(it -> new GridPosition(it.getX(), it.getY())).toList();
        } else if (phase == GamePhase.PLACING_MEEPLE && humanTurn && activePlayer.hasFreeMeeples()) {
            Tile tile = tileSelection.getSelected();
            GridSpot spot = tile.getGridSpot();
            meeplePlacements = tile.getMeeplePositions(activePlayer, settings).stream()
                    .map(it -> new MeeplePlacement(spot.getX(), spot.getY(), it, tile.getTerrain(it)))
                    .toList();
        } else if (phase == GamePhase.GAME_OVER) {
            winners = round.getWinningPlayers().stream().map(Player::getNumber).toList();
        }
        List<PlacedTile> tiles = new ArrayList<>();
        List<PlacedMeeple> meeples = new ArrayList<>();
        for (int x = 0; x < grid.getWidth(); x++) {
            for (int y = 0; y < grid.getHeight(); y++) {
                Tile tile = grid.getSpot(x, y).getTile();
                if (tile != null) {
                    tiles.add(new PlacedTile(x, y, tile.getType(), tile.getRotation()));
                    if (tile.hasMeeple()) {
                        Meeple meeple = tile.getMeeple();
                        meeples.add(new PlacedMeeple(x, y, meeple.getPosition(), meeple.getOwner().getNumber(), meeple.getType()));
                    }
                }
            }
        }
        return new GameSnapshot(phase, grid.getWidth(), grid.getHeight(), tileStack.getSize(), createPlayers(round), activePlayer.getNumber(), tiles,
                meeples, handOfTiles, selectedTile, tilePlacements, meeplePlacements, winners);
    }

    private static List<PlayerSnapshot> createPlayers(Round round) {
        List<PlayerSnapshot> players = new ArrayList<>();
        for (int i = 0; i < round.getPlayerCount(); i++) {
            Player player = round.getPlayer(i);
            players.add(new PlayerSnapshot(player.getNumber(), player.getName(), player.getColor(), player.getScore(), player.getFreeMeeples(),
                    player.isComputerControlled(), new PlayerSnapshot.TerrainScores(player.getTerrainScore(TerrainType.CASTLE),
                            player.getTerrainScore(TerrainType.ROAD), player.getTerrainScore(TerrainType.MONASTERY),
                            player.getTerrainScore(TerrainType.FIELDS)), player.getScoreEvents()));
        }
        return players;
    }
}
