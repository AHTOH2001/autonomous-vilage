class_name Flame
extends Claimable
## One burning tree, crop plot or building.

var cell: Vector2i
var ticks_left: int
## Set when it is a building that burns.
var building: Building


func _init(at_cell: Vector2i, burn_ticks: int, burning_building: Building = null) -> void:
	cell = at_cell
	ticks_left = burn_ticks
	building = burning_building
