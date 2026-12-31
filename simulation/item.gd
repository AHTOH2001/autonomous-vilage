class_name Item
extends Claimable
## One physical thing that can be carried: a log or a meal's worth of food.

enum Kind { LOG, BERRIES, GRAIN }
enum Place { GROUND, CARRIED, STORED, IN_BUILDING }

## How many seasons food keeps before it spoils.
const SHELF_LIFE: Dictionary[Kind, int] = {
	Kind.BERRIES: 3,
	Kind.GRAIN: 7,
}

var kind: Kind
## Id of the tree, bush or crop plot it came from.
var source_id: int
var cell: Vector2i
var place: Place = Place.GROUND
var created_tick: int


func _init(item_kind: Kind, source: int, at_cell: Vector2i, tick: int) -> void:
	kind = item_kind
	source_id = source
	cell = at_cell
	created_tick = tick


func is_food() -> bool:
	return kind != Kind.LOG


func is_spoiled(tick: int) -> bool:
	return is_food() and tick - created_tick > SHELF_LIFE[kind] * Calendar.TICKS_PER_SEASON
