class_name WorldGrid
extends RefCounted
## The land: which cells are water, what can be walked on, and routes between cells.

var size: Vector2i
var _water: PackedByteArray
var _reachable: PackedByteArray
var _routes: AStarGrid2D = AStarGrid2D.new()


func _init(grid_size: Vector2i) -> void:
	size = grid_size
	_water.resize(size.x * size.y)
	_reachable.resize(size.x * size.y)
	_routes.region = Rect2i(Vector2i.ZERO, size)
	_routes.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_routes.update()


func contains(cell: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, size).has_point(cell)


func is_water(cell: Vector2i) -> bool:
	return _water[_index(cell)] == 1


func set_water(cell: Vector2i) -> void:
	_water[_index(cell)] = 1
	_routes.set_point_solid(cell)


func is_walkable(cell: Vector2i) -> bool:
	return contains(cell) and not _routes.is_point_solid(cell)


## True when people can walk there from the camp.
func is_reachable(cell: Vector2i) -> bool:
	return contains(cell) and _reachable[_index(cell)] == 1


func block(rect: Rect2i) -> void:
	_routes.fill_solid_region(rect)


func unblock(rect: Rect2i) -> void:
	_routes.fill_solid_region(rect, false)


## Plain data for a saved game.
func to_data() -> Dictionary:
	var solid: PackedByteArray = PackedByteArray()
	solid.resize(size.x * size.y)
	for index: int in solid.size():
		solid[index] = 1 if _routes.is_point_solid(Vector2i(index % size.x, index / size.x)) else 0
	return {"size": size, "water": _water, "reachable": _reachable, "solid": solid}


func from_data(data: Dictionary) -> void:
	size = data["size"]
	_water = data["water"]
	_reachable = data["reachable"]
	_routes.region = Rect2i(Vector2i.ZERO, size)
	_routes.update()
	var solid: PackedByteArray = data["solid"]
	for index: int in solid.size():
		if solid[index] == 1:
			_routes.set_point_solid(Vector2i(index % size.x, index / size.x))


## Cells to walk through, without the starting cell. Empty if there is no way.
func find_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = _routes.get_id_path(from, to)
	if not cells.is_empty():
		cells.remove_at(0)
	return cells


## Marks all land connected to the start and returns how many cells that is.
func mark_reachable_from(start: Vector2i) -> int:
	_reachable.fill(0)
	_reachable[_index(start)] = 1
	var frontier: Array[Vector2i] = [start]
	var count: int = 0
	while not frontier.is_empty():
		var cell: Vector2i = frontier.pop_back()
		count += 1
		for offset: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = cell + offset
			if is_walkable(next) and not is_reachable(next):
				_reachable[_index(next)] = 1
				frontier.append(next)
	return count


func _index(cell: Vector2i) -> int:
	return cell.y * size.x + cell.x
