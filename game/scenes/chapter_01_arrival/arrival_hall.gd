# arrival_hall.gd
# ---------------------------------------------------------------------------
# Placeholder for Chapter 1. For now it only says "coming next", and has a
# button to replay Chapter 0 from the start (handy while testing).
# ---------------------------------------------------------------------------
extends Control

const CHAPTER_0 := "res://scenes/chapter_00_plane/plane_cabin.tscn"


func _ready() -> void:
	$SafeArea/Column/Replay.pressed.connect(_on_replay_pressed)


func _on_replay_pressed() -> void:
	# Reset only Chapter 0's progress; the avatar's look is kept.
	GameState.data["chapter_00_step"] = "landing"
	GameState.data["chapter_00_freshened"] = false
	GameState.data["current_chapter"] = 0
	GameState.save_game()
	SceneRouter.change_scene(CHAPTER_0)
