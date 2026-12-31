class_name Wolf
extends RefCounted
## One wolf of a pack.

const TICKS_PER_CELL: float = 3.2

var id: int
var cell: Vector2i
var path: Array[Vector2i] = []
var move_progress: float = 0.0
var health: float = 1.0
## Until this tick it runs away.
var scared_until: int = -1


func _init(wolf_id: int, at_cell: Vector2i) -> void:
	id = wolf_id
	cell = at_cell


func get_position(tick_fraction: float = 0.0) -> Vector2:
	if path.is_empty():
		return Vector2(cell)
	var step: float = TICKS_PER_CELL * Vector2(cell).distance_to(Vector2(path[0]))
	return Vector2(cell).lerp(Vector2(path[0]), minf(move_progress + tick_fraction / step, 1.0))
