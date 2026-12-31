class_name BuildingDefinition
extends Resource
## The recipe for a kind of building. Edit the .tres files in data/buildings.

const STAGE_NAMES: Array[String] = ["foundation", "frame", "walls", "roof"]

@export var id: StringName
@export var display_name: String
@export var size: Vector2i = Vector2i(2, 2)
## Logs that must be on site before each stage can start.
@export var logs_per_stage: PackedInt32Array = PackedInt32Array([1, 1, 1, 1])
## Ticks of work each stage takes one builder.
@export var work_per_stage: PackedInt32Array = PackedInt32Array([50, 50, 50, 50])
@export var residents: int = 0
@export var roof_color: Color = Color.SADDLE_BROWN


func get_stage_count() -> int:
	return logs_per_stage.size()


func get_total_logs() -> int:
	return get_logs_through_stage(get_stage_count() - 1)


## Logs needed in total by the time the given stage starts.
func get_logs_through_stage(stage: int) -> int:
	var total: int = 0
	for index: int in mini(stage + 1, get_stage_count()):
		total += logs_per_stage[index]
	return total
