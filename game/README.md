# The Istanbulite (Godot project)

A cozy isometric mobile game for iOS and Android that turns a Turkish Airlines layover at Istanbul Airport (IST) into a journey through Istanbul. Built with **Godot 4.7**, **GDScript** and the **Compatibility** renderer.

Open this `game/` folder in Godot (Import > select `game/project.godot`) and press **F5** (Mac: **Cmd+B**) to run. You should see "The Istanbulite", then a soft fade into "Chapter 0: Landing in Istanbul".

## Our five design pillars

Every feature should pass these five checks:

1. **Never make anyone miss a flight.** Gate times and boarding always come first. The game nudges people toward their gate, never away from it.
2. **Playable in 60 seconds.** No long intros, sign-ups or splash screens. A tired traveler should be playing within a minute.
3. **Cozy, not grindy.** No timers that punish, no endless chores. Short, kind, satisfying moments.
4. **Real Istanbul, real tips.** Places, food and advice are true and useful on an actual trip.
5. **Beautiful enough to share.** Every screen should look good in a screenshot.

## Folder structure

```
game/
├── project.godot          Project settings (open this file in Godot)
├── scenes/                Everything you can "go to" in the game
│   ├── boot/              First scene: loads the save, then fades to chapter 0
│   └── chapter_00_plane/  Chapter 0: on the plane, landing in Istanbul
├── scripts/               Reusable code (not tied to one scene)
│   ├── autoloads/         Global helpers Godot keeps alive all game long
│   ├── components/        Small reusable behaviours (e.g. "tappable", "walker")
│   └── ui/                Reusable UI scripts (e.g. SafeAreaContainer)
├── assets/                Imported files (stored with Git LFS)
│   ├── art/
│   ├── audio/music/
│   ├── audio/sfx/
│   └── fonts/
├── data/                  Game content as JSON, so it's easy to edit
│   ├── quests/
│   ├── dialogue/
│   └── locations/
└── ui/                    Reusable UI scenes and themes (menus, buttons, popups)
```

Simple rules:

- **New chapter?** Add a folder like `scenes/chapter_01_airport/`.
- **Script used by one scene only?** Keep it next to that scene (like `scenes/boot/boot.gd`).
- **Script used in many places?** Put it in `scripts/`.
- **Empty folders** hold a `.gitkeep` file, because Git doesn't save empty folders. Delete it once the folder has real files.

## Autoloads (global helpers)

Find them in **Project > Project Settings > Globals > Autoload**. Any script can use them by name.

### GameState (`scripts/autoloads/game_state.gd`)

Holds all the player's data in one dictionary and saves it as JSON.

```gdscript
GameState.data["player_name"] = "Ayşe"
GameState.save_game()            # writes user://save.json
GameState.load_game()            # reads it back (Boot already does this)
GameState.reset()                # start a brand-new player
```

- The save has a `save_version`. If you change what's saved, increase `SAVE_VERSION` and add an upgrade step in `_migrate()`.
- If the save file is missing or broken, the game starts fresh instead of crashing. A broken file is kept as `save.broken.json` for debugging.
- The game also saves automatically when the app closes or goes to the background.
- On a Mac, the save is in `~/Library/Application Support/Godot/app_userdata/The Istanbulite/`.

### SceneRouter (`scripts/autoloads/scene_router.gd`)

Changes scenes with a soft fade.

```gdscript
SceneRouter.go_to("res://scenes/chapter_00_plane/plane_cabin.tscn")
```

- The fade is a full-screen rectangle on a `CanvasLayer` (layer 100), drawn on top of everything.
- While it fades, it blocks taps, so a double tap can't press a button twice. Extra `go_to()` calls during a fade are ignored.
- For taps in the game world, use `_unhandled_input()` rather than `_input()`, so the fade can block them too.

## Safe area (notches and home bars)

`scripts/ui/SafeAreaContainer` keeps UI away from the notch, camera hole and home bar using `DisplayServer.get_display_safe_area()`.

- Put buttons and text **inside** a SafeAreaContainer.
- Put backgrounds **outside** it, so they still fill the screen edge to edge.
- Real safe areas only exist on phones. To preview one on your Mac, select the SafeArea node and tick **Simulate Notch On Desktop** in the Inspector.

See `scenes/chapter_00_plane/plane_cabin.tscn` for an example.

## Project settings (and why)

| Setting | Value | Why |
| --- | --- | --- |
| Viewport size | 720 x 1280 | Our design size for a portrait phone |
| Window size override | 405 x 720 | Makes the test window fit on a laptop screen |
| Stretch mode | `canvas_items` | Text and UI stay crisp at any screen size |
| Stretch aspect | `expand` | Taller or wider phones show a bit more, with no black bars |
| Orientation | Portrait | Phones are held upright for this game |
| Allow HiDPI | On | Sharp on Retina and other high-density screens |
| Emulate touch from mouse | On | Mouse clicks act like finger taps when testing on a Mac |
| Renderer | Compatibility | Runs on the widest range of phones |
| Import ETC2/ASTC | On | Texture compression that phones need for export |

With `expand`, design your important UI for 720 x 1280, and let backgrounds extend beyond it.

## Git and assets

- Images, audio, fonts, `.aseprite` and `.psd` files are stored with **Git LFS** (see `.gitattributes` in the repo root). Run `git lfs install` once on your computer.
- `.godot/` (Godot's cache) and export builds are ignored (see `.gitignore`). Export builds into `game/builds/`.
- **Do commit** the small `*.import` files next to your assets (like `tower.png.import`) and the `*.uid` files next to scripts. Godot 4 needs them to keep import settings and references stable.
- Close the Godot editor before pulling big changes, so it doesn't overwrite files that changed underneath it.
