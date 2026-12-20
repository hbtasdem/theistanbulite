# boot.gd
# ---------------------------------------------------------------------------
# The first scene the game opens (set as "Main Scene" in Project Settings).
#
# By the time this runs, the autoloads already exist and GameState has
# already loaded the save file. Boot shows the title for a moment, then
# fades into the scene where the player left off.
# ---------------------------------------------------------------------------
extends Control

const CHAPTER_0 := "res://scenes/chapter_00_plane/plane_cabin.tscn"
const IST_HALL := "res://scenes/chapter_01_airport/ist_hall.tscn"
const STAY_IN_AIRPORT := "res://scenes/chapter_01_airport/stay_in_airport.tscn"
const CITY_MAP := "res://scenes/city/city_map/city_map.tscn"
const GATE := "res://scenes/chapter_01_airport/gate.tscn"

# How long the title stays on screen before fading (in seconds). Keep it
# short: "playable in 60 seconds" starts here.
const TITLE_SECONDS := 1.2


func _ready() -> void:
	await get_tree().create_timer(TITLE_SECONDS).timeout
	SceneRouter.change_scene(_where_to_continue())


# Where should this player continue? Grows as chapters are added.
func _where_to_continue() -> String:
	if GameState.data["chapter_00_step"] != "done":
		return CHAPTER_0
	# Chapter 1: the hall, or the way the player chose at the signs.
	match GameState.data["chapter_01_step"]:
		"transfer":
			return STAY_IN_AIRPORT
		"gate":
			return GATE
		"city":
			# In a district already? Back there. Otherwise, the city map.
			var district := CityData.district(GameState.data["city"].get("district", "")) \
				if GameState.data["city"].get("district", "") != "" else {}
			var scene: String = district.get("scene", "")
			return scene if ResourceLoader.exists(scene) else CITY_MAP
	return IST_HALL
