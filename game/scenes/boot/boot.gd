# boot.gd
# ---------------------------------------------------------------------------
# The first scene the game opens (set as "Main Scene" in Project Settings).
#
# By the time this runs, the autoloads already exist and GameState has
# already loaded the save file. Boot shows the title for a moment, then
# fades into the first scene. Later, this is the place to decide where a
# returning player should continue (e.g. based on GameState.data).
# ---------------------------------------------------------------------------
extends Control

const FIRST_SCENE := "res://scenes/chapter_00_plane/plane_cabin.tscn"

# How long the title stays on screen before fading (in seconds). Keep it
# short: "playable in 60 seconds" starts here.
const TITLE_SECONDS := 1.2


func _ready() -> void:
	await get_tree().create_timer(TITLE_SECONDS).timeout
	SceneRouter.change_scene(FIRST_SCENE)
