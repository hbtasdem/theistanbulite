// safeArea.js
// ---------------------------------------------------------------------------
// Reads the phone's "safe area": the space taken by the notch / camera cut-out
// at the top and the home bar at the bottom (and the sides in landscape).
//
// The browser exposes these as CSS values, env(safe-area-inset-top) etc.,
// but only when the page uses <meta name="viewport" content="viewport-fit=cover">.
// JavaScript can't read env() directly, so we put the values on an invisible
// element as padding and measure that.
//
// Because the game uses Scale.RESIZE, 1 game pixel = 1 CSS pixel, so these
// numbers can be used directly to position things in the UI scene.
// ---------------------------------------------------------------------------

let probe = null;

export function getSafeArea ()
{
    if (!probe)
    {
        probe = document.createElement('div');
        probe.style.cssText = [
            'position: fixed', 'top: 0', 'left: 0', 'width: 0', 'height: 0',
            'visibility: hidden', 'pointer-events: none',
            'padding-top: env(safe-area-inset-top, 0px)',
            'padding-right: env(safe-area-inset-right, 0px)',
            'padding-bottom: env(safe-area-inset-bottom, 0px)',
            'padding-left: env(safe-area-inset-left, 0px)'
        ].join(';');
        document.body.appendChild(probe);
    }

    const style = getComputedStyle(probe);

    return {
        top: parseFloat(style.paddingTop) || 0,
        right: parseFloat(style.paddingRight) || 0,
        bottom: parseFloat(style.paddingBottom) || 0,
        left: parseFloat(style.paddingLeft) || 0
    };
}
