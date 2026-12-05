// Sky.js
// ---------------------------------------------------------------------------
// The very back layer: the golden-hour sky gradient.
//
// It lives in its own scene, drawn first, because this scene's camera never
// moves or zooms. So the sky always exactly fills the screen, whatever the
// window size, orientation or the Game camera's zoom. The Game scene (sun,
// sea, skyline, map) is drawn on top of it.
// ---------------------------------------------------------------------------

import * as Phaser from 'phaser';
import { bake } from '../textures.js';
import { drawVerticalGradient, SKY_STOPS } from '../draw.js';

export class Sky extends Phaser.Scene
{
    constructor ()
    {
        super({ key: 'Sky', active: true });
    }

    create ()
    {
        // A small 4 x 256 gradient, stretched to the screen: the bands blend smoothly.
        bake(this, 'sky', { left: 0, top: 0, width: 4, height: 256 }, g => drawVerticalGradient(g, 4, 256, SKY_STOPS));

        this.sky = this.add.image(0, 0, 'sky').setOrigin(0, 0);

        this.layout();

        // Re-fit whenever the window changes size or the phone rotates.
        this.scale.on('resize', this.layout, this);
        this.events.once('shutdown', () => this.scale.off('resize', this.layout, this));
    }

    layout ()
    {
        this.sky.setDisplaySize(this.scale.width, this.scale.height);
    }
}
