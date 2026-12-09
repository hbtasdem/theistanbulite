# tip_spot.gd
# ---------------------------------------------------------------------------
# A little sign with a real, practical tip. Tapping it shows the tip card
# (from data/city/tips.json). It can be read again as often as you like.
# ---------------------------------------------------------------------------
class_name TipSpot
extends CellNode

const TIPS_FILE := "res://data/city/tips.json"

## The tip's id in data/city/tips.json.
@export var tip_id := ""


func _init() -> void:
	tappable = true
	if hint_text == "":
		hint_text = "Tip"


func interact(district: District) -> void:
	await TipCard.show_tip(district.ui_layer, TIPS_FILE, tip_id, false)
