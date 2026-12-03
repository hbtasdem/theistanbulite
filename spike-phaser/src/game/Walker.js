// Walker.js
// ---------------------------------------------------------------------------
// Moves a game object (the avatar or a cat) along the tile grid, one tile at
// a time, at a steady speed. Both the avatar and the cats use this.
//
// It also sets the object's depth every frame. Depth = the object's y
// position on flat ground, so whoever stands lower on screen is drawn in
// front. Buildings and props use the same rule (see Game.js).
// ---------------------------------------------------------------------------

import { tileCenter } from './iso.js';
import { findPath } from './pathfinding.js';

export class Walker
{
    // obj:   the Phaser game object to move (usually a Container)
    // speed: pixels per second
    constructor (map, obj, gx, gy, speed)
    {
        this.map = map;
        this.obj = obj;
        this.speed = speed;

        this.gx = gx;            // the tile we are standing on (or leaving)
        this.gy = gy;
        this.next = null;        // the tile we are stepping into, or null
        this.progress = 0;       // 0..1 along the current step
        this.stepLength = 1;     // length of the current step in pixels
        this.path = [];          // the tiles still to visit after `next`
        this.facingLeft = false;

        // Optional callbacks, set by whoever owns the walker.
        this.onStep = null;      // called with (gx, gy) each time a tile is entered
        this.onArrive = null;    // called with (gx, gy) when the walk ends

        this.updatePosition();
    }

    get isMoving ()
    {
        return this.next !== null;
    }

    // Start walking to (gx, gy). Returns false if there is no way there.
    walkTo (gx, gy)
    {
        // If we are mid-step, plan from the tile we are stepping into,
        // so the current step finishes smoothly.
        const start = this.next || { gx: this.gx, gy: this.gy };
        const path = findPath(this.map, start, { gx, gy });

        if (!path)
        {
            return false;
        }

        this.path = path.slice(1);   // path[0] is the start tile itself

        if (!this.next)
        {
            if (this.path.length === 0)
            {
                // Already standing there.
                if (this.onArrive) { this.onArrive(this.gx, this.gy); }
            }
            else
            {
                this.startNextStep();
            }
        }

        return true;
    }

    stop ()
    {
        this.path = [];
    }

    startNextStep ()
    {
        if (this.path.length === 0)
        {
            this.next = null;
            return false;
        }

        this.next = this.path.shift();
        this.progress = 0;

        const from = tileCenter(this.gx, this.gy);
        const to = tileCenter(this.next.gx, this.next.gy);

        this.stepLength = Math.hypot(to.x - from.x, to.y - from.y);

        if (to.x !== from.x)
        {
            this.facingLeft = to.x < from.x;
        }

        return true;
    }

    // Call this every frame with the frame time in milliseconds.
    update (delta)
    {
        if (!this.next)
        {
            return;
        }

        this.progress += (this.speed * delta / 1000) / this.stepLength;

        if (this.progress >= 1)
        {
            // Arrived on the next tile.
            this.gx = this.next.gx;
            this.gy = this.next.gy;
            this.next = null;
            this.progress = 0;

            if (this.onStep) { this.onStep(this.gx, this.gy); }

            // onStep may have started a new walk, so only continue if not.
            if (!this.next && !this.startNextStep())
            {
                if (this.onArrive) { this.onArrive(this.gx, this.gy); }
            }
        }

        this.updatePosition();
    }

    // Place the object between the current and next tile.
    updatePosition ()
    {
        const a = tileCenter(this.gx, this.gy);
        let x = a.x;
        let y = a.y;
        let h = this.map.heightAt(this.gx, this.gy);

        if (this.next)
        {
            const b = tileCenter(this.next.gx, this.next.gy);
            const hb = this.map.heightAt(this.next.gx, this.next.gy);
            const t = this.progress;

            x += (b.x - a.x) * t;
            y += (b.y - a.y) * t;
            h += (hb - h) * t;
        }

        // Raised tiles (the sloping street) lift the object up by h pixels,
        // but depth uses the flat-ground y so sorting stays correct.
        this.obj.setPosition(x, y - h);
        this.obj.setDepth(y + 0.5);
    }
}
