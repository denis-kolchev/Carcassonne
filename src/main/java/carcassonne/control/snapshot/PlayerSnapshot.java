package carcassonne.control.snapshot;

import carcassonne.settings.PlayerColor;

/**
 * Immutable state of a player.
 * @param number is the number of the player, which is also its index in the list of players.
 * @param name is the name of the player.
 * @param color is the color of the player.
 * @param score is the current score of the player.
 * @param terrainScores is the score breakdown used by the statistics table.
 * @param freeMeeples is the number of meeples the player can still place.
 * @param computerControlled is true if the player is controlled by the AI.
 */
public record PlayerSnapshot(int number, String name, PlayerColor color, int score, int freeMeeples, boolean computerControlled,
        TerrainScores terrainScores, java.util.List<carcassonne.model.Player.ScoreEvent> scoreEvents) {

    public record TerrainScores(int castle, int road, int monastery, int fields) {}
}
