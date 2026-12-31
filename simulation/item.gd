class_name Item
extends Claimable
## One physical thing that can be carried, such as a log, a stone or a meal.

enum Kind { LOG, BERRIES, GRAIN, STONE, ORE, TOOL }
enum Place { GROUND, CARRIED, STORED, IN_BUILDING }

const KIND_NAMES: Dictionary[Kind, String] = {
	Kind.LOG: "logs",
	Kind.BERRIES: "berries",
	Kind.GRAIN: "grain",
	Kind.STONE: "stone",
	Kind.ORE: "ore",
	Kind.TOOL: "tools",
}
## How many seasons food keeps before it spoils.
const SHELF_LIFE: Dictionary[Kind, int] = {
	Kind.BERRIES: 3,
	Kind.GRAIN: 7,
}

var kind: Kind
## Id of the tree, bush, crop plot, rock or smithy it came from.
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
	return kind == Kind.BERRIES or kind == Kind.GRAIN


## A granary keeps food good for longer than the usual shelf life.
func is_spoiled(tick: int, keeping: float) -> bool:
	return (is_food()
			and tick - created_tick > SHELF_LIFE[kind] * keeping * Calendar.TICKS_PER_SEASON)
