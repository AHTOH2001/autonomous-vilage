class_name ForestTree
extends RefCounted
## A single tree. Its age is worked out from the tick it was planted.

enum Stage { SAPLING, YOUNG, MATURE, STUMP }

const YOUNG_AGE: float = 1200.0
const MATURE_AGE: float = 3600.0

var id: int
var cell: Vector2i
var planted_tick: int
## How fast this tree grows compared with the average.
var growth_rate: float
var felled_tick: int = -1
var planted_by_villager: bool = false
## Id of the villager working on this tree, or -1.
var reserved_by: int = -1


func _init(tree_id: int, at_cell: Vector2i, tick: int, rate: float) -> void:
	id = tree_id
	cell = at_cell
	planted_tick = tick
	growth_rate = rate


func get_age(tick: int) -> float:
	return (tick - planted_tick) * growth_rate


func get_stage(tick: int) -> Stage:
	if felled_tick >= 0:
		return Stage.STUMP
	var age: float = get_age(tick)
	if age >= MATURE_AGE:
		return Stage.MATURE
	return Stage.YOUNG if age >= YOUNG_AGE else Stage.SAPLING
