# drawing.gd
# ---------------------------------------------------------------------------
# A Node2D that shows one piece of artwork from art.gd.
#
#     var tower := Drawing.new(Art.draw_tower)
#     var house := Drawing.new(Art.draw_house.bind(house_data, 101))
#
# Godot remembers what a node drew, so the artwork function only runs again
# when we change it with set_art() (for example a cat that sits down).
# The node's position is the artwork's anchor: the point where it touches
# the ground.
# ---------------------------------------------------------------------------
class_name Drawing
extends Node2D

# A function that takes a Pen and draws into it.
var art: Callable


func _init(art_function: Callable = Callable()) -> void:
	art = art_function


func set_art(art_function: Callable) -> void:
	art = art_function
	queue_redraw()


func _draw() -> void:
	if not art.is_valid():
		return
	var pen := Pen.new()
	art.call(pen)
	pen.draw_on(self)
