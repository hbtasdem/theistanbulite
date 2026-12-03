// iso.js
// ---------------------------------------------------------------------------
// Isometric maths in one place.
//
// The map is a grid of tiles. A tile is addressed by (gx, gy):
//   gx grows towards the bottom-RIGHT of the screen
//   gy grows towards the bottom-LEFT of the screen
// Tile (0, 0) is the top corner of the diamond-shaped map.
//
// Each tile is drawn as a 2:1 diamond, 64 px wide and 32 px tall.
// ---------------------------------------------------------------------------

export const TILE_W = 64;
export const TILE_H = 32;
export const HALF_W = TILE_W / 2;   // 32
export const HALF_H = TILE_H / 2;   // 16

export const MAP_SIZE = 14;          // the map is 14 x 14 tiles

// Convert a point in grid space to world pixels.
// Grid coordinates can be fractions: (gx + 0.5, gy + 0.5) is a tile's centre.
export function gridToWorld (gx, gy)
{
    return {
        x: (gx - gy) * HALF_W,
        y: (gx + gy) * HALF_H
    };
}

// World pixel position of the CENTRE of tile (gx, gy), on flat ground.
export function tileCenter (gx, gy)
{
    return gridToWorld(gx + 0.5, gy + 0.5);
}

// Used when drawing a prop around its own anchor point.
// a = offset along gx, b = offset along gy (both in tiles), z = height in px.
// Returns the pixel offset from the anchor.
export function project (a, b, z = 0)
{
    return {
        x: (a - b) * HALF_W,
        y: (a + b) * HALF_H - z
    };
}

// Is a world point inside the diamond of a tile whose centre is (cx, cy)?
export function pointInDiamond (px, py, cx, cy)
{
    return Math.abs(px - cx) / HALF_W + Math.abs(py - cy) / HALF_H <= 1;
}
