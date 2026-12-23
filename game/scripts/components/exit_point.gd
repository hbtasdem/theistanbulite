# exit_point.gd
# ---------------------------------------------------------------------------
# A way out of a district (a ferry pier, the end of a bridge, a station),
# and also the spot where you appear when you arrive that way.
#
# Its `exit_id` matches an entry in the district's "exits" list in
# data/city/districts.json, which says which transit ride it starts and
# where it goes. What happens when you use it:
#   - the ride has its own scene (a first-person walk, a ferry): play it
#   - no ride scene yet, but the place it goes is built: go straight
#     there (the clock moves on by the trip's real time), arriving at that
#     district's exit that leads back here
#   - neither yet: a friendly "coming soon" card with the real travel time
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
	var to_scene: String = to.get("scene", "")
	if to_scene != "" and ResourceLoader.exists(to_scene):
		_go_straight_to(exit.get("to", ""), district.district_id, minutes, to_scene)
		return
	await TipCard.show_card(district.ui_layer, {
		"kind": "COMING SOON",
		"title": ride.get("name", hint_text),
		"text": "About %d min to %s. This trip is coming in a later update." % [minutes, to.get("name", "the next district")],
	})


# Arrive in district `to_id` at its exit that leads back to `from_id`, after
# `minutes` of travel.
func _go_straight_to(to_id: String, from_id: String, minutes: int, to_scene: String) -> void:
	var arrive_at := ""
	for other in CityData.district(to_id).get("exits", []):
		if other.get("to", "") == from_id:
			arrive_at = other.get("id", "")
	Layover.pass_time(minutes)
	GameState.data["city"] = { "district": to_id, "spawn": arrive_at }
	GameState.save_game()
	SceneRouter.change_scene(to_scene)

