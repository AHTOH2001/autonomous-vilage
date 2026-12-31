class_name Villager
extends RefCounted
## One person: where they are, what they carry and what they are doing.

enum Job { WOODCUTTER, BUILDER, CARRIER }

const JOB_NAMES: Dictionary[Job, String] = {
	Job.WOODCUTTER: "Woodcutter",
	Job.BUILDER: "Builder",
	Job.CARRIER: "Carrier",
}
const CARRY_LIMIT: int = 2
const TICKS_PER_CELL: float = 4.0
const LOADED_SLOWDOWN: float = 1.25

var id: int
var name: String
var job: Job
var cell: Vector2i
var path: Array[Vector2i] = []
var destination: Vector2i
## From 0 to 1, how far they are towards the first cell of the path.
var move_progress: float = 0.0
var carried: Array[TimberLog] = []
var task: VillagerTask
## Everything they considered at the last decision, best first.
var options: Array[VillagerTask] = []


func _init(villager_id: int, villager_name: String, villager_job: Job, at_cell: Vector2i) -> void:
	id = villager_id
	name = villager_name
	job = villager_job
	cell = at_cell
	destination = at_cell


func is_moving() -> bool:
	return not path.is_empty()


## Progress gained each tick towards the next cell.
func get_move_rate() -> float:
	if path.is_empty():
		return 0.0
	var ticks: float = TICKS_PER_CELL * Vector2(cell).distance_to(Vector2(path[0]))
	if not carried.is_empty():
		ticks *= LOADED_SLOWDOWN
	return 1.0 / ticks


## Position in cells. tick_fraction smooths movement between two ticks.
func get_position(tick_fraction: float = 0.0) -> Vector2:
	if path.is_empty():
		return Vector2(cell)
	var progress: float = minf(move_progress + get_move_rate() * tick_fraction, 1.0)
	return Vector2(cell).lerp(Vector2(path[0]), progress)
