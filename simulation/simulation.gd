class_name Simulation
extends RefCounted
## The whole world and its clock. It has no graphics: the view only reads from it.

signal event_logged(text: String)

const TICKS_PER_SECOND: int = 10
const TICKS_PER_DAY: int = 600
const MAP_SIZE: Vector2i = Vector2i(64, 44)
const LOGS_PER_TREE: int = 3
const PLAN_INTERVAL: int = 20
## Chance each tick that one random tree tries to seed a neighbour.
const SEEDING_CHANCE: float = 0.02
const STOREHOUSE: BuildingDefinition = preload("res://data/buildings/storehouse.tres")
const STARTING_JOBS: Array[Villager.Job] = [
	Villager.Job.WOODCUTTER, Villager.Job.WOODCUTTER,
	Villager.Job.BUILDER, Villager.Job.BUILDER,
	Villager.Job.CARRIER, Villager.Job.CARRIER,
]
const NAMES: Array[String] = [
	"Ada", "Bram", "Cerys", "Dov", "Edda", "Finn", "Greta", "Hale", "Ines", "Joren",
	"Kaya", "Leif", "Mira", "Nils", "Oona", "Pavel", "Runa", "Sten", "Tilda", "Vera",
]

var run_seed: int
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var tick: int = 0
var grid: WorldGrid
## Trees and stumps, by the cell they stand on.
var trees: Dictionary[Vector2i, ForestTree] = {}
var logs: Array[TimberLog] = []
var buildings: Array[Building] = []
var villagers: Array[Villager] = []
var storehouse: Building
var felled_tree_ids: Dictionary[int, bool] = {}
var village_goal: String = ""
var village_reason: String = ""
var history: Array[String] = []
var _next_id: int = 0


func _init(seed_number: int) -> void:
	run_seed = seed_number
	rng.seed = seed_number
	var camp: Vector2i = MapGenerator.generate(self, MAP_SIZE)
	storehouse = Building.new(_take_id(), STOREHOUSE, camp - STOREHOUSE.size / 2)
	storehouse.stage = STOREHOUSE.get_stage_count()
	buildings.append(storehouse)
	grid.block(storehouse.get_rect())
	_add_villagers()
	_log_event("Six people set up camp.")


func step() -> void:
	if tick % PLAN_INTERVAL == 0:
		VillagePlanner.update(self)
	for villager: Villager in villagers:
		VillagerBody.act(self, villager)
	_spread_forest()
	tick += 1


func get_day() -> int:
	return tick / TICKS_PER_DAY + 1


func add_tree(cell: Vector2i, planted_tick: int) -> ForestTree:
	var tree: ForestTree = ForestTree.new(
			_take_id(), cell, planted_tick, rng.randf_range(0.8, 1.25))
	trees[cell] = tree
	return tree


func fell_tree(tree: ForestTree) -> void:
	tree.felled_tick = tick
	felled_tree_ids[tree.id] = true
	for index: int in LOGS_PER_TREE:
		logs.append(TimberLog.new(_take_id(), tree.id, tree.cell))


func replant(stump: ForestTree) -> void:
	add_tree(stump.cell, tick).planted_by_villager = true


func place_building(definition: BuildingDefinition, origin: Vector2i) -> void:
	var building: Building = Building.new(_take_id(), definition, origin)
	buildings.append(building)
	grid.block(building.get_rect())
	_log_event("The village marks out a %s." % definition.display_name.to_lower())


func finish_stage(building: Building) -> void:
	if building.is_complete():
		_log_event("The %s is finished." % building.definition.display_name.to_lower())


## Finished buildings of one kind.
func count_buildings(definition_id: StringName) -> int:
	var count: int = 0
	for building: Building in buildings:
		if building.is_complete() and building.definition.id == definition_id:
			count += 1
	return count


func count_stumps() -> int:
	var count: int = 0
	for tree: ForestTree in trees.values():
		if tree.felled_tick >= 0:
			count += 1
	return count


func count_logs(place: TimberLog.Place) -> int:
	var count: int = 0
	for timber: TimberLog in logs:
		if timber.place == place:
			count += 1
	return count


## Logs the village would like to have: unfinished buildings plus a reserve.
func get_log_demand(reserve: int) -> int:
	var demand: int = reserve
	for building: Building in buildings:
		demand += building.get_remaining_logs()
	return demand


## Loose logs plus those from trees that are being felled right now.
func get_log_supply() -> int:
	var supply: int = logs.size() - count_logs(TimberLog.Place.IN_BUILDING)
	for villager: Villager in villagers:
		if villager.task != null and villager.task.kind == VillagerTask.Kind.FELL_TREE:
			supply += LOGS_PER_TREE
	return supply


## A site needs clear ground and a free border, so that no way is ever cut off.
func is_site_free(rect: Rect2i) -> bool:
	var border: Rect2i = rect.grow(1)
	for y: int in range(border.position.y, border.end.y):
		for x: int in range(border.position.x, border.end.x):
			var cell: Vector2i = Vector2i(x, y)
			if not grid.is_walkable(cell) or not grid.is_reachable(cell):
				return false
			if rect.has_point(cell) and trees.has(cell):
				return false
	for timber: TimberLog in logs:
		if timber.place == TimberLog.Place.GROUND and rect.has_point(timber.cell):
			return false
	for villager: Villager in villagers:
		# Nobody may be walled in, including someone about to step onto the site.
		if rect.has_point(villager.cell):
			return false
		if villager.is_moving() and rect.has_point(villager.path[0]):
			return false
	return true


## A number that is the same only when two worlds are the same.
func get_fingerprint() -> int:
	var parts: Array = [tick, rng.state]
	for villager: Villager in villagers:
		parts.append_array([villager.name, villager.cell, villager.carried.size()])
	for tree: ForestTree in trees.values():
		parts.append_array([tree.id, tree.cell, tree.planted_tick, tree.felled_tick])
	for building: Building in buildings:
		parts.append_array([building.origin, building.stage, building.work_done])
	for timber: TimberLog in logs:
		parts.append_array([timber.tree_id, timber.place, timber.cell])
	return parts.hash()


func _add_villagers() -> void:
	var free_names: Array[String] = NAMES.duplicate()
	for index: int in STARTING_JOBS.size():
		var pick: int = rng.randi_range(0, free_names.size() - 1)
		var cell: Vector2i = storehouse.get_door_cell() + Vector2i(index % 3 - 1, index / 3)
		villagers.append(Villager.new(index, free_names.pop_at(pick), STARTING_JOBS[index], cell))


func _spread_forest() -> void:
	if trees.is_empty() or rng.randf() >= SEEDING_CHANCE:
		return
	var parent: ForestTree = trees.values()[rng.randi_range(0, trees.size() - 1)]
	var cell: Vector2i = parent.cell + Vector2i(rng.randi_range(-2, 2), rng.randi_range(-2, 2))
	if parent.get_stage(tick) != ForestTree.Stage.MATURE or trees.has(cell):
		return
	if not grid.is_walkable(cell):
		return
	for building: Building in buildings:
		if building.get_rect().grow(2).has_point(cell):
			return
	add_tree(cell, tick)


func _log_event(text: String) -> void:
	var line: String = "Day %d: %s" % [get_day(), text]
	history.append(line)
	event_logged.emit(line)


func _take_id() -> int:
	_next_id += 1
	return _next_id
