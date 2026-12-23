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
│   ├── chapter_00_plane/  Chapter 0: on the plane, landing in Istanbul
│   ├── chapter_01_airport/  Chapter 1: the IST hall, and the airport placeholder
│   └── city/            The city: the city map, districts (Galata) and
│                        mini-activities (see "The city" below)
├── scripts/             Code that is shared by many scenes
│   ├── autoloads/       Always-present helpers (see "Autoloads" below)
│   ├── components/      Reusable world pieces: Interactable, GridWalker,
│   │                    FollowCamera, Person, Person3D, and the city's
│   │                    District and its recipe components
│   ├── ui/              Reusable UI: SafeAreaContainer, DialogueBox,
│   │                    FreshenUpScreen, ChapterHud, LayoverClock, TipCard
│   └── utils/           Helpers with no node of their own (Iso maths)
├── assets/              Files made outside Godot (stored with Git LFS)
│   ├── art/             Sprites, tiles, backgrounds
│   ├── audio/music/     Music tracks
│   ├── audio/sfx/       Sound effects
│   └── fonts/           Font files
├── data/                Game content as JSON, so it can change without code
│   ├── quests/
│   ├── dialogue/
│   ├── tickets/         Boarding passes the player scans
│   ├── tips/            Real travel tips shown on tip cards
│   ├── city/            Districts, transit, tips, collectibles, the map
│   └── locations/
└── ui/                  Shared UI scenes and theme.tres (font size, buttons)
    └── phone/           The phone (phone.tscn) and its apps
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
| `AudioManager`| `scripts/autoloads/audio_manager.gd`  | `AudioManager.play_sfx("seatbelt_ding")`, `play_loop` / `stop_loop`. |
| `Dialogue`    | `scripts/autoloads/dialogue.gd`       | `await Dialogue.play(file, conversation_id)` shows a conversation. |
| `Layover`     | `scripts/autoloads/layover.gd`        | The layover clock: time of day, time left until the flight, and the "never miss a flight" rules. |
| `Deniz`       | `scripts/autoloads/deniz.gd`          | Deniz's story thread: her list, her three texts, the postcard. See "Deniz's list" below. |
| `DevMenu`     | `scripts/autoloads/dev_menu.gd`       | Debug builds only: the DEV button and its "Jump to…" menu for testing. |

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

**AudioManager (sound hooks)**

- Code asks for sounds by name. The file is looked up as
  `assets/audio/sfx/<name>.ogg` (or `.wav`, `.mp3`). Until it exists, the
  Output panel prints `[sound placeholder] <name>` instead.
- To add a real sound, drop a file with that exact name into
  `assets/audio/sfx/`. No code changes needed.
- Names used so far: `engine_hum` (loop), `touchdown`, `seatbelt_ding`,
  `stand_up`, `bin_open`, `ui_tap`, `door_open`, `scan_ok`, `message_in`,
  `list_tick`, `postbox`.

**Layover (the "never miss a flight" pillar)**

- The clock starts when the boarding pass is scanned
  (`Layover.start_from_ticket(...)`). The trip and the time of day are
  saved in `GameState.data["trip"]` and `["clock_minutes"]`.
- Time only passes while a scene sets `Layover.running = true`, at
  `GAME_MINUTES_PER_SECOND` (0.5: one real minute is 30 game minutes).
- **Before offering anything that takes time, call
  `Layover.can_fit(minutes)`.** It says yes only if, afterwards, there is
  still `HEAD_TO_GATE_MINUTES` (90) left. Grey out what doesn't fit and
  say why, kindly.
- Under 90 minutes, `is_time_short()` is true and `time_short` fires: show
  a gentle "head to your gate". The clock never runs past boarding time
  (45 minutes before departure), so the flight can't be missed.
- In the city the clock also **waits once it's time to head back**
  (`hold_minutes_left`, set by each district: the quickest way back, plus
  the 90 minutes, plus 30 to spare). `is_held()` says it's waiting.
  `CITY_TRIP_MINUTES` (6 hours) is how long a city trip needs.

**Dialogue**

- Conversations live in JSON files in `data/dialogue/`, never in code.
  The format is explained at the top of `scripts/autoloads/dialogue.gd`;
  `data/dialogue/chapter_00.json` is a working example with choices.
- A typo in a file (missing step, broken JSON) is reported in the Output
  panel and ends the conversation. It never crashes the game.

## Reusable building blocks

- **Interactable** (`scripts/components/interactable.gd`): makes something
  tappable. It shows a soft pulsing ring while `enabled`; `set_hinted(true)`
  adds a bouncing arrow and a short label. `approach_cells` are the tiles
  the player walks to before it's used. The scene listens to `tapped`.
  In 3D scenes, put it in a CanvasLayer and set `anchor_3d` to a 3D node:
  the ring then sits on top of that object on screen.
- **GridWalker** (`scripts/components/grid_walker.gd`): add it to a node
  to make that node walk an `AStarGrid2D` with pathfinding. Solid cells
  (seats, people) are walked around.
- **FollowCamera** (`scripts/components/follow_camera.gd`): follows a node,
  stays inside `bounds`, and can keep a second node (`also_show`) in view.
- **Person** (`scripts/components/person.gd`): the greybox 2D character,
  plus the avatar options: skin tones, colours and accessories (only ever
  add new ones at the END of a list, so saved numbers stay valid).
- **Person3D** (`scripts/components/person_3d.gd`): the same idea in 3D,
  built from capsules and spheres, standing or seated.
- **Phone** (`ui/phone/phone.tscn`): the player's phone. It peeks in at
  the right edge (1/3 of the screen tall); swiping it in (or tapping it)
  makes it big in the middle. `phone.set_app(control)` puts the boarding
  pass on its screen; apps live in `ui/phone/apps/`. Once Deniz has sent
  her list, the phone adds **Messages** and **for Deniz** by itself, with
  tabs along the bottom (`phone.show_app("messages")`). `phone.covers(point)`
  tells a scene to ignore world taps that were meant for the phone.
- **TicketScannerApp** (`ui/phone/apps/ticket_scanner_app.gd`): scans the
  boarding pass from `data/tickets/` and starts the layover clock.
- **ChapterHud** (`scripts/ui/chapter_hud.gd`): goal text top left, the
  **LayoverClock** top right (hidden until the scan), toasts at the bottom.
- **TipCard** (`scripts/ui/tip_card.gd`): `await TipCard.show_tip(layer,
  file, id)` shows a tip from `data/tips/` once. To add a tip, add an
  entry to the JSON file; keep it true and note its source.

## Chapter 0: Landing in Istanbul (first-person greybox)

Plain shapes and flat colours: it's about layout, flow and feel, not looks.
You see the cabin through your own eyes: a simple 3D scene built from
boxes (`scenes/chapter_00_plane/cabin_3d.gd`, with a map of the cabin at
the top). The flow lives in `plane_cabin.gd`; the camera glides between
named "poses" (seated, at the bin, in the aisle, in front of Elif...).

1. **Window view** (about 10 seconds): a morning-blue sky, and Istanbul
   appears in layers as you descend: the Bosphorus with ferries, hills of
   little red-roofed houses, looping seagulls, then the Bosphorus Bridge,
   a waterfront palace and a distant mosque.
   Touchdown (shake + sound hook), then you pull back from the window to
   your seat (row 8, window seat). The `REVEAL_*` timings at the top of
   `window_view.gd` control when each layer fades in.
2. **Seatbelt sign** dings off after a short pause, then "Tap to stand up".
3. **Overhead bin**: you step into your aisle and look up; your bin door
   glows. Tapping it opens the Freshen up screen (skin, hair, top, bag,
   accessory), saved in `GameState.data["avatar"]`.
4. **Elif**: you face down the aisle. Tap her (or anywhere) and you walk
   straight to her (about 5 s, `WALK_SECONDS`). She welcomes you
   (dialogue from JSON).
5. **Door** slides open and you turn towards it. Tap it to walk out and
   down the jet bridge, straight into Chapter 1 with no cut (see below).

Only five other passengers are on board, so the cabin feels calm: one
waves at you, a little kid peeks over a seat, and the others glance around
(`PASSENGERS` in `cabin_3d.gd`; faces and the wave are in `person_3d.gd`).
The cabin's look is a calm, modern one: cool light greys and soft whites,
charcoal and slate seats, oval windows, open overhead bins and cool white
light along the ceiling, with small copper and red touches. The front wall
you walk towards is dark slate with copper waves and a simple tulip.
Progress is saved after every step in `GameState.data["chapter_00_step"]`
(`landing`, `seated`, `standing`, `welcomed`, `done`), so the app resumes
where it left off. **Replay from the plane** (in Chapter 1's zones) resets it.

**Testing shortcut (debug builds only):** a small **DEV** button on the left edge
of every screen opens a "Jump to…" menu: the plane, the hall, the signs, the city
map, Galata, Galata at "time to head back", and the gate. Each jump starts a fresh
story and sets up what that moment needs (the boarding pass, Deniz's list, the
clock). It lives in `scripts/autoloads/dev_menu.gd`; add a jump there.

## Chapter 1: Istanbul Airport (IST)

The main hall is first person (`scenes/chapter_01_airport/ist_hall.gd`, the
3D hall is built in `ist_hall_3d.gd`, with a map at the top). Everything
after the signs is isometric.

1. **Jet bridge**: you keep walking from the plane into the hall in one
   go. There's no fade: the plane, the jet bridge and the hall are one
   world, built in **both** chapters' scenes (`IstHall3D.placement()` says
   where the hall stands, seen from the cabin). Halfway down the bridge,
   Chapter 0 switches to Chapter 1 with `SceneRouter.swap_scene_now()`,
   handing over the exact camera position (`IstHall3D.handoff_eyes`), so
   both scenes show the same picture at that moment. On the way, the
   cabin's light blends into the hall's daylight (`IstHall3D.AMBIENT_*`,
   `SUN_*`), so nothing jumps. The walk slows down just inside the hall.
2. **The hall**: big, bright and airy: a high ceiling of warm wood slats
   with skylights, white walls and columns, wooden benches, a café and
   shops with signs that stick out from the wall so you can read them
   as you walk. A few travelers stroll back and forth with suitcases;
   where they are comes from the clock (`Time.get_ticks_msec()`), so they
   don't jump at the handover. Your phone peeks in from the
   right: swipe it in and scan your boarding pass. That fills in your
   flight, gate, departure time and layover, and the clock appears.
   Tap anywhere to walk to the signs (6 seconds).
3. **The signs**: yellow-and-black overhead signs split into
   **International Transfer** and **Arrivals / Exit**. A tip card
   (Touristanbul) shows the first time you get here. The signs only work
   after the scan, and Arrivals is greyed out when `Layover.can_fit()`
   says there isn't time for a city trip (`CITY_TRIP_MINUTES`, 6 hours).
4. **Choosing**: the ceiling lifts away and the camera rises into the
   isometric view, then the next scene fades in. **International
   Transfer** goes to `stay_in_airport.tscn`, a small isometric
   placeholder (`iso_zone.gd`) until the user study (GitHub issue #4)
   shapes the airport story. **Arrivals / Exit** goes to the city map
   (see "The city" below).

Progress is saved in `GameState.data["chapter_01_step"]` (`bridge`,
`hall`, `signs`, `transfer`, `city`, `gate`); Boot resumes from it.
`gate` is the gate you come back to from the city, where you write
Deniz's postcard (see "Deniz's list"). Reaching a
working sign choice takes about 15 seconds.

## The city

The full plan is in [`docs/city-guide.md`](../docs/city-guide.md). The
city is **district dioramas joined by real Istanbul transport, chosen
from a city map**. Built so far (build order step 1, and the map from
issue #11):

1. **The city map** (`scenes/city/city_map/`): a placeholder map of
   Istanbul with a pin for the airport and one per district. Tap Galata:
   a card shows the ways to get there from the airport (metro, Havaist
   bus, taxi) with real travel times from `data/city/transit.json`.
   Pick one: the route draws, the layover clock moves on by the trip
   (`Layover.pass_time()`), and you arrive in Galata. A trip only shows
   as possible if there's time to get there and back and still reach
   the gate. Grey pins are districts that come later.
2. **Districts** are built on `scenes/city/districts/district_base.tscn`
   (script: `scripts/components/district.gd`). A district scene inherits
   it and has three tile layers (Ground, Decor, Collision; 64x32
   isometric tiles) and a y-sorted **World** with everything that
   stands on the tiles. The district adds the player, the camera (pinch
   or mouse-wheel zoom), the HUD with the layover clock, the phone, and
   light that follows the time of day. While you read a card, talk or
   pour tea, the clock pauses.
3. **The district recipe**: every district has a Landmark, an NPC, an
   ActivitySpot (mini-activity), a TipSpot, a Collectible, an
   AmbientSpawner, a Secret, a `preferred_time` and ExitPoints. In debug
   builds the district checks this at startup and prints a warning in
   the Output panel for anything missing.
4. **Galata** (`scenes/city/districts/galata/galata.tscn`): Galata Tower;
   Gizem the tower guide and the climb to the top; a bench with a cat;
   a San Sebastian cheesecake café; a tea
   garden where you pour çay (`scenes/city/activities/tea_pouring/`); a
   tip sign; a postcard rack (postcard + souvenir); a cat on a rooftop
   (the secret, no ring: tap it to find it); passers-by, seagulls and
   cats; and three exits: the bridge to Eminönü, and the ferry and Tünel,
   which say "coming soon" until those places are built.

5. **Eminönü** (`scenes/city/districts/eminonu/eminonu.tscn`): no houses
   of its own. It's the old city, so it looks nothing like Galata. It's laid
   out like the real map, seen looking south-west from the Galata Bridge
   (the grid's +x is north, +y is east): the Golden Horn at the bottom
   right, with the bridge going north from just north-east of the mosque;
   Yeni Mosque's prayer hall and big dome, with its big courtyard behind
   it to the top right (arcades with little domes, gates, and the şadırvan
   fountain); the Spice Bazaar's wing beside the courtyard, running down to
   the water (its wing behind the mosque isn't shown); white-canopy
   terminals on the shore in front of the courtyard; and the Kadıköy pier
   at the left end of the shore, with open quay between it and the bridge;
   the square with pigeons and the shore road to Sirkeci on the bottom
   left. The city around it is low and made of stone (Surroundings' `old_city`). Hasan amca
   (`eminonu/hasan_amca.gd`) runs a little story: he chats (he knew Deniz as
   a kid, and greets you differently if she sent you), offers to teach you
   to make simit (`scenes/city/activities/simit_making/`: roll, twist, dip
   in pekmez and sesame, bake), and the first time, his cat Susam
   (`eminonu/susam.gd`) runs off and he asks you to find her in the
   courtyard. Also: a ferry tip; a postcard rack right by the bridge; a
   seagull eyeing everyone's simit (the secret); and exits to the Galata
   Bridge, the Kadıköy ferry and the tram. The bridge takes you straight
   to Galata until the first-person walk is built.

**Moving things around in Galata**: open `galata.tscn`, select a thing
under World and change its **Cell** in the Inspector (the tile it stands
on); **Footprint** is how many tiles it covers. Paint the floor on the
Ground layer with the tiles in `city_tileset.tres` (water is marked not
walkable). Paint red tiles on the Collision layer for extra "can't walk
here" spots.

**Placeholder art**: every visual is its own node named `*_placeholder`
(in the `placeholder` group), drawn with simple shapes by
`placeholder_art.gd`. To add real art, replace that node with a Sprite2D
using `assets/art/<area>/<object>_<state>.png`. Districts draw with
nearest filtering, so pixel art stays crisp.

**Facts**: tips and travel times marked `"verified": false` show a small
red "not verified yet" note in debug builds. Check them before release.

City progress is saved in GameState: `city` (which district and where
you arrived), `npc_visits`, `postcards`, `souvenirs`, `secrets_found`,
`activities_done`. Boot resumes in the district, or on the map.

### Planned (not built yet): "fits"

Outfits will replace the colour rows on the Freshen up screen. It's
cosmetic only, so no game logic changes. The plan:

- A data file, `data/outfits.json`: a list of fits, each with an `id`, a
  name ("Bosphorus breeze", "Airport comfy"...) and the parts it uses
  (top, bottom, shoes, bag, accessory).
- The avatar save gets a `"fit": "<id>"` key next to `skin` and `hair`
  (skin and hair stay separate choices). Raise `SAVE_VERSION` then, and
  turn old colour choices into the closest fit in `_migrate()`.
- Freshen up shows fits as big cards to swipe through, instead of rows.
- Person / Person3D read the fit's parts instead of single colours.

## Deniz's list (the story thread)

The story is in [`docs/story-thread.md`](../docs/story-thread.md). Deniz is
the player's friend from Istanbul, now in New York. She's only heard through
the phone, and she is **not** a chat partner: she texts exactly three times.

1. **Her list**, a few seconds after the boarding pass scan, and only if
   there's time to leave the airport (`Layover.can_fit(CITY_TRIP_MINUTES)`).
   A banner slides down from the top; tapping it opens the phone on
   Messages. Her list is in the **for Deniz** app.
2. **"Time to head back"**, in the city, when the clock reaches the hold
   (see Layover above). The goal changes and the **To the airport** button
   (next to Postcards) glows. That button works at any time: it offers
   the ways back, and the city map plays the trip home to **your gate**
   (`scenes/chapter_01_airport/gate.tscn`).
3. **"Thank you"**, a few seconds after you post her postcard at the gate.

**Ticking items**: doing something on the list ticks it, and the clock
moves on by the item's `minutes`. A Landmark ticks `landmark:<landmark_id>`
(Galata Tower: `galata_tower`), an ActivitySpot ticks
`activity:<activity_id>` (`galata_tea`). A district does it with
`await tick_deniz("landmark:galata_tower")`. Items that no longer fit the
time grey out with a kind line from Deniz.

**The postcard** (`scripts/ui/postcard_writer.gd`): pick a picture, tap
lines to add or take them out (they come from what you did), and post it
in the yellow postbox. It's addressed to Deniz in the West Village, New
York, with a made-up street number.

**Changing the words**: everything is in JSON, no code needed.

- `data/quests/deniz_list.json`: the items, in her words, with what ticks
  each one (`done_when`), how long it takes and the line shown if it
  doesn't fit. Items with `"live": false` (the bridge, Hasan amca, the
  Blue Mosque) stay off the list until their level is built: set them to
  `true` then.
- `data/dialogue/deniz.json`: her three messages, your reply, and the
  postcard's address, pictures and lines.

Saved in `GameState.data["deniz"]`; "Replay from the plane" resets it.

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
