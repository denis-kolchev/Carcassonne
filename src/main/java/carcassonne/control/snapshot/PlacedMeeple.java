package carcassonne.control.snapshot;

import carcassonne.model.grid.GridDirection;

/**
 * Immutable state of a meeple on the grid.
 * @param x is the x coordinate of the grid spot of the tile the meeple stands on.
 * @param y is the y coordinate of the grid spot of the tile the meeple stands on.
 * @param position is the position of the meeple on the tile.
 * @param owner is the number of the player who owns the meeple.
 */
public record PlacedMeeple(int x, int y, GridDirection position, int owner) {
}
