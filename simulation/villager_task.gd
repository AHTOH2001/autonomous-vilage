class_name VillagerTask
extends RefCounted
## Something a villager could do, how much they want to, and how far along they are.

enum Kind { REST, FELL_TREE, PLANT_TREE, STORE_LOGS, SUPPLY_SITE, BUILD }

var kind: Kind
var score: float
var label: String
var reason: String
var tree: ForestTree
var building: Building
var logs: Array[TimberLog] = []
## Which part of the task the villager has reached.
var step: int = 0
var ticks_worked: int = 0


func _init(task_kind: Kind, task_score: float, task_label: String, why: String) -> void:
	kind = task_kind
	score = task_score
	label = task_label
	reason = why
