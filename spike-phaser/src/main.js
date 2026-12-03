import StartGame from './game/main';

document.addEventListener('DOMContentLoaded', () => {

    const game = StartGame('game-container');

    // In development only, expose the game so you can poke at it from the
    // browser console, e.g. game.scene.getScene('Game').avatarWalker
    if (import.meta.env.DEV)
    {
        window.game = game;
    }

});
