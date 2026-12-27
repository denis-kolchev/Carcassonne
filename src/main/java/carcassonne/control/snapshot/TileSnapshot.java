package carcassonne.control.snapshot;

import carcassonne.model.tile.TileRotation;
import carcassonne.model.tile.TileType;

/**
 * Immutable state of a tile that is not placed on the grid, e.g. a tile in the hand of a player.
 * @param type is the type of the tile.
 * @param rotation is the current rotation of the tile.
 */
public record TileSnapshot(TileType type, TileRotation rotation) {
}
