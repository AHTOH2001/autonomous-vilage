class_name Building
extends RefCounted
## A building on the map, finished or under construction.

var id: int
var definition: BuildingDefinition
var origin: Vector2i
## Number of finished stages, which is also the index of the current stage.
var stage: int = 0
var work_done: int = 0
var logs: Array[TimberLog] = []
## Logs a villager has already promised to bring.
var logs_on_the_way: int = 0


func _init(building_id: int, recipe: BuildingDefinition, at_origin: Vector2i) -> void:
	id = building_id
	definition = recipe
	origin = at_origin


func is_complete() -> bool:
	return stage >= definition.get_stage_count()


func get_rect() -> Rect2i:
	return Rect2i(origin, definition.size)


## The free cell in front of the building where people come and go.
func get_door_cell() -> Vector2i:
	return origin + Vector2i(definition.size.x / 2, definition.size.y)


## Logs still missing before the current stage can start.
func get_missing_logs() -> int:
	if is_complete():
		return 0
	return definition.get_logs_through_stage(stage) - logs.size()


## Logs still missing before the whole building is done.
func get_remaining_logs() -> int:
	return 0 if is_complete() else definition.get_total_logs() - logs.size()


func can_be_worked_on() -> bool:
	return not is_complete() and get_missing_logs() <= 0


func get_stage_name() -> String:
	return "finished" if is_complete() else BuildingDefinition.STAGE_NAMES[stage]


func get_stage_progress() -> float:
	return 1.0 if is_complete() else float(work_done) / definition.work_per_stage[stage]


## Adds one tick of work. Returns true when that finishes the current stage.
func add_work() -> bool:
	work_done += 1
	if work_done < definition.work_per_stage[stage]:
		return false
	work_done = 0
	stage += 1
	return true
