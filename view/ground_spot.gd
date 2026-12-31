class_name GroundSpot
extends RefCounted
## A piece of open ground or water that the player clicked.

var cell: Vector2i


func _init(at_cell: Vector2i) -> void:
	cell = at_cell
