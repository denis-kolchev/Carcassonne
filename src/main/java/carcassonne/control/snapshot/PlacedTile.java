package carcassonne.control.snapshot;

import carcassonne.model.tile.TileRotation;
import carcassonne.model.tile.TileType;

/**
 * Immutable state of a tile on the grid.
 * @param x is the x coordinate of the grid spot.
 * @param y is the y coordinate of the grid spot.
 * @param type is the type of the tile.
 * @param rotation is the rotation of the tile.
 */
public record PlacedTile(int x, int y, TileType type, TileRotation rotation) {
}
