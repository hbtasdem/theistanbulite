// map.js
// ---------------------------------------------------------------------------
// The layout of the Galata Tower square: which tile is plaza, water or street,
// where the buildings and props stand, and which tiles can be walked on.
// No drawing happens here, only data.
// ---------------------------------------------------------------------------

import { MAP_SIZE } from './iso.js';

export const TILE = {
    PLAZA: 'plaza',
    WATER: 'water',
    STREET: 'street'
};

// A tiny seeded random number generator, so the cobblestones look
// the same every time the page loads. Returns numbers from 0 to 1.
export function makeRandom (seed)
{
    return function ()
    {
        seed = (seed + 0x6D2B79F5) | 0;
        let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
        t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
        return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
}

export function createMap ()
{
    const size = MAP_SIZE;

    // ---- Things that stand on the map -------------------------------------
    // Each footprint is a rectangle of tiles: (gx, gy) is its top tile,
    // w is how many tiles along gx, d how many along gy.

    const tower = { gx: 6, gy: 6, w: 2, d: 2 };

    const houses = [
        { gx: 3,  gy: 0, w: 2, d: 2, wall: 0xf1e3c6 },                // cream
        { gx: 6,  gy: 0, w: 2, d: 2, wall: 0xeab3ae },                // soft pink
        { gx: 10, gy: 0, w: 2, d: 2, wall: 0xa9c7dc },                // pale blue
        { gx: 12, gy: 3, w: 2, d: 2, wall: 0xe0a54f },                // ochre
        { gx: 12, gy: 8, w: 2, d: 2, wall: 0xf3dca6, teaHouse: true } // tea house
    ];

    const simitCart = { gx: 4, gy: 9 };

    const teaTables = [
        { gx: 11, gy: 11 },
        { gx: 13, gy: 11 }
    ];

    const avatarStart = { gx: 9, gy: 12 };

    // ---- Tiles --------------------------------------------------------------
    // tiles[gy][gx] = { type, h }   (h = how many px the tile is raised)

    const tiles = [];

    for (let gy = 0; gy < size; gy++)
    {
        const row = [];

        for (let gx = 0; gx < size; gx++)
        {
            let type = TILE.PLAZA;
            let h = 0;

            // The Golden Horn runs along the top-left edge (first two columns).
            if (gx <= 1)
            {
                type = TILE.WATER;
            }
            // A narrow street climbs away from the square at the back.
            // Each tile is a little higher than the one in front of it.
            else if ((gx === 8 || gx === 9) && gy <= 3)
            {
                type = TILE.STREET;
                h = (4 - gy) * 4;
            }

            row.push({ type, h });
        }

        tiles.push(row);
    }

    // ---- Blocked tiles --------------------------------------------------------
    // blocked[gy][gx] = true means nobody can stand there.

    const blocked = tiles.map(row => row.map(tile => tile.type === TILE.WATER));

    function blockArea (area)
    {
        const w = area.w || 1;
        const d = area.d || 1;

        for (let y = area.gy; y < area.gy + d; y++)
        {
            for (let x = area.gx; x < area.gx + w; x++)
            {
                blocked[y][x] = true;
            }
        }
    }

    blockArea(tower);
    houses.forEach(blockArea);
    blockArea(simitCart);
    teaTables.forEach(blockArea);

    // ---- Small helpers the rest of the game uses -----------------------------

    function inBounds (gx, gy)
    {
        return gx >= 0 && gy >= 0 && gx < size && gy < size;
    }

    function isWalkable (gx, gy)
    {
        return inBounds(gx, gy) && !blocked[gy][gx];
    }

    function heightAt (gx, gy)
    {
        return inBounds(gx, gy) ? tiles[gy][gx].h : 0;
    }

    // True if (gx, gy) touches the area, including diagonally,
    // but is not inside it.
    function isNextTo (gx, gy, area)
    {
        const w = area.w || 1;
        const d = area.d || 1;
        const inside = gx >= area.gx && gx < area.gx + w && gy >= area.gy && gy < area.gy + d;
        const near = gx >= area.gx - 1 && gx <= area.gx + w && gy >= area.gy - 1 && gy <= area.gy + d;

        return near && !inside;
    }

    return {
        size,
        tiles,
        blocked,
        tower,
        houses,
        simitCart,
        teaTables,
        avatarStart,
        inBounds,
        isWalkable,
        heightAt,
        isNextTo
    };
}
