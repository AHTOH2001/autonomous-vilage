class_name VillagerTask
extends RefCounted
## Something a villager could do, how much they want to, and how far along they are.

enum Kind {
	EAT, FORAGE, HARVEST, WEED, SOW, STORE_FOOD, BUILD, REPAIR, SUPPLY_SITE,
	STORE_GOODS, TAKE_TOOL, MINE, FORGE, FELL_TREE, PLANT_TREE, PRAY, REST
}

var kind: Kind
var score: float
var label: String
## Whose trade this is. CHILD means that anyone can do it equally well.
var trade: Villager.Job = Villager.Job.CHILD
var reason: String
var target_cell: Vector2i
var building: Building
## What a carrying task is about.
var cargo: Item.Kind = Item.Kind.LOG
## Everything this task keeps others from using: a tree, a bush, plots or items.
var claims: Array[Claimable] = []
## Which part of the task the villager has reached.
var step: int = 0
var ticks_worked: float = 0.0


func _init(task_kind: Kind, task_score: float, task_label: String, why: String) -> void:
	kind = task_kind
	score = task_score
	label = task_label
	reason = why


func is_working() -> bool:
	return ticks_worked > 0.0 and kind != Kind.REST and kind != Kind.PRAY and kind != Kind.EAT
