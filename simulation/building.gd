class_name Building
extends RefCounted
## A building on the map: under construction, in use or in ruins.

const MATERIALS: Array[Item.Kind] = [Item.Kind.LOG, Item.Kind.STONE]
## A building left alone falls apart in about this many ticks.
const TICKS_TO_COLLAPSE: float = Calendar.TICKS_PER_YEAR * 4.0
## Builders start to repair below this condition.
const WORN: float = 0.75
const REPAIR_GAIN: float = 0.3
const NEGLECT_FACTOR: float = 1.5

var id: int
var definition: BuildingDefinition
var origin: Vector2i
## Number of finished stages, which is also the index of the current stage.
var stage: int = 0
var work_done: float = 0.0
## From 1 for new to 0 when it collapses.
var condition: float = 1.0
## How fast this particular building wears compared with the average.
var wear_rate: float = 1.0
var is_ruin: bool = false
## Left behind by a village that died. Later villages take such ruins apart.
var is_former: bool = false
## Claimed while a builder is on the way to repair it.
var repair: Claimable = Claimable.new()
## Claimed while someone works inside.
var workbench: Claimable = Claimable.new()
var materials: Array[Item] = []
## Pieces that villagers have already promised to bring.
var on_the_way: Dictionary[Item.Kind, int] = {}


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


func count_materials(kind: Item.Kind) -> int:
	var count: int = 0
	for item: Item in materials:
		count += 1 if item.kind == kind else 0
	return count


## Pieces still missing before the current stage can start.
func get_missing(kind: Item.Kind) -> int:
	if is_complete() or is_ruin:
		return 0
	return definition.get_needed_through_stage(kind, stage) - count_materials(kind)


## Pieces still missing before the whole building is done.
func get_remaining(kind: Item.Kind) -> int:
	if is_complete() or is_ruin:
		return 0
	return definition.get_total(kind) - count_materials(kind)


func has_materials() -> bool:
	for kind: Item.Kind in MATERIALS:
		if get_missing(kind) > 0:
			return false
	return true


func can_be_worked_on() -> bool:
	return not is_complete() and not is_ruin and has_materials()


func needs_repair() -> bool:
	return is_complete() and condition < WORN


func get_stage_name() -> String:
	return "finished" if is_complete() else BuildingDefinition.STAGE_NAMES[stage]


func get_stage_progress() -> float:
	return 1.0 if is_complete() else float(work_done) / definition.work_per_stage[stage]


## Adds some work. Returns true when that finishes the current stage.
func add_work(amount: float) -> bool:
	work_done += amount
	if work_done < definition.work_per_stage[stage]:
		return false
	work_done = 0.0
	stage += 1
	return true


func wear_down(ticks: int, is_neglected: bool) -> void:
	var rate: float = wear_rate * (NEGLECT_FACTOR if is_neglected else 1.0)
	condition = maxf(condition - ticks * rate / TICKS_TO_COLLAPSE, 0.0)


func mend() -> void:
	condition = minf(condition + REPAIR_GAIN, 1.0)


## Everything above the foundation is lost. Returns what is lost with it.
## With a share, that part of what falls down can still be salvaged.
func collapse(salvageable: float = 0.0) -> Array[Item]:
	var kept: Array[Item] = []
	var lost: Array[Item] = []
	var room: Dictionary[Item.Kind, int] = {}
	for kind: Item.Kind in MATERIALS:
		room[kind] = definition.get_needed_through_stage(kind, 0)
	for item: Item in materials:
		if room[item.kind] > 0:
			room[item.kind] -= 1
			kept.append(item)
		else:
			lost.append(item)
	for index: int in floori(lost.size() * salvageable):
		kept.append(lost.pop_back())
	materials = kept
	is_ruin = true
	stage = 1
	work_done = 0.0
	return lost


## Clears the rubble so that builders can start again on the old foundation.
func start_rebuilding() -> void:
	is_ruin = false
	is_former = false
	condition = 1.0


## Puts a ruin back into use at once. Only settlers with a wagon full of timber can.
func restore() -> void:
	start_rebuilding()
	stage = definition.get_stage_count()
