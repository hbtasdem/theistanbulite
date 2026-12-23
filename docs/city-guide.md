# City guide: building Istanbul in The Istanbulite

Spec for Claude Code. Read `CLAUDE.md` first. This file explains how the city is structured, how to build it in Godot, and in what order.

## 1. The big picture

The city is **district dioramas joined by real Istanbul transport, chosen from an illustrated city map.**

- **District:** a hand-crafted isometric scene (about 10x10 to 16x16 tiles) with 2 to 4 spots inside. Example: Galata.
- **City map (hub):** an illustrated map of Istanbul (Golden Horn, Bosphorus, Europe and Asia) with a pin per district. Districts unlock as you explore.
- **Transit ride:** a short playable vignette (30 to 60 seconds, skippable) that moves you between districts: ferry, Tünel, İstiklal tram, Galata Bridge walk, Marmaray.
- **Cat companion:** a street cat adopts the player in Galata and follows them everywhere, including on transit rides.

Player loop: arrive in a district, explore, talk to locals, do a mini-activity, collect a postcard and a souvenir, find the secret, then pick an exit, ride, and arrive in the next district.

## 2. The district recipe

Every district must contain these ingredients. A `District` base script checks for them at startup and prints a warning for anything missing (debug builds only).

| Ingredient | Node or data | Notes |
| --- | --- | --- |
| Hero landmark | `Landmark` node | Recognisable silhouette, fades see-through when the player walks behind it |
| A local character | `NPC` node + dialogue JSON | Has a small story that continues on later visits |
| A cozy mini-activity | `MiniActivity` scene | 1 to 3 minutes, rooted in real culture (pour tea, haggle, fish, feed cats, play tavla) |
| A real tip card | `TipSpot` + `data/city/tips.json` | Practical and true; mark unverified facts `# TODO verify` |
| A collectible | `Collectible` node | Postcard for the album + souvenir for the avatar's home |
| Ambient life | `AmbientSpawner` | Cats, seagulls, passers-by, sounds |
| A secret | `Secret` node | Reward for exploring (hidden cat, special viewpoint) |
| A time-of-day moment | `preferred_time` in data | Lighting preset when the player arrives at the right time |
| Exits | `ExitPoint` nodes | Each links to a transit ride or a walk to a neighbouring district |

## 3. Godot structure

```
game/
  scenes/city/
    city_map/city_map.tscn
    districts/
      district_base.tscn        inherited by every district
      galata/galata.tscn
      eminonu/eminonu.tscn      + hasan_amca.gd, susam.gd
    transit/
      transit_ride_base.tscn    inherited by every ride
      ferry/ferry_ride.tscn
      tunel/tunel_ride.tscn     (later)
    activities/
      tea_pouring/tea_pouring.tscn
      simit_making/simit_making.tscn
  scripts/components/
    district.gd  landmark.gd  npc.gd  tip_spot.gd  collectible.gd
    secret.gd  exit_point.gd  ambient_spawner.gd  occluder_fade.gd
    companion_cat.gd  transit_ride.gd  mini_activity.gd
  data/city/
    districts.json  transit.json  tips.json  collectibles.json
  data/dialogue/city/
    galata_tower_guide.json  eminonu_hasan_amca.json
```

Reuse the interaction and dialogue systems from Chapter 0 if they exist; extend them rather than writing new ones. If they don't exist yet, build them as reusable components here.

### Isometric rules

- `TileMapLayer` with isometric 2:1 tiles (64x32). Ground, decoration and collision layers kept separate.
- Y-sort on the world root so the player, the cat, NPCs and props overlap correctly.
- `AStarGrid2D` for tap-to-walk; buildings, props and water are solid.
- `OccluderFade` component: buildings and the landmark fade to about 35% opacity when the player is behind them.
- Camera: follows the player smoothly, clamped to the map. Portrait default shows about 8 to 9 tiles across, with sky and skyline visible at the top. Pinch-to-zoom and mouse wheel within limits.

### Data formats (examples)

`data/city/districts.json`

```json
{
  "galata": {
    "name": "Galata",
    "side": "europe",
    "scene": "res://scenes/city/districts/galata/galata.tscn",
    "unlocked_by_default": true,
    "preferred_time": "golden_hour",
    "map_pin": [985, 452],
    "exits": [
      {"id": "karakoy_pier", "transit": "ferry_karakoy_kadikoy", "to": "kadikoy"},
      {"id": "bridge_end", "transit": "walk_galata_bridge", "to": "eminonu"},
      {"id": "tunel_station", "transit": "tunel", "to": "istiklal"}
    ]
  }
}
```

`data/city/transit.json`

```json
{
  "ferry_karakoy_kadikoy": {
    "name": "Ferry: Karaköy to Kadıköy",
    "scene": "res://scenes/city/transit/ferry/ferry_ride.tscn",
    "real_minutes": 20,
    "play_seconds": 45,
    "crosses_continents": true,
    "moments": ["feed_seagulls", "buy_tea"]
  }
}
```

`real_minutes` is the real-world travel time, shown to the player and used later by the flight planner to judge what fits a layover. Keep these values approximate and labelled "about".

`data/city/tips.json`

```json
{
  "galata_tower_view": {
    "title": "Galata Tower",
    "fact": "Built by the Genoese in the 14th century.",
    "tip": "Go before sunset for the view and expect a queue.",
    "verified": false
  }
}
```

## 4. Transit rides

`TransitRide` base scene:

- Starts with a short title card ("Ferry to Kadıköy · about 20 min").
- A **Skip** button appears after 3 seconds and always works.
- Plays 1 to 3 small optional moments (feed a seagull a simit, buy tea, chat with a passenger). Nothing is required.
- The cat companion is always present.
- Ends by calling `SceneRouter` to load the destination district at the matching `ExitPoint` spawn.

**Ferry ride (first one to build):** side view, parallax shores scrolling past, gentle bobbing, wake, seagulls following the boat. Tap a seagull to toss a simit; tap the tea seller for a tulip glass of çay. The Asian shore arrives at the end.

## 5. City map hub

- Illustrated map of Istanbul with the Golden Horn, the Bosphorus and the Sea of Marmara. Europe and Asia labelled.
- One pin per district: unlocked (colour) or locked (grey). Tapping an unlocked pin shows a small card: name, one-line description, ways to get there (transit options with real minutes).
- Shows a dotted route preview for the chosen trip.
- The postcard album opens from here.

## 6. Cat companion

- Adopted in Galata through a short moment (feed it, it follows you).
- Follows the player with a small offset using the same pathfinding; never blocks movement.
- Idle behaviours: sit, groom, nap, chase a pigeon, sit on the player's lap at tea tables.
- Persists across scenes and saves its name and colour in `GameState`.
- The player can name it.

## 7. Art and visual polish

**Current art is placeholder.** Code-drawn shapes are for layout and flow only. Do not spend effort making them pretty; real art comes from a human artist working to a style bible (in progress: isometric pixel art inspired by Ottoman miniature maps, İznik tiles and vintage Turkish travel posters).

Build everything so real art can drop in without code changes:

- Each visual in its own node (`Sprite2D` or `AnimatedSprite2D`) separate from logic, collision and interaction.
- Placeholder nodes are named `*_placeholder` and grouped under `placeholder`.
- Asset paths follow `assets/art/<area>/<object>_<state>.png` (for example `assets/art/galata/simit_cart_idle.png`).
- Keep pixel-art import settings ready: nearest filtering, no mipmaps.

Polish systems Claude Code can build now (they make real art look professional):

- 2D lighting presets per time of day (`CanvasModulate` + light textures), switchable at runtime.
- Water shader (shimmer and gentle waves), wind sway for awnings, flags and plants.
- Particles: tea steam, dust motes in sunlight, leaves, ferry wake.
- Small life animations: idle breathing, blinking, tail flicks, squash and stretch on taps.
- Subtle post-processing: colour grading per time of day, very light grain. Off by default on low-end phones.

## 8. Content and cultural rules

- Facts and tips must be true. Unsure means `"verified": false` and a note to the founder.
- Places of worship are shown respectfully: visiting etiquette (dress code, prayer times), no game mechanics that trivialise them.
- Use correct Turkish spelling and characters (ı, İ, ş, ğ, ç, ö, ü). Fonts must support them.
- Locals are warm, specific characters, never stereotypes.

## 9. Build order and acceptance criteria

Work through these in order. Finish, test and commit each before starting the next.

1. **District framework + Galata rebuilt properly**
   - `district_base.tscn` with the recipe check, `OccluderFade`, camera, tap-to-walk.
   - Galata built on it from data, with placeholder art: tower, houses, simit seller, tea tables, tip spot, postcard, rooftop secret cat, exits.
   - Done when: Galata loads from `districts.json`, the recipe check passes, and walking, occlusion and interactions all work on a phone-size window.
2. **Cat companion**
   - Adoption moment, following, idle behaviours, naming, saved in `GameState`.
   - Done when: the cat follows smoothly without blocking, and survives a scene change and an app restart.
3. **Transit ride base + ferry ride**
   - `transit_ride_base.tscn`, Skip after 3 seconds, title card with real minutes, seagull and tea moments.
   - Done when: Galata's pier exit plays the ferry and arrives at a placeholder Kadıköy scene at the right spawn.
4. **City map hub**
   - Pins from `districts.json`, locked and unlocked states, district cards, route preview, album button.
   - Done when: the player can return to the map from any district and travel to any unlocked one.
5. **Polish systems**
   - Lighting presets, water shader, particles, life animations.
   - Done when: Galata switches between golden hour and night and still runs at 60 FPS on an iPhone.
6. **Second district: Eminönü via the Galata Bridge walk**
   - Built purely from the recipe and data, to prove the system scales.
   - Done when: adding Eminönü needs no changes to shared code.

## 10. Testing each step

- Run in Godot with a portrait phone-size window (720x1280) and touch emulation.
- Export to the founder's iPhone at the end of steps 1, 3 and 5.
- Check FPS with the debug overlay; target a steady 60.
- Tell the founder exactly what to tap and what they should see.
