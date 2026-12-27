package carcassonne.control.snapshot;

import java.util.List;

/**
 * Immutable state of the whole game, as a user interface needs it to present the game. A snapshot can be read from any
 * thread. It never changes: the game logic creates a new snapshot whenever the game changes. The choices of a human
 * player ({@link #handOfTiles() hand}, {@link #tilePlacements() tile placements} and {@link #meeplePlacements() meeple
 * placements}) are only given while it is the turn of a human player.
 * @param phase is the current phase of the game.
 * @param gridWidth is the width of the grid, or 0 if no game is running.
 * @param gridHeight is the height of the grid, or 0 if no game is running.
 * @param stackSize is the number of tiles left on the stack.
 * @param players are the players, ordered by their number.
 * @param activePlayer is the number of the active player, or -1 if no game is running.
 * @param tiles are the tiles on the grid.
 * @param meeples are the meeples on the grid.
 * @param handOfTiles are the tiles the active human player can choose from while placing a tile, ordered as the indices
 * of tile selection requests expect them.
 * @param selectedTile is the index of the selected tile in the hand, or -1 if there is no hand.
 * @param tilePlacements are the grid positions where the selected tile can be placed in its current rotation.
 * @param meeplePlacements are the positions where the active human player can place a meeple.
 * @param winners are the numbers of the players with the highest score once the game is over, otherwise empty.
 */
public record GameSnapshot(GamePhase phase, int gridWidth, int gridHeight, int stackSize, List<PlayerSnapshot> players, int activePlayer,
        List<PlacedTile> tiles, List<PlacedMeeple> meeples, List<TileSnapshot> handOfTiles, int selectedTile, List<GridPosition> tilePlacements,
        List<MeeplePlacement> meeplePlacements, List<Integer> winners) {

    /**
     * The snapshot while no game is running.
     */
    public static final GameSnapshot IDLE = new GameSnapshot(GamePhase.IDLE, 0, 0, 0, List.of(), -1, List.of(), List.of(), List.of(), -1, List.of(),
            List.of(), List.of());

    /**
     * Creates a snapshot and makes all lists unmodifiable copies.
     */
    public GameSnapshot {
        if (phase == null) {
            throw new IllegalArgumentException("The game phase can't be null.");
        }
        players = List.copyOf(players);
        tiles = List.copyOf(tiles);
        meeples = List.copyOf(meeples);
        handOfTiles = List.copyOf(handOfTiles);
        tilePlacements = List.copyOf(tilePlacements);
        meeplePlacements = List.copyOf(meeplePlacements);
        winners = List.copyOf(winners);
    }
}
