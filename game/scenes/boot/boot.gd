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
const ARRIVAL_HALL := "res://scenes/chapter_01_arrival/arrival_hall.tscn"

# How long the title stays on screen before fading (in seconds). Keep it
# short: "playable in 60 seconds" starts here.
const TITLE_SECONDS := 1.2


func _ready() -> void:
	await get_tree().create_timer(TITLE_SECONDS).timeout
	SceneRouter.change_scene(_where_to_continue())


# Where should this player continue? Grows as chapters are added.
func _where_to_continue() -> String:
	if GameState.data["chapter_00_step"] == "done":
		return ARRIVAL_HALL
	return CHAPTER_0
