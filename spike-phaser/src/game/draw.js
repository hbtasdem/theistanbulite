// draw.js
// ---------------------------------------------------------------------------
// Drawing helpers. Everything in the scene is drawn here with Phaser Graphics
// commands (no image files).
//
// Each draw function draws around (0, 0), which is the point where the
// thing touches the ground (its "anchor"). textures.js turns these drawings
// into textures once at start-up, and Game.js places them as images.
//
// Light: it is golden hour and the sun is low on the LEFT, so faces turned to
// the left are bright, faces turned to the right are in shade, and shadows
// fall to the bottom-right.
// ---------------------------------------------------------------------------

import { HALF_W, HALF_H, tileCenter, gridToWorld, project } from './iso.js';
import { TILE, makeRandom } from './map.js';

// ---- Colour helpers ----------------------------------------------------------

// Make a colour brighter (f > 1) or darker (f < 1).
export function shade (color, f)
{
    const r = Math.min(255, Math.round(((color >> 16) & 255) * f));
    const g = Math.min(255, Math.round(((color >> 8) & 255) * f));
    const b = Math.min(255, Math.round((color & 255) * f));

    return (r << 16) | (g << 8) | b;
}

// Blend colour a towards colour b (t = 0 gives a, t = 1 gives b).
export function mix (a, b, t)
{
    const r = ((a >> 16) & 255) + ((((b >> 16) & 255) - ((a >> 16) & 255)) * t);
    const g = ((a >> 8) & 255) + ((((b >> 8) & 255) - ((a >> 8) & 255)) * t);
    const bl = (a & 255) + (((b & 255) - (a & 255)) * t);

    return (Math.round(r) << 16) | (Math.round(g) << 8) | Math.round(bl);
}

// ---- Small shape helpers ------------------------------------------------------

function poly (g, color, alpha, points)
{
    g.fillStyle(color, alpha);
    g.fillPoints(points, true);
}

function lerpPoint (a, b, t)
{
    return { x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t };
}

// Points around an ellipse (used to build shadows).
function ellipsePoints (cx, cy, rx, ry, count = 24)
{
    const points = [];

    for (let i = 0; i < count; i++)
    {
        const angle = (i / count) * Math.PI * 2;
        points.push({ x: cx + Math.cos(angle) * rx, y: cy + Math.sin(angle) * ry });
    }

    return points;
}

// The smallest convex shape around a set of points ("rubber band").
// Used so each shadow is ONE shape and never darkens twice where parts overlap.
function convexHull (points)
{
    const p = points.slice().sort((a, b) => (a.x === b.x ? a.y - b.y : a.x - b.x));
    const cross = (o, a, b) => (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x);
    const lower = [];
    const upper = [];

    for (const pt of p)
    {
        while (lower.length >= 2 && cross(lower[lower.length - 2], lower[lower.length - 1], pt) <= 0) { lower.pop(); }
        lower.push(pt);
    }

    for (let i = p.length - 1; i >= 0; i--)
    {
        const pt = p[i];
        while (upper.length >= 2 && cross(upper[upper.length - 2], upper[upper.length - 1], pt) <= 0) { upper.pop(); }
        upper.push(pt);
    }

    upper.pop();
    lower.pop();

    return lower.concat(upper);
}

// Where the shadow of a point `z` px above the ground lands (offset in px).
function shadowOffset (z)
{
    return { x: z * 0.8, y: z * 0.26 };
}

// An upright isometric cylinder centred at (cx, cy), from height z0 to z1.
// Drawn as thin vertical strips so it can be shaded from light (left)
// to dark (right), which makes it look round.
function cylinder (g, cx, cy, rx, ry, z0, z1, color, strips = 24)
{
    for (let i = 0; i < strips; i++)
    {
        const x0 = -rx + (2 * rx * i) / strips;
        const x1 = -rx + (2 * rx * (i + 1)) / strips;
        const e0 = ry * Math.sqrt(Math.max(0, 1 - (x0 / rx) ** 2));
        const e1 = ry * Math.sqrt(Math.max(0, 1 - (x1 / rx) ** 2));
        const t = (i + 0.5) / strips;   // 0 = left edge, 1 = right edge

        g.fillStyle(shade(color, 1.12 - 0.42 * t), 1);
        g.fillPoints([
            { x: cx + x0, y: cy - z1 + e0 },
            { x: cx + x1 + 0.6, y: cy - z1 + e1 },   // +0.6 hides hairline gaps
            { x: cx + x1 + 0.6, y: cy - z0 + e1 },
            { x: cx + x0, y: cy - z0 + e0 }
        ], true);
    }

    // Flat top.
    g.fillStyle(shade(color, 1.06), 1);
    g.fillEllipse(cx, cy - z1, rx * 2, ry * 2);
}

// A cone sitting on an ellipse at height z0, with its tip at height z1.
function cone (g, rx, ry, z0, z1, color, strips = 24)
{
    for (let i = 0; i < strips; i++)
    {
        const x0 = -rx + (2 * rx * i) / strips;
        const x1 = -rx + (2 * rx * (i + 1)) / strips;
        const e0 = ry * Math.sqrt(Math.max(0, 1 - (x0 / rx) ** 2));
        const e1 = ry * Math.sqrt(Math.max(0, 1 - (x1 / rx) ** 2));
        const t = (i + 0.5) / strips;

        g.fillStyle(shade(color, 1.3 - 0.55 * t), 1);
        g.fillTriangle(x0, -z0 + e0, x1 + 0.6, -z0 + e1, 0, -z1);
    }
}

// A box standing on the ground: a0..a1 along gx, b0..b1 along gy (in tiles),
// from height z0 to z1. Only the three visible faces are drawn.
function box (g, a0, a1, b0, b1, z0, z1, color, alpha = 1)
{
    const P = project;

    // Left face (faces bottom-left, in the sun)
    poly(g, color, alpha, [ P(a0, b1, z0), P(a1, b1, z0), P(a1, b1, z1), P(a0, b1, z1) ]);
    // Right face (faces bottom-right, in shade)
    poly(g, shade(color, 0.75), alpha, [ P(a1, b1, z0), P(a1, b0, z0), P(a1, b0, z1), P(a1, b1, z1) ]);
    // Top
    poly(g, shade(color, 1.1), alpha, [ P(a0, b0, z1), P(a1, b0, z1), P(a1, b1, z1), P(a0, b1, z1) ]);
}

// ---- Ground -----------------------------------------------------------------

export const QUAY_DEPTH = 18;   // how thick the edges of the square look

// Size of the ground texture (in world px, relative to world 0,0).
export const GROUND_BOUNDS = { left: -456, top: -8, width: 912, height: 490 };

// Draws every tile of the map, the quay edge and the long evening shadows.
export function drawGround (g, map)
{
    const rand = makeRandom(1348);
    const n = map.size;

    // Draw from the back of the map to the front, so nearer tiles
    // (and the sides of raised tiles) cover the ones behind them.
    for (let sum = 0; sum <= (n - 1) * 2; sum++)
    {
        for (let gx = 0; gx < n; gx++)
        {
            const gy = sum - gx;

            if (gy >= 0 && gy < n)
            {
                drawTile(g, map, gx, gy, rand);
            }
        }
    }

    drawStaticShadows(g, map);
}

function drawTile (g, map, gx, gy, rand)
{
    const n = map.size;
    const tile = map.tiles[gy][gx];
    const c = tileCenter(gx, gy);
    const cy = c.y - tile.h;

    const top = { x: c.x, y: cy - HALF_H };
    const right = { x: c.x + HALF_W, y: cy };
    const bottom = { x: c.x, y: cy + HALF_H };
    const left = { x: c.x - HALF_W, y: cy };
    const diamond = [ top, right, bottom, left ];

    // Tiles nearer the sun (left side of the map) are a touch brighter.
    const sunlight = 1 + 0.05 * (gy - gx) / n;

    // --- Side faces: raised street tiles and the front edges of the square ---
    const onFrontEdge = gx === n - 1 || gy === n - 1;
    const drop = tile.h + (onFrontEdge ? QUAY_DEPTH : 0);

    if (drop > 0)
    {
        let faceColor = 0xa89379;                            // quay stone

        if (tile.type === TILE.WATER) { faceColor = 0x2f6489; }
        if (tile.type === TILE.STREET) { faceColor = 0x7f7266; }

        const down = (p) => ({ x: p.x, y: p.y + drop });

        poly(g, faceColor, 1, [ left, bottom, down(bottom), down(left) ]);
        poly(g, shade(faceColor, 0.75), 1, [ bottom, right, down(right), down(bottom) ]);

        // A mortar line across the quay walls.
        if (onFrontEdge && tile.type === TILE.PLAZA)
        {
            const half = (p) => ({ x: p.x, y: p.y + drop * 0.5 });
            g.lineStyle(1, 0x6e5e4c, 0.35);
            g.strokePoints([ half(left), half(bottom), half(right) ], false);
        }
    }

    // --- Top of the tile ---
    if (tile.type === TILE.WATER)
    {
        const base = mix(0x3d76a0, 0x4b88b0, rand() * 0.7);

        poly(g, base, 1, diamond);
        g.lineStyle(1, 0x9cc4da, 0.12);
        g.strokePoints([ left, top, right ], false);
    }
    else if (tile.type === TILE.STREET)
    {
        // Dark grout, then a 3 x 3 grid of square setts.
        poly(g, shade(0x857767, sunlight), 1, diamond);

        // Point inside the tile: u goes top->right, v goes top->left (0..1).
        const at = (u, v) => ({
            x: top.x + u * (right.x - top.x) + v * (left.x - top.x),
            y: top.y + u * (right.y - top.y) + v * (left.y - top.y)
        });

        for (let i = 0; i < 3; i++)
        {
            for (let j = 0; j < 3; j++)
            {
                const u0 = i / 3 + 0.05, u1 = (i + 1) / 3 - 0.05;
                const v0 = j / 3 + 0.05, v1 = (j + 1) / 3 - 0.05;
                const color = shade(mix(0xa39482, 0xbfae98, rand()), sunlight);

                poly(g, color, 1, [ at(u0, v0), at(u1, v0), at(u1, v1), at(u0, v1) ]);
            }
        }
    }
    else
    {
        // Cobblestone plaza: warm grey-beige base with a few rounder stones.
        const base = shade(mix(0xc9b69b, 0xd8c3a2, rand()), sunlight);

        poly(g, base, 1, diamond);

        for (let i = 0; i < 6; i++)
        {
            const u = 0.2 + rand() * 0.6;
            const v = 0.2 + rand() * 0.6;
            const x = top.x + u * (right.x - top.x) + v * (left.x - top.x);
            const y = top.y + u * (right.y - top.y) + v * (left.y - top.y);

            g.fillStyle(shade(base, 0.9 + rand() * 0.18), 1);
            g.fillEllipse(x, y, 8 + rand() * 5, 4 + rand() * 2.5);
        }

        // Faint joints between the tiles.
        g.lineStyle(1, shade(base, 0.72), 0.35);
        g.strokePoints([ left, top, right ], false);

        // Pale curb stones along the edge of the water.
        if (map.tiles[gy][gx - 1] && map.tiles[gy][gx - 1].type === TILE.WATER)
        {
            const inward = { x: (right.x - top.x) * 0.2, y: (right.y - top.y) * 0.2 };

            poly(g, 0xeadcc0, 1, [ top, left, { x: left.x + inward.x, y: left.y + inward.y }, { x: top.x + inward.x, y: top.y + inward.y } ]);
        }
    }
}

// Long golden-hour shadows of the tower, the houses and the small props,
// painted straight onto the ground.
function drawStaticShadows (g, map)
{
    const color = 0x4a2a1a;
    const alpha = 0.2;

    // Tower: base circle + where the top of the walls lands + the tip of the roof.
    const t = map.tower;
    const tc = gridToWorld(t.gx + t.w / 2, t.gy + t.d / 2);
    const wallTop = shadowOffset(TOWER.wallTop);
    const tip = shadowOffset(TOWER.tip);

    poly(g, color, alpha, convexHull([
        ...ellipsePoints(tc.x, tc.y, 46, 23),
        ...ellipsePoints(tc.x + wallTop.x, tc.y + wallTop.y, 44, 22),
        { x: tc.x + tip.x, y: tc.y + tip.y }
    ]));

    // Houses: the footprint, the footprint moved by the wall height, and the roof tip.
    for (const house of map.houses)
    {
        const corners = [
            gridToWorld(house.gx, house.gy),
            gridToWorld(house.gx + house.w, house.gy),
            gridToWorld(house.gx + house.w, house.gy + house.d),
            gridToWorld(house.gx, house.gy + house.d)
        ];
        const wall = shadowOffset(HOUSE.wallHeight);
        const roof = shadowOffset(HOUSE.wallHeight + HOUSE.roofHeight);
        const centre = gridToWorld(house.gx + house.w / 2, house.gy + house.d / 2);

        poly(g, color, alpha, convexHull([
            ...corners,
            ...corners.map(p => ({ x: p.x + wall.x, y: p.y + wall.y })),
            { x: centre.x + roof.x, y: centre.y + roof.y }
        ]));
    }

    // Small soft shadows for the cart and the tables.
    for (const prop of [ map.simitCart, ...map.teaTables ])
    {
        const c = tileCenter(prop.gx, prop.gy);

        g.fillStyle(color, alpha);
        g.fillEllipse(c.x + 12, c.y + 4, 44, 18);
    }
}

// ---- Galata Tower --------------------------------------------------------------

export const TOWER = { wallTop: 192, tip: 262 };
export const TOWER_BOUNDS = { left: -58, top: -282, width: 116, height: 314 };

export function drawTower (g)
{
    const STONE = 0xc9b394;

    // Plinth and the tall stone body.
    cylinder(g, 0, 0, 47, 23.5, 0, 12, 0xa8937a);
    cylinder(g, 0, 0, 42, 21, 12, 150, STONE, 28);

    // Faint rings of stone courses on the front.
    g.lineStyle(1, 0x7d6a55, 0.28);

    for (const z of [ 40, 70, 100, 130 ])
    {
        const points = [];

        for (let i = 0; i <= 16; i++)
        {
            const x = -42 + (84 * i) / 16;
            points.push({ x, y: -z + 21 * Math.sqrt(Math.max(0, 1 - (x / 42) ** 2)) });
        }

        g.strokePoints(points, false);
    }

    // Wooden door at the bottom.
    g.fillStyle(0x4a3226, 1);
    g.fillRect(-6, -14, 12, 22);
    g.fillEllipse(0, -14, 12, 10);

    // Narrow window slits, placed around the front of the cylinder.
    g.fillStyle(0x3b2f2a, 1);

    [ 45, 80, 115 ].forEach((z, row) =>
    {
        for (const base of [ -0.8, 0.05, 0.85 ])
        {
            const angle = base + row * 0.3 - 0.3;      // 0 = facing us
            const x = 42 * Math.sin(angle);
            const y = -z + 21 * Math.cos(angle);
            const w = 3.4 * Math.cos(angle);

            if (w > 0.8)
            {
                g.fillRect(x - w / 2, y - 12, w, 12);
            }
        }
    });

    // Balcony floor that rings the tower near the top.
    cylinder(g, 0, 0, 50, 25, 150, 155, 0x9c8770);

    // Railing posts on the far side of the balcony (behind the upper walls).
    railing(g, -1);

    // Upper room with arched windows.
    cylinder(g, 0, 0, 37, 18.5, 155, 186, 0xd2bd9e);

    for (const angle of [ -1.1, -0.55, 0, 0.55, 1.1 ])
    {
        const x = 37 * Math.sin(angle);
        const y = -161 + 18.5 * Math.cos(angle);
        const w = 7 * Math.cos(angle);

        g.fillStyle(0x2e2420, 1);
        g.fillRect(x - w / 2, y - 12, w, 12);
        g.fillEllipse(x, y - 12, w, w * 0.9);
    }

    // Railing on the near side (in front of the upper walls).
    railing(g, 1);

    // Cornice and the pointed conical roof.
    cylinder(g, 0, 0, 41, 20.5, 186, TOWER.wallTop, 0xb39e82);
    cone(g, 44, 22, TOWER.wallTop, TOWER.tip, 0x46505e);

    // Little golden finial on top.
    g.lineStyle(2, 0xd8b25a, 1);
    g.lineBetween(0, -TOWER.tip, 0, -TOWER.tip - 10);
    g.fillStyle(0xe8c46a, 1);
    g.fillCircle(0, -TOWER.tip - 11, 2.2);
}

// side = 1 draws the front half of the balcony railing, -1 the back half.
function railing (g, side)
{
    const rx = 50, ry = 25, floor = 155, height = 8;
    const tops = [];

    g.lineStyle(1.4, side > 0 ? 0x6d5a48 : 0x5a4a3c, 1);

    for (let i = 0; i <= 20; i++)
    {
        const x = -rx + (2 * rx * i) / 20;
        const y = -floor + side * ry * Math.sqrt(Math.max(0, 1 - (x / rx) ** 2));

        g.lineBetween(x, y, x, y - height);
        tops.push({ x, y: y - height });
    }

    g.strokePoints(tops, false);
}

// ---- Houses ---------------------------------------------------------------------

export const HOUSE = { wallHeight: 56, roofHeight: 30 };
export const HOUSE_BOUNDS = { left: -80, top: -104, width: 160, height: 146 };

// house: { w, d, wall, teaHouse } from map.js. Anchor = centre of the footprint.
export function drawHouse (g, house, seed)
{
    const rand = makeRandom(seed);
    const P = project;
    const W = house.w / 2;
    const D = house.d / 2;
    const H = HOUSE.wallHeight;

    const wallLit = mix(house.wall, 0xffc27a, 0.12);   // warm sunlight
    const wallShade = shade(house.wall, 0.74);

    // Points on the two visible walls. u goes 0..1 along the wall.
    const leftWall = (u, z) => P(-W + u * house.w, D, z);
    const rightWall = (u, z) => P(W, D - u * house.d, z);

    // Walls.
    poly(g, wallLit, 1, [ leftWall(0, 0), leftWall(1, 0), leftWall(1, H), leftWall(0, H) ]);
    poly(g, wallShade, 1, [ rightWall(0, 0), rightWall(1, 0), rightWall(1, H), rightWall(0, H) ]);

    // Darker stone base along the bottom.
    poly(g, shade(wallLit, 0.82), 1, [ leftWall(0, 0), leftWall(1, 0), leftWall(1, 5), leftWall(0, 5) ]);
    poly(g, shade(wallShade, 0.82), 1, [ rightWall(0, 0), rightWall(1, 0), rightWall(1, 5), rightWall(0, 5) ]);

    // A window: white frame, then glass. Some windows glow warmly.
    const windowOn = (wall, u0, u1, z0, z1, lit) =>
    {
        const inset = 0.025;

        poly(g, lit ? 0xf8f0e2 : 0xd9d0c2, 1, [ wall(u0, z0), wall(u1, z0), wall(u1, z1), wall(u0, z1) ]);

        const glass = rand() < 0.35 ? 0xffcf73 : 0x3c4b5e;

        poly(g, lit ? glass : shade(glass, 0.8), 1, [
            wall(u0 + inset, z0 + 2), wall(u1 - inset, z0 + 2), wall(u1 - inset, z1 - 2), wall(u0 + inset, z1 - 2)
        ]);
    };

    // Ground floor: a door in the middle of the sunny wall, windows either side.
    poly(g, 0xf0e6d4, 1, [ leftWall(0.41, 0), leftWall(0.59, 0), leftWall(0.59, 26), leftWall(0.41, 26) ]);
    poly(g, 0x7a4a2e, 1, [ leftWall(0.43, 0), leftWall(0.57, 0), leftWall(0.57, 24), leftWall(0.43, 24) ]);
    windowOn(leftWall, 0.12, 0.3, 10, 26, true);
    windowOn(leftWall, 0.7, 0.88, 10, 26, true);

    // Upper floor.
    windowOn(leftWall, 0.1, 0.28, 33, 49, true);
    windowOn(leftWall, 0.41, 0.59, 33, 49, true);
    windowOn(leftWall, 0.72, 0.9, 33, 49, true);

    windowOn(rightWall, 0.18, 0.38, 10, 26, false);
    windowOn(rightWall, 0.62, 0.82, 10, 26, false);
    windowOn(rightWall, 0.18, 0.38, 33, 49, false);
    windowOn(rightWall, 0.62, 0.82, 33, 49, false);

    // Corner edge and a pale cornice under the roof.
    g.lineStyle(1, shade(house.wall, 0.55), 0.5);
    g.lineBetween(leftWall(1, 0).x, leftWall(1, 0).y, leftWall(1, H).x, leftWall(1, H).y);
    g.lineStyle(2, shade(wallLit, 1.12), 1);
    g.strokePoints([ leftWall(0, H - 1), leftWall(1, H - 1), rightWall(1, H - 1) ], false);

    // Tea house: a striped awning over the door.
    if (house.teaHouse)
    {
        for (let i = 0; i < 8; i++)
        {
            const u0 = 0.1 + i * 0.1;
            const u1 = u0 + 0.1;
            const out = 0.32;   // how far the awning sticks out (in tiles)

            poly(g, i % 2 === 0 ? 0x3f7d5a : 0xf6ecd6, 1, [
                P(-W + u0 * house.w, D, 31), P(-W + u1 * house.w, D, 31),
                P(-W + u1 * house.w, D + out, 22), P(-W + u0 * house.w, D + out, 22)
            ]);
        }
    }

    // Terracotta hip roof with a little overhang.
    const o = 0.16;
    const back = P(-W - o, -D - o, H);
    const right = P(W + o, -D - o, H);
    const front = P(W + o, D + o, H);
    const left = P(-W - o, D + o, H);
    const apex = P(0, 0, H + HOUSE.roofHeight);

    poly(g, 0x8c3f27, 1, [ back, right, apex ]);
    poly(g, 0x9c4529, 1, [ left, back, apex ]);
    poly(g, 0xa34a2c, 1, [ right, front, apex ]);   // shaded side
    poly(g, 0xd2693f, 1, [ front, left, apex ]);    // sunny side

    // Rows of roof tiles.
    g.lineStyle(1, 0x7a3420, 0.35);

    for (let k = 1; k < 5; k++)
    {
        const a = lerpPoint(front, left, k / 5);
        const b = lerpPoint(right, front, k / 5);

        g.lineBetween(a.x, a.y, apex.x, apex.y);
        g.lineBetween(b.x, b.y, apex.x, apex.y);
    }

    g.lineStyle(1.5, 0x7a3420, 0.8);
    g.strokePoints([ right, front, left ], false);
}

// ---- Simit cart ------------------------------------------------------------------

export const PROP_BOUNDS = { left: -34, top: -66, width: 68, height: 84 };

export function drawSimitCart (g)
{
    const P = project;

    // Red cart body with a gold trim.
    box(g, -0.32, 0.32, -0.18, 0.18, 8, 26, 0xc8352e);
    g.lineStyle(1.5, 0xf0c04a, 1);
    g.strokePoints([ P(-0.32, 0.18, 24), P(0.32, 0.18, 24), P(0.32, -0.18, 24) ], false);

    // Wheels on the near side.
    for (const a of [ -0.16, 0.18 ])
    {
        const w = P(a, 0.2, 7);

        g.fillStyle(0x3a2a22, 1);
        g.fillCircle(w.x, w.y, 7);
        g.fillStyle(0x8a6a4a, 1);
        g.fillCircle(w.x, w.y, 2);
    }

    // Handles.
    g.lineStyle(2, 0x5a3a2a, 1);
    const h0 = P(0.32, -0.1, 22), h1 = P(0.55, -0.1, 25);
    const h2 = P(0.32, 0.1, 22), h3 = P(0.55, 0.1, 25);
    g.lineBetween(h0.x, h0.y, h1.x, h1.y);
    g.lineBetween(h2.x, h2.y, h3.x, h3.y);

    // Glass display case.
    box(g, -0.26, 0.26, -0.14, 0.14, 26, 38, 0xfff8ea, 0.4);
    g.lineStyle(1, 0xf2e6d0, 0.9);
    g.strokePoints([ P(-0.26, 0.14, 38), P(0.26, 0.14, 38), P(0.26, -0.14, 38), P(-0.26, -0.14, 38) ], true);

    // A pyramid of simits on top: 3, then 2, then 1.
    [ { n: 3, z: 39 }, { n: 2, z: 43 }, { n: 1, z: 47 } ].forEach(row =>
    {
        for (let i = 0; i < row.n; i++)
        {
            const p = P((i - (row.n - 1) / 2) * 0.17, 0, row.z);
            drawSimit(g, p.x, p.y);
        }
    });
}

function drawSimit (g, x, y)
{
    g.fillStyle(0xa8652a, 1);
    g.fillEllipse(x, y, 13, 6.5);              // crust
    g.fillStyle(0xd4904c, 1);
    g.fillEllipse(x - 0.6, y - 0.8, 10.5, 4.6); // shiny top
    g.fillStyle(0x6b3d1c, 1);
    g.fillEllipse(x, y, 4.2, 1.9);             // the hole
    g.fillStyle(0xfbe8c0, 1);                  // sesame seeds

    for (const [ sx, sy ] of [ [ -4, -1 ], [ 3.5, -1.5 ], [ -1, -2.2 ], [ 1.5, 1.4 ], [ -3, 1.2 ] ])
    {
        g.fillRect(x + sx, y + sy, 1, 1);
    }
}

// ---- Tea table ---------------------------------------------------------------------

export function drawTeaTable (g)
{
    const P = project;

    // Two little wooden stools.
    for (const [ a, b ] of [ [ -0.3, 0.12 ], [ 0.28, -0.14 ] ])
    {
        const s = P(a, b, 0);
        cylinder(g, s.x, s.y, 5.5, 2.75, 0, 9, 0x9a6a3e, 8);
    }

    // Table leg, foot and round top.
    g.fillStyle(0x3a2a22, 1);
    g.fillEllipse(0, 0, 10, 4);
    g.fillRect(-1.2, -14, 2.4, 14);
    g.fillStyle(0x6e4527, 1);
    g.fillEllipse(0, -13, 26, 13);
    g.fillStyle(0x8b5a34, 1);
    g.fillEllipse(0, -14.5, 25, 12);

    // Two tulip-shaped tea glasses on white saucers.
    for (const [ x, y ] of [ [ -5, -15 ], [ 5, -13 ] ])
    {
        g.fillStyle(0xf7f3ea, 1);
        g.fillEllipse(x, y, 8, 3.4);
        g.fillStyle(0xb0441c, 1);
        g.fillPoints([
            { x: x - 1.6, y: y }, { x: x + 1.6, y: y }, { x: x + 1, y: y - 3 },
            { x: x + 2.1, y: y - 7 }, { x: x - 2.1, y: y - 7 }, { x: x - 1, y: y - 3 }
        ], true);
        g.fillStyle(0xe8a27c, 1);
        g.fillEllipse(x, y - 7, 4.2, 1.4);     // rim
        g.fillStyle(0xffffff, 0.8);
        g.fillRect(x - 1.4, y - 6, 0.8, 3);    // glint
    }
}

// ---- Characters ------------------------------------------------------------------

export const AVATAR_BOUNDS = { left: -14, top: -55, width: 28, height: 58 };
export const SHADOW_BOUNDS = { left: -14, top: -7, width: 28, height: 14 };
export const CAT_BOUNDS = { left: -16, top: -26, width: 32, height: 28 };

// A soft oval shadow, placed under the avatar and the cats.
export function drawShadow (g)
{
    g.fillStyle(0x2a1a10, 0.3);
    g.fillEllipse(0, 0, 26, 11);
}

// Placeholder avatar: a simple figure facing right, feet at (0, 0).
export function drawAvatar (g)
{
    // Legs and shoes.
    g.fillStyle(0x3b3550, 1);
    g.fillRoundedRect(-6, -15, 5, 14, 2);
    g.fillRoundedRect(1, -15, 5, 14, 2);
    g.fillStyle(0x2a2220, 1);
    g.fillRoundedRect(-7, -3, 6, 3, 1);
    g.fillRoundedRect(1, -3, 6, 3, 1);

    // Jacket.
    g.fillStyle(0x2f8f8a, 1);
    g.fillRoundedRect(-9, -34, 18, 22, 5);
    g.fillStyle(0x24736f, 1);
    g.fillRect(3, -30, 4, 17);

    // Bag strap and a little bag (on one side, so you can see which way we face).
    g.lineStyle(2, 0x7a4a2a, 1);
    g.lineBetween(-7, -33, 6, -18);
    g.fillStyle(0x9a5f34, 1);
    g.fillRoundedRect(4, -21, 7, 7, 2);

    // Red scarf.
    g.fillStyle(0xd9443a, 1);
    g.fillRoundedRect(-7, -36, 14, 4, 2);

    // Head, hair and eyes.
    g.fillStyle(0xf1c7a0, 1);
    g.fillCircle(0, -43, 7.5);
    g.fillStyle(0x4a2e22, 1);
    g.fillEllipse(-0.5, -47.5, 16, 8.5);
    g.fillRect(-8, -47, 3, 6);
    g.fillStyle(0x2a1d18, 1);
    g.fillCircle(2, -42.5, 1);
    g.fillCircle(5.5, -42.5, 1);
}

// Cat colours: body, dark details, light details.
export const CAT_COLOURS = [
    { body: 0xe08a3c, dark: 0xb5651f, light: 0xf5d0a0 },   // ginger
    { body: 0x9b958c, dark: 0x6e6a63, light: 0xd8d3ca },   // grey tabby
    { body: 0x2c2a2e, dark: 0x1c1b1e, light: 0xf2efe8 }    // black and white
];

// A standing cat facing right, paws at (0, 0).
export function drawCatStanding (g, c)
{
    // Tail curving up behind.
    g.lineStyle(2.6, c.body, 1);
    g.strokePoints([ { x: -8, y: -8 }, { x: -12, y: -12 }, { x: -12.5, y: -18 }, { x: -10, y: -21 } ], false);

    // Legs.
    g.fillStyle(c.dark, 1);
    for (const x of [ -7, -3.5, 3, 6 ]) { g.fillRect(x, -5, 2.2, 5); }

    // Body with a few stripes and a pale chest.
    g.fillStyle(c.body, 1);
    g.fillEllipse(0, -8, 19, 9);
    g.fillStyle(c.dark, 0.6);
    for (const x of [ -5, -1.5, 2 ]) { g.fillRect(x, -12, 1.6, 4); }
    g.fillStyle(c.light, 1);
    g.fillEllipse(6.5, -7, 5, 5);

    // Head, ears and an eye.
    g.fillStyle(c.body, 1);
    g.fillCircle(9, -13, 4.6);
    g.fillTriangle(5.6, -15.5, 7.4, -21, 9.8, -16.8);
    g.fillTriangle(9.6, -16.8, 12.6, -20.6, 13.2, -14.6);
    g.fillStyle(0x6fbf4a, 1);
    g.fillCircle(11, -13.6, 0.9);
}

// A sitting cat facing right.
export function drawCatSitting (g, c)
{
    // Tail curled round the paws.
    g.lineStyle(2.6, c.body, 1);
    g.strokePoints([ { x: -6, y: -2 }, { x: -2, y: 0 }, { x: 4, y: 0 }, { x: 7, y: -1.5 } ], false);

    // Body.
    g.fillStyle(c.body, 1);
    g.fillEllipse(-1, -8, 12, 15);
    g.fillStyle(c.light, 1);
    g.fillEllipse(2.5, -8, 5, 8);

    // Front paws.
    g.fillStyle(c.light, 1);
    g.fillRect(1, -3, 2, 3);
    g.fillRect(3.8, -3, 2, 3);

    // Head, ears and an eye.
    g.fillStyle(c.body, 1);
    g.fillCircle(1.5, -17, 4.6);
    g.fillTriangle(-2, -19.5, -0.6, -25, 1.8, -20.6);
    g.fillTriangle(1.6, -20.6, 4.8, -24.8, 5.6, -18.6);
    g.fillStyle(0x6fbf4a, 1);
    g.fillCircle(3.6, -17.6, 0.9);
}

// ---- Seagull -------------------------------------------------------------------------

export const GULL_BOUNDS = { left: -16, top: -8, width: 32, height: 16 };

// A gull seen from below/side. wingsDown picks the second flap frame.
export function drawGull (g, wingsDown)
{
    const tipY = wingsDown ? 5 : -1;
    const midY = wingsDown ? 1 : -4.5;
    const wing = [
        { x: -13, y: tipY }, { x: -6, y: midY }, { x: 0, y: 0 }, { x: 6, y: midY }, { x: 13, y: tipY }
    ];

    // Grey outline first so the white gull shows against a pale sky.
    g.lineStyle(3.6, 0x8a8a92, 1);
    g.strokePoints(wing, false);
    g.lineStyle(2.2, 0xfbfaf5, 1);
    g.strokePoints(wing, false);

    // Dark wing tips.
    g.lineStyle(2.2, 0x3d3d44, 1);
    g.lineBetween(-13, tipY, -10, tipY + (midY - tipY) * 0.43);
    g.lineBetween(13, tipY, 10, tipY + (midY - tipY) * 0.43);

    // Body.
    g.fillStyle(0xffffff, 1);
    g.fillEllipse(0, 0.6, 7, 3.4);
}

// ---- Highlight under the pointer ----------------------------------------------------

export const HIGHLIGHT_BOUNDS = { left: -34, top: -18, width: 68, height: 36 };

export function drawHighlight (g)
{
    const diamond = [
        { x: 0, y: -HALF_H }, { x: HALF_W, y: 0 }, { x: 0, y: HALF_H }, { x: -HALF_W, y: 0 }
    ];

    g.fillStyle(0xffffff, 0.3);
    g.fillPoints(diamond, true);
    g.lineStyle(2, 0xffffff, 0.95);
    g.strokePoints(diamond, true);
}

// ---- Sky, sea, sun and the far skyline -------------------------------------------

// A vertical gradient made of many thin bands. stops: [ [position 0..1, colour], ... ]
export function drawVerticalGradient (g, width, height, stops)
{
    for (let y = 0; y < height; y++)
    {
        const t = y / (height - 1);
        let i = 0;

        while (i < stops.length - 2 && t > stops[i + 1][0]) { i++; }

        const [ t0, c0 ] = stops[i];
        const [ t1, c1 ] = stops[i + 1];
        const k = Math.min(1, Math.max(0, (t - t0) / (t1 - t0)));

        g.fillStyle(mix(c0, c1, k), 1);
        g.fillRect(0, y, width, 1);
    }
}

export const SKY_STOPS = [
    [ 0, 0x5d6aa6 ],     // dusky blue at the top
    [ 0.3, 0xb886a8 ],   // lavender pink
    [ 0.55, 0xf2a27a ],  // peach
    [ 0.8, 0xffcb7d ],   // gold
    [ 1, 0xffe2a6 ]      // pale gold at the horizon
];

export const SEA_STOPS = [
    [ 0, 0xe4bc90 ],     // golden haze at the horizon
    [ 0.12, 0xa3b1b6 ],
    [ 0.45, 0x5a88a9 ],
    [ 1, 0x3d6f95 ]
];

export const SUN_BOUNDS = { left: -120, top: -120, width: 240, height: 240 };

export function drawSun (g)
{
    // Many see-through circles on top of each other make a soft glow.
    for (let r = 118; r > 26; r -= 4)
    {
        g.fillStyle(0xffd98a, 0.035);
        g.fillCircle(0, 0, r);
    }

    g.fillStyle(0xfff3c8, 1);
    g.fillCircle(0, 0, 26);
}

export const SUN_PATH_BOUNDS = { left: -40, top: 0, width: 80, height: 90 };

// Golden glints on the water under the sun.
export function drawSunPath (g)
{
    const rand = makeRandom(7);

    for (let i = 0; i < 14; i++)
    {
        const y = 3 + i * 6;
        const w = 34 - i * 1.6 + rand() * 10;

        g.fillStyle(0xffe1a0, 0.75 - i * 0.045);
        g.fillRect(-w / 2 + (rand() - 0.5) * 8, y, w, 1.6);
    }
}

export const SKYLINE_BOUNDS = { left: -900, top: -195, width: 1800, height: 200 };

// Silhouette of the old city across the water: domes, minarets and roofs.
// Drawn in one solid colour; the image is made see-through in Game.js.
export function drawSkyline (g)
{
    const rand = makeRandom(1453);
    const color = 0x8e6d86;

    g.fillStyle(color, 1);

    // Low hills along the shore.
    const hill = [ { x: -900, y: 5 } ];

    for (let x = -900; x <= 900; x += 50)
    {
        hill.push({ x, y: -12 - 9 * Math.sin(x / 140) - 6 * Math.sin(x / 47) });
    }

    hill.push({ x: 900, y: 5 });
    g.fillPoints(hill, true);

    // Rows of little roofs.
    for (let x = -900; x < 900; x += 14 + rand() * 18)
    {
        const h = 10 + rand() * 16;
        g.fillRect(x, -16 - h, 12 + rand() * 10, h + 8);
    }

    // A big mosque (domes, half-domes and four minarets) and a smaller one.
    mosque(g, -560, 1.0, [ -84, -58, 58, 84 ]);
    mosque(g, -250, 0.72, [ -62, 62 ]);
    mosque(g, 330, 0.55, [ -48, 48 ]);

    // A few cypress trees.
    for (const x of [ -420, -380, -120, 180, 520 ])
    {
        g.fillEllipse(x, -36, 9, 40);
    }
}

function mosque (g, cx, s, minaretOffsets)
{
    // Main block and domes.
    g.fillRect(cx - 70 * s, -60 * s - 10, 140 * s, 60 * s + 10);
    g.fillEllipse(cx, -60 * s - 10, 110 * s, 96 * s);
    g.fillEllipse(cx - 55 * s, -55 * s - 10, 56 * s, 46 * s);
    g.fillEllipse(cx + 55 * s, -55 * s - 10, 56 * s, 46 * s);
    g.fillRect(cx - 1.5, -60 * s - 10 - 48 * s - 12, 3, 14);   // finial

    // Slim pencil minarets with a balcony and a pointed cap.
    for (const off of minaretOffsets)
    {
        const x = cx + off * s;
        const tall = (Math.abs(off) > 70 ? 150 : 132) * s;
        const top = -10 - tall;

        g.fillRect(x - 3.5, top, 7, tall + 10);
        g.fillRect(x - 5.5, top + tall * 0.25, 11, 3);
        g.fillRect(x - 5.5, top + tall * 0.45, 11, 3);
        g.fillTriangle(x - 4, top, x + 4, top, x, top - 22 * s);
    }
}
