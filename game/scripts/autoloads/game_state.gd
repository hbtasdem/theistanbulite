# game_state.gd  (autoload name: GameState)
# ---------------------------------------------------------------------------
# Holds everything we remember about the player, and saves it to a JSON file.
#
# "Autoload" means Godot creates this node once when the game starts and
# keeps it alive through every scene change. Any script can reach it by name:
#
#     GameState.data["current_chapter"] = 1
#     GameState.save_game()
#
# Where is the save file? "user://" is a private folder per app:
#   - Mac:      ~/Library/Application Support/Godot/app_userdata/The Istanbulite/
#   - Phones:   inside the app's own storage
# In the editor: Project > Open User Data Folder.
#
# Robustness rules:
#   1. A missing or broken save never crashes the game: we start fresh.
#      A broken file is kept as "save.broken.json" so it can be inspected.
#   2. Every save has a "save_version". When we change what's saved, raise
#      SAVE_VERSION and teach _migrate() how to upgrade old saves.
#   3. We write to a temporary file first and then swap it in, so if the
#      phone dies mid-save, the old save is still intact.
# ---------------------------------------------------------------------------
extends Node

const SAVE_PATH := "user://save.json"
const TEMP_PATH := "user://save.json.tmp"
const BROKEN_PATH := "user://save.broken.json"

# Raise this by 1 whenever the shape of the saved data changes.
const SAVE_VERSION := 1

# The player's data. Always has every key from _default_data().
var data: Dictionary = {}


func _ready() -> void:
	load_game()


# The starting values for a brand-new player. Add new fields HERE: old save
# files that don't have them yet simply get these defaults when loaded.
func _default_data() -> Dictionary:
	return {
		"save_version": SAVE_VERSION,
		"player_name": "",
		"current_chapter": 0,
		"completed_quests": [],     # quest ids, e.g. "find_gate_b12"
		"visited_locations": [],    # location ids, e.g. "galata_tower"
		"music_volume": 0.8,        # 0.0 (off) to 1.0 (full)
		"sfx_volume": 0.8,

		# The player's look: numbers into the lists in person.gd.
		# (Older saves without "skin"/"accessory" just use the defaults.)
		"avatar": { "skin": 2, "hair": 0, "top": 0, "bag": 0, "accessory": 0 },

		# Chapter 0 (the plane) progress, so the app can resume mid-chapter.
		# Steps, in order: "landing", "seated", "standing", "welcomed", "done"
		"chapter_00_step": "landing",
		"chapter_00_freshened": false,   # has the player used the overhead bin?

		# Chapter 1 (the IST hall) progress. Steps, in order:
		#   "bridge"   walking in over the jet bridge
		#   "hall"     in the hall, on the way to the signs
		#   "signs"    standing under the yellow signs, choosing
		#   "transfer" chose International Transfer (stay in the airport)
		#   "city"     chose Arrivals / Exit (into the city)
		#   "gate"     back from the city, at the gate (Deniz's postcard)
		"chapter_01_step": "bridge",

		# The player's trip, filled in when they scan their boarding pass
		# (empty until then). See scripts/autoloads/layover.gd.
		"trip": {},
		# The in-game time of day, in minutes after midnight (460 = 07:40).
		"clock_minutes": 460.0,
		# Tip ids the player has already seen (see data/tips/).
		"seen_tips": [],

		# The city (see docs/city-guide.md). Where the player is: a district
		# id from data/city/districts.json and the ExitPoint they arrived at.
		# An empty district means they haven't arrived yet (still on the map).
		"city": { "district": "", "spawn": "" },
		# How many times the player has talked to each city NPC (by NPC id),
		# so their little stories carry on.
		"npc_visits": {},
		# Ids from data/city/collectibles.json, and secrets and mini-activities
		# the player has found or done.
		"postcards": [],
		"souvenirs": [],
		"secrets_found": [],
		"activities_done": [],

		# Deniz's story thread (see scripts/autoloads/deniz.gd):
		#   sent     her messages so far, by id: "list", "head_back", "thanks"
		#   done     ids of the items ticked on her list (deniz_list.json)
		#   unread   messages the player hasn't opened yet
		#   postcard the postcard you posted her: { "front", "lines" }
		"deniz": { "sent": [], "done": [], "unread": 0, "postcard": {} },
	}


# Throw away the current data and start as a new player (does not save).
func start_new_game() -> void:
	data = _default_data()


# Start the story again from the plane, keeping the player's look and
# settings. Used by the "Replay from the plane" testing buttons. (Saves.)
func restart_story() -> void:
	var fresh := _default_data()
	for key in ["chapter_00_step", "chapter_00_freshened", "chapter_01_step", "current_chapter",
			"seen_tips", "city", "npc_visits", "postcards", "souvenirs", "secrets_found", "activities_done",
			"deniz"]:
		data[key] = fresh[key]
	Layover.reset()
	Deniz.reset()
	save_game()


# Write the data to disk. Returns true if it worked.
func save_game() -> bool:
	data["save_version"] = SAVE_VERSION

	# 1. Write everything into a temporary file.
	var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if file == null:
		push_error("GameState: could not write save (error %d)" % FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify(data, "\t"))   # "\t" = readable, indented
	file.close()

	# 2. Swap the finished file in place of the old save.
	var error := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(TEMP_PATH),
		ProjectSettings.globalize_path(SAVE_PATH))
	if error != OK:
		push_error("GameState: could not replace save file (error %d)" % error)
		return false
	return true


# Read the save from disk. Never crashes: anything wrong means a fresh start.
func load_game() -> void:
	start_new_game()   # begin from defaults; loaded values go on top

	if not FileAccess.file_exists(SAVE_PATH):
		print("GameState: no save file yet, starting fresh.")
		return

	var text := FileAccess.get_file_as_string(SAVE_PATH)
	var loaded = JSON.parse_string(text)   # null if the text isn't valid JSON

	if typeof(loaded) != TYPE_DICTIONARY:
		push_warning("GameState: save file is broken, starting fresh.")
		_keep_broken_save()
		return

	var version := int(loaded.get("save_version", 0))
	if version > SAVE_VERSION:
		# Made by a newer version of the game: we can't safely read it.
		push_warning("GameState: save is from a newer game version, starting fresh.")
		_keep_broken_save()
		return

	loaded = _migrate(loaded, version)

	# Copy over only the fields we know, and only if they have the right type.
	# Anything odd keeps its default instead of causing errors later.
	for key in data:
		if not loaded.has(key):
			continue
		var value = loaded[key]
		# JSON has no "whole numbers": 3 comes back as 3.0. Turn it back.
		if typeof(value) == TYPE_FLOAT and typeof(data[key]) == TYPE_INT:
			value = int(value)
		if typeof(value) == typeof(data[key]):
			data[key] = value
		else:
			push_warning("GameState: ignoring '%s', it has the wrong type." % key)

	data["save_version"] = SAVE_VERSION
	print("GameState: save loaded.")


# Upgrades an old save, one version at a time. Example for the future:
#
#     if version < 2:
#         saved["player_name"] = saved.get("name", "")   # field was renamed
#
func _migrate(saved: Dictionary, version: int) -> Dictionary:
	if version < 1:
		pass   # version 1 is the first one: nothing to upgrade yet.
	return saved


# Move a bad save aside (instead of deleting it) so it can be looked at.
func _keep_broken_save() -> void:
	DirAccess.rename_absolute(
		ProjectSettings.globalize_path(SAVE_PATH),
		ProjectSettings.globalize_path(BROKEN_PATH))


# Godot tells every node about app events. We save when the player leaves:
#   - APPLICATION_PAUSED: the app went to the background on a phone
#     (phones may then close it without warning, so this is the last chance)
#   - WM_CLOSE_REQUEST:   the window is being closed on the Mac
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()
