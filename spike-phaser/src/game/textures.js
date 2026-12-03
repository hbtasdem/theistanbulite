// textures.js
// ---------------------------------------------------------------------------
// Turns the drawings from draw.js into textures, once, when the game starts.
//
// Why: a Phaser Graphics object re-builds all of its shapes every frame.
// That is fine for a few shapes, but the ground alone has thousands. Baking
// each drawing into a texture and showing it as a plain Image is much cheaper,
// which matters on phones.
// ---------------------------------------------------------------------------

import * as Phaser from 'phaser';
import * as Draw from './draw.js';

// Remembers where each texture's anchor is, so images line up correctly.
const origins = new Map();

// Draw something with drawFn(graphics) and save it as a texture called `key`.
// bounds = { left, top, width, height } of the drawing, measured from its
// anchor (so left and top are usually negative).
export function bake (scene, key, bounds, drawFn)
{
    if (scene.textures.exists(key))
    {
        scene.textures.remove(key);
    }

    // A Graphics object that is never added to the scene: only used to draw.
    const g = new Phaser.GameObjects.Graphics(scene);

    g.translateCanvas(-bounds.left, -bounds.top);   // anchor -> inside the texture
    drawFn(g);
    g.generateTexture(key, bounds.width, bounds.height);
    g.destroy();

    origins.set(key, { x: -bounds.left / bounds.width, y: -bounds.top / bounds.height });
}

// Add an image of a baked texture with its anchor at (x, y).
export function addBaked (scene, x, y, key)
{
    const origin = origins.get(key);

    return scene.add.image(x, y, key).setOrigin(origin.x, origin.y);
}

// Bake every texture the Game scene uses.
export function bakeAllTextures (scene, map)
{
    bake(scene, 'ground', Draw.GROUND_BOUNDS, g => Draw.drawGround(g, map));
    bake(scene, 'tower', Draw.TOWER_BOUNDS, g => Draw.drawTower(g));

    map.houses.forEach((house, i) =>
    {
        bake(scene, `house-${i}`, Draw.HOUSE_BOUNDS, g => Draw.drawHouse(g, house, 100 + i));
    });

    bake(scene, 'simit-cart', Draw.PROP_BOUNDS, g => Draw.drawSimitCart(g));
    bake(scene, 'tea-table', Draw.PROP_BOUNDS, g => Draw.drawTeaTable(g));

    bake(scene, 'avatar', Draw.AVATAR_BOUNDS, g => Draw.drawAvatar(g));
    bake(scene, 'shadow', Draw.SHADOW_BOUNDS, g => Draw.drawShadow(g));

    Draw.CAT_COLOURS.forEach((colours, i) =>
    {
        bake(scene, `cat-${i}-stand`, Draw.CAT_BOUNDS, g => Draw.drawCatStanding(g, colours));
        bake(scene, `cat-${i}-sit`, Draw.CAT_BOUNDS, g => Draw.drawCatSitting(g, colours));
    });

    bake(scene, 'gull-up', Draw.GULL_BOUNDS, g => Draw.drawGull(g, false));
    bake(scene, 'gull-down', Draw.GULL_BOUNDS, g => Draw.drawGull(g, true));

    bake(scene, 'highlight', Draw.HIGHLIGHT_BOUNDS, g => Draw.drawHighlight(g));

    // Gradients are baked small and stretched: the bands blend smoothly.
    bake(scene, 'sky', { left: 0, top: 0, width: 4, height: 256 }, g => Draw.drawVerticalGradient(g, 4, 256, Draw.SKY_STOPS));
    bake(scene, 'sea', { left: 0, top: 0, width: 4, height: 256 }, g => Draw.drawVerticalGradient(g, 4, 256, Draw.SEA_STOPS));
    bake(scene, 'sun', Draw.SUN_BOUNDS, g => Draw.drawSun(g));
    bake(scene, 'sun-path', Draw.SUN_PATH_BOUNDS, g => Draw.drawSunPath(g));
    bake(scene, 'skyline', Draw.SKYLINE_BOUNDS, g => Draw.drawSkyline(g));
}
