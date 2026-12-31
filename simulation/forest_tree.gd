class_name ForestTree
extends Claimable
## A single tree. Its age is worked out from the tick it was planted.

enum Stage { SAPLING, YOUNG, MATURE, STUMP }

const YOUNG_AGE: float = Calendar.TICKS_PER_YEAR * 0.7
const MATURE_AGE: float = Calendar.TICKS_PER_YEAR * 2.0

var id: int
var cell: Vector2i
var planted_tick: int
## How fast this tree grows compared with the average.
var growth_rate: float
var felled_tick: int = -1
## Work already done to fell it. It stays if the woodcutter takes a break.
var chopped: float = 0.0
var planted_by_villager: bool = false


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
