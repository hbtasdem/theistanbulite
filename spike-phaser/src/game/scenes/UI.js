// UI.js
// ---------------------------------------------------------------------------
// A scene that runs on top of the Game scene. Its camera never moves or zooms,
// so everything here stays pinned to the screen:
//   - the debug overlay (FPS and time to first frame), bottom-left
//   - the toast message, top-centre
//   - the fact card that slides up from the bottom
//
// Everything is placed inside the phone's safe area (away from the notch and
// the home bar) and laid out again whenever the screen size changes.
// With Scale.RESIZE, 1 game pixel = 1 CSS pixel, so sizes below are CSS px.
// ---------------------------------------------------------------------------

import * as Phaser from 'phaser';
import { getSafeArea } from '../safeArea.js';

const FONT = '"Trebuchet MS", "Segoe UI", system-ui, sans-serif';
const MARGIN = 12;   // gap between UI and the edge of the safe area

export class UI extends Phaser.Scene
{
    constructor ()
    {
        // active: true starts this scene together with the others.
        super({ key: 'UI', active: true });
    }

    create ()
    {
        this.createDebugOverlay();
        this.createFactCard();
        this.createToast();

        this.layout();

        this.scale.on('resize', this.layout, this);
        this.events.once('shutdown', () => this.scale.off('resize', this.layout, this));
    }

    // Font sizes follow the screen's short side, so a phone gets the same
    // comfortable sizes in portrait and landscape.
    sizes ()
    {
        const shortSide = Math.min(this.scale.width, this.scale.height);
        const body = Phaser.Math.Clamp(Math.round(shortSide / 23), 15, 19);

        return {
            body,
            title: Math.round(body * 1.45),
            label: Math.round(body * 0.75),
            pad: Math.round(body * 1.2)
        };
    }

    // Called at start-up and on every resize / rotation.
    layout ()
    {
        const { width, height } = this.scale;

        this.safe = getSafeArea();

        // Debug overlay: bottom-left corner of the safe area (clear of the
        // home bar), so it doesn't cover the sky and the tower.
        this.debugText.setPosition(this.safe.left + 8, height - this.safe.bottom - 8);

        // Toast: centred horizontally in the safe area, a little below the top.
        this.toastX = this.safe.left + (width - this.safe.left - this.safe.right) / 2;
        this.toastY = this.safe.top + 64;
        this.toast.setPosition(this.toastX, this.toastY);

        // Fact card: rebuild it for the new width, and put it straight in place.
        if (this.cardOpen)
        {
            this.buildFactCard(this.cardData);
            this.tweens.killTweensOf(this.card);
            this.card.y = this.cardOpenY();
        }
        else
        {
            this.card.setPosition(this.cardCentreX(), height + 20);
        }
    }

    // ---- Debug overlay ------------------------------------------------------------

    createDebugOverlay ()
    {
        this.debugText = this.add.text(0, 0, '', {
            fontFamily: 'monospace',
            fontSize: '12px',
            color: '#ffffff',
            backgroundColor: 'rgba(30, 18, 10, 0.55)',
            padding: { x: 5, y: 3 }
        })
            .setOrigin(0, 1)   // anchor at its bottom-left corner
            .setDepth(400);    // below the fact card, which covers it while open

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
        this.cardOpen = false;
        this.cardData = null;
        this.cardW = 0;
        this.cardH = 0;

        // The container's (0, 0) is the middle of the card's top edge.
        // It waits just below the screen until it is needed.
        this.card = this.add.container(0, 0).setDepth(500).setVisible(false);
    }

    cardCentreX ()
    {
        return this.safe.left + (this.scale.width - this.safe.left - this.safe.right) / 2;
    }

    cardOpenY ()
    {
        return this.scale.height - this.safe.bottom - MARGIN - this.cardH;
    }

    // (Re)creates the card's contents for the current screen size.
    buildFactCard ({ title, fact, tip })
    {
        const s = this.sizes();
        const available = this.scale.width - this.safe.left - this.safe.right - MARGIN * 2;
        const w = Math.min(available, 520);
        const pad = s.pad;
        const left = -w / 2 + pad;
        const textWidth = w - pad * 2;
        const closeR = Math.round(s.body * 1.1);   // close button radius
        const body = { fontFamily: FONT, fontSize: `${s.body}px`, color: '#4a3a2c', wordWrap: { width: textWidth }, lineSpacing: 3 };

        this.cardW = w;
        this.card.removeAll(true);
        this.card.x = this.cardCentreX();

        // Title (wrapped so it never runs under the close button).
        const titleText = this.add.text(left, pad, title, {
            fontFamily: FONT, fontSize: `${s.title}px`, fontStyle: 'bold', color: '#7a3b1e',
            wordWrap: { width: textWidth - closeR * 2 - 8 }
        });
        const factText = this.add.text(left, titleText.y + titleText.height + 8, fact, body);
        const tipLabel = this.add.text(left, factText.y + factText.height + pad, 'VISITOR TIP', {
            fontFamily: FONT, fontSize: `${s.label}px`, fontStyle: 'bold', color: '#b5541c'
        });
        const tipText = this.add.text(left, tipLabel.y + tipLabel.height + 4, tip, { ...body, wordWrap: { width: textWidth - 16 } });

        this.cardH = tipText.y + tipText.height + 10 + pad;

        // Background: soft shadow, cream card, warm border, and a tinted box for the tip.
        const radius = 18;
        const bg = this.add.graphics();

        bg.fillStyle(0x3a2416, 0.25);
        bg.fillRoundedRect(-w / 2 + 3, 6, w, this.cardH, radius);
        bg.fillStyle(0xfff4e0, 1);
        bg.fillRoundedRect(-w / 2, 0, w, this.cardH, radius);
        bg.lineStyle(2, 0xd8a465, 1);
        bg.strokeRoundedRect(-w / 2, 0, w, this.cardH, radius);
        bg.fillStyle(0xfbe3c2, 1);
        bg.fillRoundedRect(left - 8, tipLabel.y - 8, textWidth + 16, tipText.y + tipText.height - tipLabel.y + 16, 10);

        // Close button. The invisible zone (48 px) is bigger than the circle,
        // so it is easy to hit with a thumb.
        const bx = w / 2 - pad - closeR + 6;
        const by = pad + closeR - 6;
        const closeCircle = this.add.circle(bx, by, closeR, 0xf0d2a6);
        const closeCross = this.add.text(bx, by - 1, '×', { fontFamily: FONT, fontSize: `${Math.round(closeR * 1.5)}px`, color: '#7a3b1e' }).setOrigin(0.5);
        const closeZone = this.add.zone(bx, by, Math.max(48, closeR * 2 + 16), Math.max(48, closeR * 2 + 16)).setInteractive({ useHandCursor: true });

        closeZone.on('pointerup', () => this.hideFactCard());

        this.card.add([ bg, titleText, factText, tipLabel, tipText, closeCircle, closeCross, closeZone ]);
    }

    // card = { title, fact, tip }. Builds the card, then slides it up.
    showFactCard (card)
    {
        this.cardData = card;
        this.buildFactCard(card);

        this.cardOpen = true;
        this.tweens.killTweensOf(this.card);
        this.card.setVisible(true);
        this.card.y = this.scale.height + 20;
        this.tweens.add({ targets: this.card, y: this.cardOpenY(), duration: 450, ease: 'Back.easeOut' });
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

        const left = this.card.x - this.cardW / 2;

        return pointer.x >= left && pointer.x <= left + this.cardW && pointer.y >= this.card.y;
    }

    // ---- Toast -------------------------------------------------------------------------

    createToast ()
    {
        this.toastBg = this.add.graphics();
        this.toastText = this.add.text(0, 0, '', { fontFamily: FONT, fontStyle: 'bold', color: '#5a2e12' }).setOrigin(0.5);
        this.toast = this.add.container(0, 0, [ this.toastBg, this.toastText ])
            .setDepth(600)
            .setVisible(false);
    }

    showToast (message)
    {
        const s = this.sizes();

        this.toastText.setFontSize(s.body + 1).setText(message);

        // Pill-shaped background sized to the text, with a little simit ring as an icon.
        const ring = Math.round(s.body * 0.4);
        const w = this.toastText.width + ring * 2 + 44;
        const h = this.toastText.height + 18;
        const g = this.toastBg;

        this.toastText.x = ring + 6;

        g.clear();
        g.fillStyle(0xfff1d6, 1);
        g.fillRoundedRect(-w / 2, -h / 2, w, h, h / 2);
        g.lineStyle(2, 0xe0a24a, 1);
        g.strokeRoundedRect(-w / 2, -h / 2, w, h, h / 2);
        g.lineStyle(4, 0xb8742f, 1);
        g.strokeCircle(-w / 2 + 16 + ring, 0, ring);

        // Fade in and drop down; when that is done, wait, then fade out.
        this.tweens.killTweensOf(this.toast);
        this.toast.setVisible(true).setAlpha(0).setPosition(this.toastX, this.toastY - 24);
        this.tweens.add({
            targets: this.toast,
            alpha: 1,
            y: this.toastY,
            duration: 350,
            ease: 'Cubic.easeOut',
            onComplete: () =>
            {
                this.tweens.add({
                    targets: this.toast,
                    alpha: 0,
                    y: this.toastY - 12,
                    delay: 2200,
                    duration: 400,
                    ease: 'Cubic.easeIn',
                    onComplete: () => this.toast.setVisible(false)
                });
            }
        });
    }
}
