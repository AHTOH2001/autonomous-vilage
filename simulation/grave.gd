class_name Grave
extends RefCounted
## Marks where someone was buried, and remembers who they were.

var name: String
var age: int
var cause: String
var year: int
var cell: Vector2i


func _init(villager: Villager, why: String, at_cell: Vector2i, tick: int) -> void:
	name = villager.name
	age = villager.get_age(tick)
	cause = why
	year = Calendar.get_year(tick)
	cell = at_cell
