# activity_spot.gd
# ---------------------------------------------------------------------------
# Where a cozy mini-activity happens, like the tea tables in Galata. Tapping
# it opens the activity's scene (a MiniActivity) over the district. When it
# finishes, the activity's id is saved in GameState["activities_done"].
# ---------------------------------------------------------------------------
class_name ActivitySpot
extends CellNode

## A unique id, saved once done.
@export var activity_id := ""
## The MiniActivity scene to open.
@export_file("*.tscn") var activity_scene := ""


func _init() -> void:
	tappable = true


func interact(district: District) -> void:
	if not ResourceLoader.exists(activity_scene):
		push_error("ActivitySpot: no scene at " + activity_scene)
		return
	var activity: MiniActivity = load(activity_scene).instantiate()
	district.ui_layer.add_child(activity)
	await activity.finished
	activity.queue_free()
	if not activity_id in GameState.data["activities_done"]:
		GameState.data["activities_done"].append(activity_id)
		GameState.save_game()
	await district.tick_deniz("activity:" + activity_id)
