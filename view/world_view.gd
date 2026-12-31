class_name WorldView
extends Node2D
## Draws the simulation with simple shapes. It reads the world and never changes it.

const CELL_SIZE: float = 24.0
const GRASS: Color = Color(0.47, 0.62, 0.36)
const WATER: Color = Color(0.29, 0.5, 0.64)
const SHORE: Color = Color(0.74, 0.69, 0.5)
const SHADOW: Color = Color(0.0, 0.0, 0.0, 0.16)
const LEAVES: Color = Color(0.2, 0.42, 0.24)
const YOUNG_LEAVES: Color = Color(0.36, 0.58, 0.29)
const WOOD: Color = Color(0.55, 0.38, 0.23)
const CUT_WOOD: Color = Color(0.83, 0.67, 0.44)
const EARTH: Color = Color(0.56, 0.47, 0.34)
const WALL: Color = Color(0.85, 0.77, 0.62)
const SKIN: Color = Color(0.94, 0.79, 0.65)
const HIGHLIGHT: Color = Color(1.0, 0.95, 0.6)
const JOB_COLORS: Dictionary[Villager.Job, Color] = {
	Villager.Job.WOODCUTTER: Color(0.72, 0.25, 0.2),
	Villager.Job.BUILDER: Color(0.9, 0.62, 0.17),
	Villager.Job.CARRIER: Color(0.24, 0.38, 0.68),
}

var selected: RefCounted
var _sim: Simulation
var _tick_fraction: float = 0.0
var _land: ImageTexture


func show_simulation(sim: Simulation) -> void:
	_sim = sim
	selected = null
	_land = _paint_land()
	queue_redraw()


func refresh(tick_fraction: float) -> void:
	_tick_fraction = tick_fraction
	queue_redraw()


func get_world_rect() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(_sim.grid.size) * CELL_SIZE)


static func get_cell_center(cell: Vector2) -> Vector2:
	return (cell + Vector2(0.5, 0.5)) * CELL_SIZE


## Returns the villager, building or tree at a point, or null.
func find_at(point: Vector2) -> RefCounted:
	var nearest: Villager = null
	var nearest_distance: float = CELL_SIZE * 0.7
	for villager: Villager in _sim.villagers:
		var distance: float = _get_villager_point(villager).distance_to(point)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = villager
	if nearest != null:
		return nearest
	var cell: Vector2i = Vector2i((point / CELL_SIZE).floor())
	for building: Building in _sim.buildings:
		if building.get_rect().has_point(cell):
			return building
	return _sim.trees.get(cell)


func _draw() -> void:
	if _sim == null:
		return
	draw_texture_rect(_land, get_world_rect(), false)
	for tree: ForestTree in _sim.trees.values():
		_draw_tree(tree)
	_draw_loose_logs()
	for building: Building in _sim.buildings:
		_draw_building(building)
	_draw_selection()
	for villager: Villager in _sim.villagers:
		_draw_villager(villager)


func _paint_land() -> ImageTexture:
	var size: Vector2i = _sim.grid.size
	var image: Image = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGB8)
	for y: int in size.y:
		for x: int in size.x:
			var cell: Vector2i = Vector2i(x, y)
			var color: Color = GRASS
			if _sim.grid.is_water(cell):
				color = WATER
			elif _touches_water(cell):
				color = SHORE
			# A little variation per cell. It must not use the simulation's generator.
			var shade: float = float(hash(cell) % 100) / 100.0 * 0.05
			image.set_pixel(x, y, color.darkened(shade))
	return ImageTexture.create_from_image(image)


func _touches_water(cell: Vector2i) -> bool:
	for offset: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if _sim.grid.contains(cell + offset) and _sim.grid.is_water(cell + offset):
			return true
	return false


func _draw_tree(tree: ForestTree) -> void:
	var center: Vector2 = get_cell_center(Vector2(tree.cell))
	match tree.get_stage(_sim.tick):
		ForestTree.Stage.STUMP:
			draw_circle(center, 5.0, WOOD)
			draw_circle(center, 3.5, CUT_WOOD)
		ForestTree.Stage.SAPLING:
			draw_line(center + Vector2(0, 4), center - Vector2(0, 3), WOOD, 1.5)
			draw_circle(center - Vector2(0, 4), 3.0, YOUNG_LEAVES)
		ForestTree.Stage.YOUNG:
			draw_circle(center + Vector2(2, 3), 7.0, SHADOW)
			draw_circle(center, 7.0, YOUNG_LEAVES)
		ForestTree.Stage.MATURE:
			draw_circle(center + Vector2(3, 4), 11.5, SHADOW)
			draw_circle(center, 11.5, LEAVES.darkened(float(tree.id % 5) * 0.04))
			draw_circle(center - Vector2(3, 3), 5.5, LEAVES.lightened(0.12))


func _draw_loose_logs() -> void:
	var stored: int = 0
	var piles: Dictionary[Vector2i, int] = {}
	for timber: TimberLog in _sim.logs:
		if timber.place == TimberLog.Place.STORED:
			stored += 1
		elif timber.place == TimberLog.Place.GROUND:
			var index: int = piles.get(timber.cell, 0)
			piles[timber.cell] = index + 1
			_draw_log(get_cell_center(Vector2(timber.cell)) + Vector2(0, index * 5 - 5))
	# Stored logs are stacked beside the storehouse, so its stock is visible.
	var stack: Vector2 = Vector2(_sim.storehouse.get_rect().end) * CELL_SIZE + Vector2(14, -6)
	for index: int in mini(stored, 40):
		_draw_log(stack + Vector2(index / 8 * 18, -(index % 8) * 5))


func _draw_log(center: Vector2) -> void:
	draw_line(center - Vector2(7, 0), center + Vector2(7, 0), WOOD, 4.0)
	draw_circle(center + Vector2(7, 0), 2.0, CUT_WOOD)


## Shows the finished stages: foundation, frame, walls and roof.
func _draw_building(building: Building) -> void:
	var rect: Rect2 = Rect2(building.get_rect())
	rect = Rect2(rect.position * CELL_SIZE, rect.size * CELL_SIZE).grow(-2.0)
	if building.is_complete():
		draw_rect(Rect2(rect.position + Vector2(5, 6), rect.size), SHADOW)
	draw_rect(rect, EARTH, building.stage >= 1, -1.0 if building.stage >= 1 else 2.0)
	if building.is_complete():
		_draw_roof(rect, building.definition.roof_color)
		draw_rect(Rect2(rect.get_center().x - 1.0, rect.end.y - 3.0, 10.0, 5.0), WOOD.darkened(0.3))
		return
	if building.stage >= 3:
		draw_rect(rect.grow(-3.0), WALL, false, 6.0)
	if building.stage >= 2:
		for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
			var post: Vector2 = rect.position + rect.size * corner
			draw_rect(Rect2(post - Vector2(4, 4), Vector2(8, 8)), WOOD)
		draw_rect(rect, WOOD, false, 3.0)
	for index: int in building.logs.size() - _count_used_logs(building):
		_draw_log(rect.position + Vector2(14, 10 + index * 6))
	var bar: Rect2 = Rect2(rect.position - Vector2(0, 9), Vector2(rect.size.x, 4))
	draw_rect(bar, SHADOW)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * building.get_stage_progress(), 4)), HIGHLIGHT)


func _count_used_logs(building: Building) -> int:
	return building.definition.get_logs_through_stage(building.stage - 1)


func _draw_roof(rect: Rect2, color: Color) -> void:
	var middle: float = rect.get_center().y
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, rect.size.y / 2.0)), color.lightened(0.1))
	draw_rect(Rect2(rect.position.x, middle, rect.size.x, rect.size.y / 2.0), color.darkened(0.12))
	draw_line(Vector2(rect.position.x, middle), Vector2(rect.end.x, middle), color.darkened(0.35), 2.0)


func _draw_villager(villager: Villager) -> void:
	var point: Vector2 = _get_villager_point(villager)
	draw_circle(point + Vector2(1.5, 3), 6.0, SHADOW)
	draw_circle(point, 6.0, JOB_COLORS[villager.job])
	draw_circle(point - Vector2(0, 4), 3.8, SKIN)
	for index: int in villager.carried.size():
		_draw_log(point + Vector2(0, 2 + index * 4))
	if not villager.is_moving() and villager.task != null and villager.task.ticks_worked > 0:
		if villager.task.kind != VillagerTask.Kind.REST:
			_draw_tool(point)
	elif not villager.is_moving() and villager.task != null:
		if villager.task.kind == VillagerTask.Kind.BUILD and villager.task.step > 0:
			_draw_tool(point)


## A tool that swings with simulation time, so it freezes when the game is paused.
func _draw_tool(point: Vector2) -> void:
	var angle: float = sin((_sim.tick + _tick_fraction) * 0.9) * 0.8 - 0.6
	var tip: Vector2 = point + Vector2.from_angle(angle) * 13.0
	draw_line(point + Vector2(3, 0), tip, WOOD.darkened(0.3), 2.0)
	draw_circle(tip, 2.5, Color.LIGHT_SLATE_GRAY)


func _draw_selection() -> void:
	if selected is Villager:
		var villager: Villager = selected
		draw_arc(_get_villager_point(villager), 11.0, 0.0, TAU, 32, HIGHLIGHT, 2.0)
	elif selected is Building:
		var building: Building = selected
		var rect: Rect2 = Rect2(building.get_rect())
		draw_rect(Rect2(rect.position * CELL_SIZE, rect.size * CELL_SIZE).grow(3.0), HIGHLIGHT, false, 2.0)
	elif selected is ForestTree:
		var tree: ForestTree = selected
		draw_arc(get_cell_center(Vector2(tree.cell)), 14.0, 0.0, TAU, 32, HIGHLIGHT, 2.0)


func _get_villager_point(villager: Villager) -> Vector2:
	return get_cell_center(villager.get_position(_tick_fraction))
