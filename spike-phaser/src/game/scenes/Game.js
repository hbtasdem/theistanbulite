// Game.js
// ---------------------------------------------------------------------------
// The world scene: Galata Tower square at golden hour.
//
// Depth sorting rule used everywhere in this scene:
//   depth = the y position where a thing touches the (flat) ground.
// Things lower on the screen are nearer to us, so they are drawn on top.
// Big props use the centre of their footprint; walkers update theirs
// every frame (see Walker.js).
// ---------------------------------------------------------------------------

import * as Phaser from 'phaser';
import { createMap, TILE, makeRandom } from '../map.js';
import { tileCenter, gridToWorld, pointInDiamond } from '../iso.js';
import { bakeAllTextures, addBaked } from '../textures.js';
import { Walker } from '../Walker.js';

const HORIZON_Y = 120;          // world y where the sea meets the sky
const AVATAR_SPEED = 115;       // pixels per second
const CAT_STARTS = [ { gx: 3, gy: 5 }, { gx: 10, gy: 6 }, { gx: 5, gy: 12 } ];

// Fixed depths for the background layers (props use their y position instead).
const DEPTH = {
    sky: -50000,
    sun: -40000,
    sea: -39000,
    skyline: -38000,
    ground: -20000,
    shimmer: -19999,
    highlight: -19000,
    gulls: 100000
};

const TOWER_CARD = {
    title: 'Galata Tower',
    fact: 'Built by the Genoese in 1348, the tower once guarded the walls of their trading colony here in Galata.',
    tip: 'Come about an hour before sunset for golden views over the Golden Horn, and expect a queue at the door.'
};

export class Game extends Phaser.Scene
{
    constructor ()
    {
        super('Game');
    }

    create ()
    {
        this.map = createMap();

        // Draw every prop once and keep it as a texture (see textures.js).
        bakeAllTextures(this, this.map);

        this.createBackground();
        this.createGround();
        this.createProps();
        this.createAvatar();
        this.createCats();
        this.createSeagulls();
        this.createInput();
        this.setupCamera();

        // Debug overlay: time from page load to the first frame drawn after
        // this scene is ready. performance.now() counts from the moment the
        // page started loading. The UI scene reads the value from the registry.
        this.game.events.once('postrender', () =>
        {
            this.registry.set('firstFrameMs', Math.round(performance.now()));
        });
    }

    // The UI scene draws the fact card, the toast and the debug text.
    ui ()
    {
        return this.scene.get('UI');
    }

    // ---- Background: sky, sun, sea and the old city skyline ---------------------

    createBackground ()
    {
        const { width, height } = this.scale;

        // The sky is pinned to the screen (scroll factor 0), so it never moves.
        this.add.image(width / 2, height / 2, 'sky')
            .setDisplaySize(width, height)
            .setScrollFactor(0)
            .setDepth(DEPTH.sky);

        // Everything else lives in the world and moves with the camera.
        addBaked(this, -380, 60, 'sun').setDepth(DEPTH.sun);

        this.add.image(-3000, HORIZON_Y, 'sea')
            .setOrigin(0, 0)
            .setDisplaySize(6000, 700)
            .setDepth(DEPTH.sea);

        this.add.rectangle(0, HORIZON_Y + 700 + 1500, 6000, 3000, 0x3d6f95).setDepth(DEPTH.sea);

        const sunPath = addBaked(this, -380, HORIZON_Y, 'sun-path').setDepth(DEPTH.sea + 1);

        this.tweens.add({ targets: sunPath, alpha: 0.55, duration: 1400, yoyo: true, repeat: -1, ease: 'Sine.easeInOut' });

        addBaked(this, -300, HORIZON_Y + 4, 'skyline').setAlpha(0.7).setDepth(DEPTH.skyline);
    }

    // ---- Ground and water shimmer ------------------------------------------------

    createGround ()
    {
        // The whole square (tiles, quay edges, long shadows) is one image.
        addBaked(this, 0, 0, 'ground').setDepth(DEPTH.ground);

        // The shimmer is redrawn every frame, so it stays a live Graphics object.
        // It only has a few short lines, so this is cheap.
        this.shimmer = this.add.graphics().setDepth(DEPTH.shimmer);
        this.shimmerDashes = [];

        const rand = makeRandom(42);

        for (let gy = 0; gy < this.map.size; gy++)
        {
            for (let gx = 0; gx < this.map.size; gx++)
            {
                if (this.map.tiles[gy][gx].type !== TILE.WATER) { continue; }

                const c = tileCenter(gx, gy);

                for (let i = 0; i < 2; i++)
                {
                    this.shimmerDashes.push({
                        x: c.x + (rand() - 0.5) * 26,
                        y: c.y + (rand() - 0.5) * 12,
                        length: 8 + rand() * 8,
                        phase: rand() * Math.PI * 2,
                        gold: rand() < 0.5
                    });
                }
            }
        }
    }

    updateShimmer (time)
    {
        const g = this.shimmer;

        g.clear();

        for (const d of this.shimmerDashes)
        {
            // Each dash fades in and out on its own rhythm and drifts a little.
            const strength = Math.sin(time * 0.0018 + d.phase);

            if (strength < 0.15) { continue; }

            const drift = Math.sin(time * 0.0007 + d.phase * 2) * 4;

            g.lineStyle(1.6, d.gold ? 0xffd98c : 0xeaf6ff, strength * 0.6);
            g.lineBetween(d.x + drift - d.length / 2, d.y, d.x + drift + d.length / 2, d.y);
        }
    }

    // ---- Buildings and props ---------------------------------------------------------

    createProps ()
    {
        const { tower, houses, simitCart, teaTables } = this.map;

        // Tall things that can hide the avatar. Each has a rough outline test
        // (dx, dy measured from the anchor) used by updateOccluders().
        this.occluders = [];

        // Galata Tower, anchored at the centre of its 2 x 2 footprint.
        const tc = gridToWorld(tower.gx + tower.w / 2, tower.gy + tower.d / 2);

        this.occluders.push({
            img: addBaked(this, tc.x, tc.y, 'tower').setDepth(tc.y),
            covers: (dx, dy) => Math.abs(dx) <= 50 && dy >= -280 && dy <= 20
        });

        houses.forEach((house, i) =>
        {
            const hc = gridToWorld(house.gx + house.w / 2, house.gy + house.d / 2);

            this.occluders.push({
                img: addBaked(this, hc.x, hc.y, `house-${i}`).setDepth(hc.y),
                // Inside the walls' outline: above the bottom edges, below the roof.
                covers: (dx, dy) => Math.abs(dx) <= 70 && dy <= 32 - Math.abs(dx) / 2 && dy >= -100
            });
        });

        const cc = tileCenter(simitCart.gx, simitCart.gy);

        addBaked(this, cc.x, cc.y, 'simit-cart').setDepth(cc.y);

        for (const table of teaTables)
        {
            const t = tileCenter(table.gx, table.gy);

            addBaked(this, t.x, t.y, 'tea-table').setDepth(t.y);
        }
    }

    // ---- The player's avatar -------------------------------------------------------------

    createAvatar ()
    {
        const start = this.map.avatarStart;

        this.avatarBody = addBaked(this, 0, 0, 'avatar');

        // A container groups the shadow and the body so they move together.
        this.avatar = this.add.container(0, 0, [ addBaked(this, 0, 0, 'shadow'), this.avatarBody ]);

        this.avatarWalker = new Walker(this.map, this.avatar, start.gx, start.gy, AVATAR_SPEED);
        this.avatarWalker.onStep = (gx, gy) => this.onAvatarStep(gx, gy);
        this.avatarWalker.onArrive = (gx, gy) => this.onAvatarArrive(gx, gy);

        this.nearTower = false;          // is the avatar next to the tower right now?
        this.towerCardShown = false;     // shown once per visit to the tower
        this.simitCollected = false;
    }

    // Called every time the avatar steps onto a new tile.
    onAvatarStep (gx, gy)
    {
        this.updateNearTower(gx, gy);

        if (!this.simitCollected && this.map.isNextTo(gx, gy, this.map.simitCart))
        {
            this.simitCollected = true;
            this.ui().showToast('+1 Simit stamp collected');
        }
    }

    // Called when the avatar stops at the end of a walk.
    onAvatarArrive (gx, gy)
    {
        this.updateNearTower(gx, gy);

        if (this.nearTower && !this.towerCardShown)
        {
            this.towerCardShown = true;
            this.ui().showFactCard(TOWER_CARD);
        }
    }

    updateNearTower (gx, gy)
    {
        this.nearTower = this.map.isNextTo(gx, gy, this.map.tower);

        // Walking away from the tower closes the card and lets it show again next visit.
        if (!this.nearTower && this.towerCardShown)
        {
            this.towerCardShown = false;
            this.ui().hideFactCard();
        }
    }

    // ---- Cats ------------------------------------------------------------------------------

    createCats ()
    {
        this.cats = CAT_STARTS.map((start, index) =>
        {
            const img = addBaked(this, 0, 0, `cat-${index}-sit`);
            const shadow = addBaked(this, 0, 0, 'shadow').setScale(0.65);
            const container = this.add.container(0, 0, [ shadow, img ]);

            // Cats are slow: 26 to 34 px per second.
            const walker = new Walker(this.map, container, start.gx, start.gy, 26 + index * 4);
            const cat = { index, img, walker };

            walker.onArrive = () => this.catRest(cat);

            // Each cat waits a moment before its first stroll.
            this.time.delayedCall(1200 + index * 1700, () => this.catWander(cat));

            return cat;
        });
    }

    // Pick a random free tile near the cat and stroll there.
    catWander (cat)
    {
        const w = cat.walker;

        for (let tries = 0; tries < 10; tries++)
        {
            const gx = w.gx + Phaser.Math.Between(-4, 4);
            const gy = w.gy + Phaser.Math.Between(-4, 4);

            if ((gx !== w.gx || gy !== w.gy) && this.map.isWalkable(gx, gy) && w.walkTo(gx, gy))
            {
                cat.img.setTexture(`cat-${cat.index}-stand`);
                return;
            }
        }

        // Nowhere to go right now: try again soon.
        this.time.delayedCall(1500, () => this.catWander(cat));
    }

    // After a stroll the cat sits for a while (or just stands), then wanders again.
    catRest (cat)
    {
        const sits = Math.random() < 0.6;

        cat.img.setTexture(sits ? `cat-${cat.index}-sit` : `cat-${cat.index}-stand`);

        const pause = sits ? Phaser.Math.Between(3000, 7000) : Phaser.Math.Between(1200, 3000);

        this.time.delayedCall(pause, () => this.catWander(cat));
    }

    // ---- Seagulls ------------------------------------------------------------------------------

    createSeagulls ()
    {
        this.gulls = [];

        this.time.delayedCall(800, () => this.spawnGull());

        this.time.addEvent({
            delay: 2500,
            loop: true,
            callback: () =>
            {
                if (this.gulls.length < 3 && Math.random() < 0.5)
                {
                    this.spawnGull();
                }
            }
        });
    }

    // A gull enters at one side of the current view, high up, and glides across.
    spawnGull ()
    {
        const view = this.cameras.main.worldView;
        const fromLeft = Math.random() < 0.5;
        const y = view.y + view.height * Phaser.Math.FloatBetween(0.06, 0.3);
        const img = addBaked(this, fromLeft ? view.x - 30 : view.right + 30, y, 'gull-up')
            .setDepth(DEPTH.gulls)
            .setScale(Phaser.Math.FloatBetween(0.8, 1.2));

        this.gulls.push({
            img,
            speed: (fromLeft ? 1 : -1) * Phaser.Math.FloatBetween(45, 75),
            baseY: y,
            phase: Math.random() * 10,
            endX: fromLeft ? view.right + 60 : view.x - 60,
            nextFlap: 0,
            flapUntil: 0
        });
    }

    updateGulls (time, delta)
    {
        for (const gull of this.gulls)
        {
            gull.img.x += gull.speed * delta / 1000;
            gull.img.y = gull.baseY + Math.sin(time * 0.0012 + gull.phase) * 8;

            // Mostly gliding, with a few wing beats now and then.
            if (time > gull.nextFlap)
            {
                gull.flapUntil = time + 900;
                gull.nextFlap = time + Phaser.Math.Between(2500, 5000);
            }

            const wingsDown = time < gull.flapUntil && Math.floor(time / 120) % 2 === 1;

            gull.img.setTexture(wingsDown ? 'gull-down' : 'gull-up');

            gull.done = gull.speed > 0 ? gull.img.x > gull.endX : gull.img.x < gull.endX;

            if (gull.done)
            {
                gull.img.destroy();
            }
        }

        this.gulls = this.gulls.filter(gull => !gull.done);
    }

    // ---- Pointer: highlight and tap-to-walk ------------------------------------------------

    createInput ()
    {
        this.highlight = addBaked(this, 0, 0, 'highlight').setDepth(DEPTH.highlight).setVisible(false);

        // A gentle pulse.
        this.tweens.add({ targets: this.highlight, alpha: 0.55, duration: 600, yoyo: true, repeat: -1 });

        this.input.on('pointermove', pointer =>
        {
            this.showHighlight(this.pickTile(pointer));
        });

        this.input.on('pointerdown', pointer =>
        {
            // Taps on the fact card belong to the UI, not the map.
            if (this.ui().isPointerOnUI(pointer)) { return; }

            const tile = this.pickTile(pointer);

            if (!tile) { return; }

            this.showHighlight(tile);

            // Tapped a building, prop or water? Walk to the closest free tile instead.
            const target = this.map.isWalkable(tile.gx, tile.gy) ? tile : this.nearestWalkable(tile);

            if (target)
            {
                this.avatarWalker.walkTo(target.gx, target.gy);
            }
        });
    }

    // Which tile is under the pointer? Returns { gx, gy } or null.
    pickTile (pointer)
    {
        const p = this.cameras.main.getWorldPoint(pointer.x, pointer.y);
        const n = this.map.size;

        // Check the front tiles first: on the raised street, a nearer tile can
        // overlap the one behind it.
        for (let sum = (n - 1) * 2; sum >= 0; sum--)
        {
            for (let gx = 0; gx < n; gx++)
            {
                const gy = sum - gx;

                if (gy < 0 || gy >= n) { continue; }

                const c = tileCenter(gx, gy);

                if (pointInDiamond(p.x, p.y, c.x, c.y - this.map.heightAt(gx, gy)))
                {
                    return { gx, gy };
                }
            }
        }

        return null;
    }

    showHighlight (tile)
    {
        if (!tile)
        {
            this.highlight.setVisible(false);
            return;
        }

        const c = tileCenter(tile.gx, tile.gy);

        this.highlight
            .setVisible(true)
            .setPosition(c.x, c.y - this.map.heightAt(tile.gx, tile.gy))
            .setTint(this.map.isWalkable(tile.gx, tile.gy) ? 0xc8ffb8 : 0xffa898);
    }

    // The free tile closest to `tile` (ties: the one closest to the avatar).
    nearestWalkable (tile)
    {
        const a = this.avatarWalker;
        let best = null;
        let bestScore = Infinity;

        for (let gy = 0; gy < this.map.size; gy++)
        {
            for (let gx = 0; gx < this.map.size; gx++)
            {
                if (!this.map.isWalkable(gx, gy)) { continue; }

                const toTile = (gx - tile.gx) ** 2 + (gy - tile.gy) ** 2;
                const toAvatar = (gx - a.gx) ** 2 + (gy - a.gy) ** 2;
                const score = toTile * 1000 + toAvatar;

                if (score < bestScore)
                {
                    bestScore = score;
                    best = { gx, gy };
                }
            }
        }

        return best;
    }

    // ---- Camera -----------------------------------------------------------------------------

    setupCamera ()
    {
        const cam = this.cameras.main;
        const portrait = this.scale.height > this.scale.width;

        cam.setZoom(portrait ? 1.25 : 1.15);

        // Keep the view roughly around the square, so we never drift into empty sea.
        cam.setBounds(-620, -420, 1240, 1020);

        // Follow the avatar smoothly (the 0.08 values make the camera ease behind it).
        cam.startFollow(this.avatar, false, 0.08, 0.08);
    }

    // ---- Every frame ------------------------------------------------------------------------

    update (time, delta)
    {
        // Avatar: walk, bob up and down while moving, face the walking direction.
        const walker = this.avatarWalker;

        walker.update(delta);
        this.avatarBody.y = walker.isMoving ? -Math.abs(Math.sin(time * 0.018)) * 2.5 : 0;
        this.avatarBody.setFlipX(walker.facingLeft);

        for (const cat of this.cats)
        {
            cat.walker.update(delta);
            cat.img.y = cat.walker.isMoving ? -Math.abs(Math.sin(time * 0.014 + cat.index)) * 1.2 : 0;
            cat.img.setFlipX(cat.walker.facingLeft);
        }

        this.updateOccluders();
        this.updateGulls(time, delta);
        this.updateShimmer(time);
    }

    // When the avatar walks behind the tower or a house, fade that building
    // so the player can still see where they are.
    updateOccluders ()
    {
        const a = this.avatar;

        for (const o of this.occluders)
        {
            const dx = a.x - o.img.x;
            const inFront = o.img.depth > a.depth;
            // Test two points on the avatar: chest and head.
            const hidden = inFront && (o.covers(dx, a.y - 20 - o.img.y) || o.covers(dx, a.y - 42 - o.img.y));
            const target = hidden ? 0.55 : 1;

            // Ease towards the target alpha so it fades rather than pops.
            o.img.alpha += (target - o.img.alpha) * 0.15;
        }
    }
}
