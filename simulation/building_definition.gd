class_name BuildingDefinition
extends Resource
## The recipe for a kind of building. Edit the .tres files in data/buildings.

const STAGE_NAMES: Array[String] = ["foundation", "frame", "walls", "roof"]

@export var id: StringName
@export var display_name: String
## What it is for, in the words the player reads.
@export_multiline var description: String
@export var size: Vector2i = Vector2i(2, 2)
## Logs that must be on site before each stage can start.
@export var logs_per_stage: PackedInt32Array = PackedInt32Array([1, 1, 1, 1])
## Stones that must be on site before each stage can start.
@export var stones_per_stage: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## Ticks of work each stage takes one builder.
@export var work_per_stage: PackedInt32Array = PackedInt32Array([50, 50, 50, 50])
@export var residents: int = 0
## The trade that works here. Child means it is nobody's workplace.
@export var trade: Villager.Job = Villager.Job.CHILD
@export var roof_color: Color = Color.SADDLE_BROWN


func get_stage_count() -> int:
	return logs_per_stage.size()


func get_total(kind: Item.Kind) -> int:
	return get_needed_through_stage(kind, get_stage_count() - 1)


## Pieces needed in total by the time the given stage starts.
func get_needed_through_stage(kind: Item.Kind, stage: int) -> int:
	var per_stage: PackedInt32Array = PackedInt32Array()
	if kind == Item.Kind.LOG:
		per_stage = logs_per_stage
	elif kind == Item.Kind.STONE:
		per_stage = stones_per_stage
	var total: int = 0
	for index: int in mini(stage + 1, per_stage.size()):
		total += per_stage[index]
	return total
