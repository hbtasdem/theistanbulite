// main.js
// ---------------------------------------------------------------------------
// Game configuration: size, scaling and the list of scenes.
// ---------------------------------------------------------------------------

import * as Phaser from 'phaser';
import { Game } from './scenes/Game';
import { UI } from './scenes/UI';

// Pick a portrait or landscape canvas once, at start-up, based on the screen.
// Scale.FIT then stretches it to fill as much of the window as it can
// without changing its shape, and CENTER_BOTH centres it.
const portrait = window.innerHeight >= window.innerWidth;

const config = {
    type: Phaser.AUTO,
    width: portrait ? 720 : 1280,
    height: portrait ? 1280 : 720,
    parent: 'game-container',
    backgroundColor: '#2a1d2e',
    scale: {
        mode: Phaser.Scale.FIT,
        autoCenter: Phaser.Scale.CENTER_BOTH
    },
    // The Game scene is drawn first, the UI scene on top of it.
    scene: [ Game, UI ]
};

const StartGame = (parent) =>
{
    return new Phaser.Game({ ...config, parent });
};

export default StartGame;
