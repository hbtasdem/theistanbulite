# exit_point.gd
# ---------------------------------------------------------------------------
# A way out of a district (a ferry pier, the end of a bridge, a station),
# and also the spot where you appear when you arrive that way.
#
# Its `exit_id` matches an entry in the district's "exits" list in
# data/city/districts.json, which says which transit ride it starts and
# where it goes. Rides come in a later step: until a ride has a scene, the
# exit shows a friendly "coming soon" card with the real travel time.
# ---------------------------------------------------------------------------
class_name ExitPoint
extends CellNode

## Matches an "id" in the district's "exits" (data/city/districts.json).
@export var exit_id := ""


func _init() -> void:
	tappable = true
	solid = false   # you stand on it
	tap_offset = Vector2(0, -24)


func interact(district: District) -> void:
	var exit := district.exit_data(exit_id)
	var ride := CityData.transit(exit.get("transit", ""))
	var to := CityData.district(exit.get("to", ""))
	var minutes := int(ride.get("real_minutes", 0))
	var scene: String = ride.get("scene", "")
	if scene != "" and ResourceLoader.exists(scene):
		SceneRouter.change_scene(scene)   # rides: city guide step 3
		return
	await TipCard.show_card(district.ui_layer, {
		"kind": "COMING SOON",
		"title": ride.get("name", hint_text),
		"text": "About %d min to %s. This trip is coming in a later update." % [minutes, to.get("name", "the next district")],
	})
