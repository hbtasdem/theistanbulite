// UI.js
// ---------------------------------------------------------------------------
// A second scene that runs on top of the Game scene. It has its own camera
// that never moves or zooms, so everything here stays fixed on the screen:
//   - the debug overlay (FPS and time to first frame), top-left
//   - the toast message, top-centre
//   - the fact card that slides up from the bottom
// ---------------------------------------------------------------------------

import * as Phaser from 'phaser';

const FONT = '"Trebuchet MS", "Segoe UI", system-ui, sans-serif';

export class UI extends Phaser.Scene
{
    constructor ()
    {
        // active: true starts this scene at the same time as the Game scene.
        super({ key: 'UI', active: true });
    }

    create ()
    {
        this.createDebugOverlay();
        this.createFactCard();
        this.createToast();
    }

    // ---- Debug overlay ------------------------------------------------------------

    createDebugOverlay ()
    {
        this.debugText = this.add.text(8, 8, '', {
            fontFamily: 'monospace',
            fontSize: '15px',
            color: '#ffffff',
            backgroundColor: 'rgba(30, 18, 10, 0.55)',
            padding: { x: 6, y: 4 }
        }).setDepth(1000);

        const refresh = () =>
        {
            const fps = Math.round(this.game.loop.actualFps);
            const firstFrame = this.registry.get('firstFrameMs');

            this.debugText.setText(`FPS ${fps}\nFirst frame ${firstFrame === undefined ? '...' : firstFrame + ' ms'}`);
        };

        refresh();
        this.time.addEvent({ delay: 250, loop: true, callback: refresh });
    }

    // ---- Fact card -------------------------------------------------------------------

    createFactCard ()
    {
        const { width, height } = this.scale;

        this.cardW = Math.min(width - 32, 560);
        this.cardOpen = false;

        // The container's (0, 0) is the middle of the card's top edge.
        // It waits just below the screen until it is needed.
        this.card = this.add.container(width / 2, height + 20).setDepth(500).setVisible(false);
    }

    // card = { title, fact, tip }. Builds the card's contents, then slides it up.
    showFactCard ({ title, fact, tip })
    {
        const { height } = this.scale;
        const w = this.cardW;
        const pad = 24;
        const left = -w / 2 + pad;
        const textWidth = w - pad * 2;
        const body = { fontFamily: FONT, fontSize: '21px', color: '#4a3a2c', wordWrap: { width: textWidth }, lineSpacing: 4 };

        this.card.removeAll(true);

        const titleText = this.add.text(left, pad, title, { fontFamily: FONT, fontSize: '32px', fontStyle: 'bold', color: '#7a3b1e' });
        const factText = this.add.text(left, titleText.y + titleText.height + 10, fact, body);
        const tipLabel = this.add.text(left, factText.y + factText.height + 26, 'VISITOR TIP', { fontFamily: FONT, fontSize: '15px', fontStyle: 'bold', color: '#b5541c' });
        const tipText = this.add.text(left, tipLabel.y + tipLabel.height + 6, tip, { ...body, wordWrap: { width: textWidth - 16 } });

        this.cardH = tipText.y + tipText.height + 12 + pad;

        // Background: soft shadow, cream card, warm border, and a tinted box for the tip.
        const bg = this.add.graphics();

        bg.fillStyle(0x3a2416, 0.25);
        bg.fillRoundedRect(-w / 2 + 4, 8, w, this.cardH, 22);
        bg.fillStyle(0xfff4e0, 1);
        bg.fillRoundedRect(-w / 2, 0, w, this.cardH, 22);
        bg.lineStyle(3, 0xd8a465, 1);
        bg.strokeRoundedRect(-w / 2, 0, w, this.cardH, 22);
        bg.fillStyle(0xfbe3c2, 1);
        bg.fillRoundedRect(left - 10, tipLabel.y - 10, textWidth + 20, tipText.y + tipText.height - tipLabel.y + 20, 12);

        // Close button. The invisible zone is bigger than the circle so it is easy to tap.
        const bx = w / 2 - 34;
        const by = 34;
        const closeCircle = this.add.circle(bx, by, 20, 0xf0d2a6);
        const closeCross = this.add.text(bx, by - 1, '×', { fontFamily: FONT, fontSize: '30px', color: '#7a3b1e' }).setOrigin(0.5);
        const closeZone = this.add.zone(bx, by, 64, 64).setInteractive({ useHandCursor: true });

        closeZone.on('pointerup', () => this.hideFactCard());

        this.card.add([ bg, titleText, factText, tipLabel, tipText, closeCircle, closeCross, closeZone ]);

        // Slide up with a little bounce.
        this.cardOpen = true;
        this.tweens.killTweensOf(this.card);
        this.card.setVisible(true);
        this.tweens.add({ targets: this.card, y: height - this.cardH - 20, duration: 450, ease: 'Back.easeOut' });
    }

    hideFactCard ()
    {
        if (!this.cardOpen) { return; }

        this.cardOpen = false;
        this.tweens.killTweensOf(this.card);
        this.tweens.add({
            targets: this.card,
            y: this.scale.height + 20,
            duration: 280,
            ease: 'Cubic.easeIn',
            onComplete: () => this.card.setVisible(false)
        });
    }

    // The Game scene asks this before moving the avatar, so a tap on the card
    // (for example on the close button) doesn't also walk the avatar.
    isPointerOnUI (pointer)
    {
        if (!this.card.visible) { return false; }

        const left = this.scale.width / 2 - this.cardW / 2;

        return pointer.x >= left && pointer.x <= left + this.cardW && pointer.y >= this.card.y;
    }

    // ---- Toast -------------------------------------------------------------------------

    createToast ()
    {
        this.toastBg = this.add.graphics();
        this.toastText = this.add.text(14, 0, '', { fontFamily: FONT, fontSize: '22px', fontStyle: 'bold', color: '#5a2e12' }).setOrigin(0.5);
        this.toast = this.add.container(this.scale.width / 2, 110, [ this.toastBg, this.toastText ])
            .setDepth(600)
            .setVisible(false);
    }

    showToast (message)
    {
        this.toastText.setText(message);

        // Pill-shaped background sized to the text, with a little simit ring as an icon.
        const w = this.toastText.width + 76;
        const h = this.toastText.height + 22;
        const g = this.toastBg;

        g.clear();
        g.fillStyle(0xfff1d6, 1);
        g.fillRoundedRect(-w / 2, -h / 2, w, h, h / 2);
        g.lineStyle(3, 0xe0a24a, 1);
        g.strokeRoundedRect(-w / 2, -h / 2, w, h, h / 2);
        g.lineStyle(5, 0xb8742f, 1);
        g.strokeCircle(-w / 2 + 26, 0, 8);

        // Fade in and drop down; when that is done, wait, then fade out.
        this.tweens.killTweensOf(this.toast);
        this.toast.setVisible(true).setAlpha(0).setY(80);
        this.tweens.add({
            targets: this.toast,
            alpha: 1,
            y: 110,
            duration: 350,
            ease: 'Cubic.easeOut',
            onComplete: () =>
            {
                this.tweens.add({
                    targets: this.toast,
                    alpha: 0,
                    y: 95,
                    delay: 2200,
                    duration: 400,
                    ease: 'Cubic.easeIn',
                    onComplete: () => this.toast.setVisible(false)
                });
            }
        });
    }
}
