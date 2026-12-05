extends Control
## Boot: the very first scene the game opens (it's the "main scene" in
## Project Settings). It loads the save file, shows the title for a moment,
## then fades into the first chapter.
##
## Later, this is a good place to load settings, check the flight time,
## or decide whether to resume a saved chapter.

## The scene to open after booting.
const FIRST_SCENE := "res://scenes/chapter_00_plane/plane_cabin.tscn"

## How long the title stays on screen, in seconds. Keep it short:
## "playable in 60 seconds" means no long splash screens.
const TITLE_TIME := 0.8


func _ready() -> void:
	GameState.load_game()
	await get_tree().create_timer(TITLE_TIME).timeout
	SceneRouter.go_to(FIRST_SCENE)
