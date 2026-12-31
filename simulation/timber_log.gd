class_name TimberLog
extends RefCounted
## One physical log. It remembers the tree it came from for as long as it exists.

enum Place { GROUND, CARRIED, STORED, IN_BUILDING }

var id: int
var tree_id: int
var cell: Vector2i
var place: Place = Place.GROUND
## Id of the villager who intends to move this log, or -1.
var reserved_by: int = -1


func _init(log_id: int, source_tree_id: int, at_cell: Vector2i) -> void:
	id = log_id
	tree_id = source_tree_id
	cell = at_cell
