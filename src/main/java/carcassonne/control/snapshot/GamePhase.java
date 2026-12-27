package carcassonne.control.snapshot;

/**
 * The phase of the game, which determines what the active player can do.
 */
public enum GamePhase {
    /** No game is running. */
    IDLE,
    /** The active player places a tile. */
    PLACING_TILE,
    /** The active player may place a meeple on the tile they just placed. */
    PLACING_MEEPLE,
    /** The game is over and the final scores are known. */
    GAME_OVER
}
