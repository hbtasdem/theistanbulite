# collectible.gd
# ---------------------------------------------------------------------------
# A district's collectible: a postcard for the album and a souvenir for the
# player's home (both described in data/city/collectibles.json). Tap it to
# collect them; they're saved in GameState["postcards"] / ["souvenirs"].
# ---------------------------------------------------------------------------
class_name Collectible
extends CellNode

## The id in data/city/collectibles.json (usually the district's id).
@export var collectible_id := ""


func _init() -> void:
	tappable = true


func is_collected() -> bool:
	return collectible_id in GameState.data["postcards"]


func interact(district: District) -> void:
	if is_collected():
		district.show_toast("You already have this postcard. It's in your album.")
		return
	var data := CityData.collectible(collectible_id)
	var postcard: Dictionary = data.get("postcard", {})
	var souvenir: Dictionary = data.get("souvenir", {})
	await TipCard.show_card(district.ui_layer, {
		"kind": "POSTCARD", "title": postcard.get("title", ""), "text": postcard.get("caption", "") })
	if not souvenir.is_empty():
		await TipCard.show_card(district.ui_layer, {
			"kind": "SOUVENIR", "title": souvenir.get("name", ""), "text": souvenir.get("caption", "") })
	GameState.data["postcards"].append(collectible_id)
	GameState.data["souvenirs"].append(collectible_id)
	GameState.save_game()
	# Show where it went: a little postcard flies into the album button.
	await district.album_button.fly_in(district.ui_layer)
	district.show_toast("Postcard added to your album. Tap Postcards to see it.")
	if interactable:
		interactable.set_hinted(false)
