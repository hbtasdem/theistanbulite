# The Istanbulite: game project

A cozy isometric mobile game for iOS and Android, built with **Godot 4.7**
(GDScript, Compatibility renderer). Open this `game/` folder in Godot.

## Design pillars

Every feature should pass these five checks:

1. **Never make anyone miss a flight.** Players may really be on a layover.
   Show time clearly, warn early, and never trap them in something they
   can't leave.
2. **Playable in 60 seconds.** From tapping the icon to doing something fun
   in under a minute. Short loading, short intros, no long tutorials.
3. **Cozy, not grindy.** No pressure, no punishing timers, no repeating chores
   for rewards. Players come back because they enjoy it, not because they must.
4. **Real Istanbul, real tips.** Real places, real history, and advice
   that works on the actual trip.
5. **Beautiful enough to share.** Every screen should be one a player would
   happily screenshot and send to a friend.

## Folder structure

```
game/
├── project.godot        Project settings (edit via Project > Project Settings)
├── scenes/              Everything you can "go to", one folder per area
│   ├── boot/            Boot: the first scene; shows the title, then moves on
│   └── chapter_00_plane/  Chapter 0: on the plane, landing in Istanbul
├── scripts/             Code that is shared by many scenes
│   ├── autoloads/       Always-present helpers (see "Autoloads" below)
│   ├── components/      Small reusable behaviours to attach to nodes
│   └── ui/              Reusable UI pieces, e.g. SafeAreaContainer
├── assets/              Files made outside Godot (stored with Git LFS)
│   ├── art/             Sprites, tiles, backgrounds
│   ├── audio/music/     Music tracks
│   ├── audio/sfx/       Sound effects
│   └── fonts/           Font files
├── data/                Game content as JSON, so it can change without code
│   ├── quests/
│   ├── dialogue/
│   └── locations/
└── ui/                  Shared UI scenes and the theme (fonts, colors, styles)
```

**Rules of thumb**

- A script that belongs to **one** scene lives **next to that scene**
  (like `scenes/boot/boot.gd`). Code used by **several** scenes goes in
  `scripts/`.
- A new chapter gets a new folder: `scenes/chapter_01_airport/`, and so on.
- Use `snake_case` for file and folder names (`plane_cabin.tscn`).
- Empty folders contain a `.gitkeep` file only so Git keeps them (Git
  ignores empty folders). Delete it once real files are in the folder.

## Autoloads

Autoloads are created once when the game starts and stay alive across scene
changes. Any script can use them by name.

| Name          | File                                  | What it does |
|---------------|---------------------------------------|--------------|
| `GameState`   | `scripts/autoloads/game_state.gd`     | Holds player data in `GameState.data`, saves to `user://save.json`. |
| `SceneRouter` | `scripts/autoloads/scene_router.gd`   | `SceneRouter.change_scene(path)` fades out, swaps scene, fades in. |

**GameState and saving**

- `GameState.save_game()` writes the save; the game also saves by itself
  when the app goes to the background.
- Every save has a `save_version`. When you change what is saved, raise
  `SAVE_VERSION` and add an upgrade step in `_migrate()`.
- A missing, broken or unreadable save never crashes the game: it starts
  fresh, and a broken file is kept as `save.broken.json`.
- To find the save on your Mac: **Project > Open User Data Folder**.

**SceneRouter**

- Always change scenes through `SceneRouter.change_scene(...)`, never with
  `get_tree().change_scene_to_file(...)` directly, so every change fades.
- Input is blocked during the fade, so a double tap can't fire twice.

## Phone screen setup

These are set in `project.godot` (Godot removes comments from that file, so
they're explained here):

| Setting | Value | Why |
|---------|-------|-----|
| Viewport size | 720 × 1280 | The "design size". We place everything in these units. |
| Orientation | Portrait | Phones are held upright for this game. |
| Stretch mode | `canvas_items` | Scales to any screen while drawing at the screen's full resolution, so text stays sharp. |
| Stretch aspect | `expand` | Taller or wider phones show a bit **more** world instead of black bars. Always anchor UI to edges, never assume exactly 720 × 1280. |
| Allow hiDPI | On | Uses every real pixel on Retina and phone screens. |
| Emulate touch from mouse | On | Mouse clicks act like finger taps when testing on the Mac. |
| ETC2/ASTC textures | On | Required to export to Android and iOS. |

**Safe area:** notches, camera holes and the home bar cover parts of the
screen. Put UI inside a `SafeAreaContainer` (see
`scripts/ui/safe_area_container.gd`); backgrounds go outside it so they
still fill the whole screen. Tick **Simulate Notch On Desktop** on the node
to preview it on the Mac.

## Git notes

- Art, audio and fonts are stored with **Git LFS** (see `../.gitattributes`).
  Install it once: `brew install git-lfs && git lfs install`.
- Commit the `.import` and `.uid` files Godot creates next to your files:
  they hold import settings and stable IDs. Godot's cache folder `.godot/`
  and export builds are ignored (see `.gitignore`).
- Export builds into a `builds/` folder; it's ignored.
