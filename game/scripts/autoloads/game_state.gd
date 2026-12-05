extends Node
## GameState: the one place that holds the player's data.
##
## This script is an "autoload" (see Project > Project Settings > Globals).
## Godot creates it once when the game starts and keeps it alive across
## every scene, so any script can write `GameState.data["player_name"]`.
##
## The data is saved as a JSON file in `user://`, a private folder that
## Godot gives every game on each device (on a Mac:
## ~/Library/Application Support/Godot/app_userdata/The Istanbulite/).

## Emitted after a save file has been loaded (or a fresh one was created).
signal loaded
## Emitted after the data has been written to disk.
signal saved

## Where the save file lives.
const SAVE_PATH := "user://save.json"

## Bump this number whenever you change the shape of `data` in a way that
## old saves need fixing up. Then add a step in `_migrate()` below.
const SAVE_VERSION := 1

## All the player's data lives in this one dictionary.
## Start it with the defaults so it is never empty, even before loading.
var data: Dictionary = _default_data()


## What a brand-new player looks like. Add new fields here.
## Tip: every key here gets a default automatically when an older save
## is loaded, so adding a new field never breaks old saves.
func _default_data() -> Dictionary:
	return {
		"save_version": SAVE_VERSION,
		"player_name": "",
		"avatar": {},              # filled in by the avatar creator later
		"current_chapter": 0,      # 0 = the plane, 1 = the airport, ...
		"completed_quests": [],    # quest ids, e.g. "find_gate_f4"
		"settings": {
			"music_volume": 0.8,
			"sfx_volume": 0.8,
		},
	}


## Loads the save file. If it is missing or broken, starts fresh instead
## of crashing. Safe to call more than once.
func load_game() -> void:
	# 1. No save yet (first launch): start with the defaults.
	if not FileAccess.file_exists(SAVE_PATH):
		print("GameState: no save file yet, starting fresh.")
		reset()
		return

	# 2. Read the file as text.
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("GameState: could not open save file, starting fresh.")
		reset()
		return
	var text := file.get_as_text()
	file.close()

	# 3. Turn the text into a Dictionary. A broken file gives null
	#    (or something that is not a Dictionary), so we check for that.
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_warning("GameState: save file is broken, starting fresh.")
		_back_up_broken_save()
		reset()
		return

	# 4. Fix up older saves, then fill in any missing fields with defaults.
	var loaded_data: Dictionary = _migrate(parsed)
	data = _merge_with_defaults(loaded_data, _default_data())
	print("GameState: loaded save (version %d)." % data["save_version"])
	loaded.emit()


## Writes `data` to disk as JSON.
## We write to a temporary file first and then swap it in, so a crash in
## the middle of saving can never leave a half-written save behind.
func save_game() -> void:
	data["save_version"] = SAVE_VERSION
	var temp_path := SAVE_PATH + ".tmp"

	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		push_error("GameState: could not write save file (error %d)." % FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()

	var error := DirAccess.rename_absolute(temp_path, SAVE_PATH)
	if error != OK:
		push_error("GameState: could not replace save file (error %d)." % error)
		return
	saved.emit()


## Throws away the current data and starts a brand-new player.
func reset() -> void:
	data = _default_data()
	loaded.emit()


## Upgrades an old save to the current SAVE_VERSION, one step at a time.
func _migrate(old: Dictionary) -> Dictionary:
	# JSON stores every number as a float, so turn the version into an int.
	var version := int(old.get("save_version", 0))

	if version > SAVE_VERSION:
		# The save came from a newer version of the game. We keep what we
		# can read and let the defaults fill the rest.
		push_warning("GameState: save is from a newer game version (%d)." % version)

	# Example for the future, when SAVE_VERSION becomes 2:
	# if version < 2:
	#     old["new_field"] = old.get("old_field", "")
	#     version = 2

	old["save_version"] = SAVE_VERSION
	return old


## Returns `loaded` with every key from `defaults` that it is missing.
## Goes one level into nested dictionaries (like "settings").
func _merge_with_defaults(loaded_data: Dictionary, defaults: Dictionary) -> Dictionary:
	var result := defaults.duplicate(true)
	for key in loaded_data:
		if result.has(key) and result[key] is Dictionary and loaded_data[key] is Dictionary:
			result[key] = _merge_with_defaults(loaded_data[key], result[key])
		else:
			result[key] = loaded_data[key]
	return result


## Keeps a copy of a broken save as save.broken.json, so nothing is lost
## for good and we can look at it while debugging.
func _back_up_broken_save() -> void:
	var backup_path := SAVE_PATH.replace(".json", ".broken.json")
	DirAccess.rename_absolute(SAVE_PATH, backup_path)


## Godot calls this on the autoload when the app is about to close or is
## sent to the background on a phone. We save then, so nothing is lost
## when someone hurries off to their gate.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()
