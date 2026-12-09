# secret.gd
# ---------------------------------------------------------------------------
# A small reward for exploring: a cat on a rooftop, a special viewpoint.
# It has no tap ring (that would give it away!), but tapping close to it
# still finds it. Found secrets are saved in GameState["secrets_found"].
# ---------------------------------------------------------------------------
class_name Secret
extends CellNode

## A unique id, saved once found.
@export var secret_id := ""
## The card's title and text when it's found.
@export var title := "You found a secret!"
@export_multiline var message := ""


func _init() -> void:
	tappable = true
	solid = false
	walk_to_use = false   # secrets are often out of reach (on a roof)


func _ready() -> void:
	super._ready()
	# Keep the tap area, but hide the ring: it's a secret.
	interactable.modulate.a = 0.0


func is_found() -> bool:
	return secret_id in GameState.data["secrets_found"]


func interact(district: District) -> void:
	if is_found():
		district.show_toast(title)
		return
	await TipCard.show_card(district.ui_layer, { "kind": "SECRET", "title": title, "text": message })
	GameState.data["secrets_found"].append(secret_id)
	GameState.save_game()
