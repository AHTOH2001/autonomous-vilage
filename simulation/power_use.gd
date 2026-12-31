class_name PowerUse
extends RefCounted
## One use of a power: what, where and when.

var definition: PowerDefinition
var cell: Vector2i
var start_tick: int
var end_tick: int


func _init(power: PowerDefinition, at_cell: Vector2i, tick: int) -> void:
	definition = power
	cell = at_cell
	start_tick = tick
	end_tick = tick + power.duration_ticks


func is_active(tick: int) -> bool:
	return tick < end_tick


func covers(other: Vector2i) -> bool:
	return Vector2(cell).distance_to(Vector2(other)) <= definition.radius
