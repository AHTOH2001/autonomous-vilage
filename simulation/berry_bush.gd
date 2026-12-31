class_name BerryBush
extends Claimable
## A wild bush. It bears berries in summer and autumn and needs time to recover.

const MEALS: int = 4
const RECOVERY_TICKS: int = Calendar.TICKS_PER_SEASON * 3

var id: int
var cell: Vector2i
var ready_tick: int = 0


func _init(bush_id: int, at_cell: Vector2i) -> void:
	id = bush_id
	cell = at_cell


func is_ripe(tick: int) -> bool:
	var season: Calendar.Season = Calendar.get_season(tick)
	var in_season: bool = season == Calendar.Season.SUMMER or season == Calendar.Season.AUTUMN
	return in_season and tick >= ready_tick
