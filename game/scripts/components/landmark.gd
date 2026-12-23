# landmark.gd
# ---------------------------------------------------------------------------
# A district's hero landmark, like Galata Tower: big, recognisable, and it
# fades see-through when you walk behind it. Tapping it says its name (the
# district's TipSpot holds the facts and tips).
# ---------------------------------------------------------------------------
class_name Landmark
extends CellNode

## A unique id, e.g. "galata_tower". Deniz's list ticks "landmark:<id>".
@export var landmark_id := ""
## The landmark's name, e.g. "Galata Tower".
@export var landmark_name := ""
## A short line shown when it's tapped.
@export_multiline var description := ""


func _init() -> void:
	fades = true
	tappable = true
	walk_to_use = false   # admire it from anywhere


func _ready() -> void:
	if hint_text == "":
		hint_text = landmark_name
	super._ready()


func interact(district: District) -> void:
	district.show_toast(landmark_name + (": " + description if description != "" else ""), 4.0)
	if landmark_id != "":
		await district.tick_deniz("landmark:" + landmark_id)
