// main.js
// ---------------------------------------------------------------------------
// Game configuration: size, scaling and the list of scenes.
// ---------------------------------------------------------------------------

import * as Phaser from 'phaser';
import { Sky } from './scenes/Sky';
import { Game } from './scenes/Game';
import { UI } from './scenes/UI';

const config = {
    type: Phaser.AUTO,
    parent: 'game-container',
    backgroundColor: '#2a1d2e',
    scale: {
        // RESIZE: the canvas always fills its parent (the whole window),
        // in portrait and landscape, with no letterboxing. The canvas is
        // resized for real (1 game pixel = 1 CSS pixel), and every scene
        // gets a 'resize' event to lay itself out again.
        mode: Phaser.Scale.RESIZE,
        width: window.innerWidth,
        height: window.innerHeight
    },
    // Scenes are drawn in this order: sky at the back, then the world, then the UI.
    scene: [ Sky, Game, UI ]
};

// Workaround for Phaser 4.0.0 (Scale.RESIZE): when a phone rotates, Phaser can
// record the window's new size but leave the canvas at the old size, and then
// never notice. So after Phaser's own size check each frame, if the canvas size
// doesn't match the window size it recorded, ask it to refresh. This only
// compares four numbers, so it costs nothing.
function keepCanvasMatchingWindow (game)
{
    game.events.on('prestep', () =>
    {
        const scale = game.scale;

        if (scale.displaySize.width !== scale.parentSize.width || scale.displaySize.height !== scale.parentSize.height)
        {
            scale.refresh();
        }
    });
}

const StartGame = (parent) =>
{
    const game = new Phaser.Game({ ...config, parent });

    keepCanvasMatchingWindow(game);

    return game;
};

export default StartGame;
