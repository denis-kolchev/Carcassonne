package carcassonne.control.snapshot;

import carcassonne.model.grid.GridDirection;
import carcassonne.model.terrain.TerrainType;

/**
 * A legal position for a meeple of the active player.
 * @param x is the x coordinate of the grid spot of the tile.
 * @param y is the y coordinate of the grid spot of the tile.
 * @param position is the position on the tile.
 * @param terrain is the terrain at this position after rotation.
 */
public record MeeplePlacement(int x, int y, GridDirection position, TerrainType terrain) {
}
