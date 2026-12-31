class_name VillagerTask
extends RefCounted
## Something a villager could do, how much they want to, and how far along they are.

enum Kind {
	EAT, FORAGE, HARVEST, SOW, STORE_FOOD, BUILD, SUPPLY_SITE, STORE_LOGS, FELL_TREE, PLANT_TREE, REST
}

var kind: Kind
var score: float
var label: String
var reason: String
var target_cell: Vector2i
var building: Building
## Everything this task keeps others from using: a tree, a bush, plots or items.
var claims: Array[Claimable] = []
## Which part of the task the villager has reached.
var step: int = 0
var ticks_worked: int = 0


func _init(task_kind: Kind, task_score: float, task_label: String, why: String) -> void:
	kind = task_kind
	score = task_score
	label = task_label
	reason = why


func is_working() -> bool:
	return ticks_worked > 0 and kind != Kind.REST and kind != Kind.EAT
