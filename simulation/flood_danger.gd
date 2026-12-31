class_name FloodDanger
extends RefCounted
## Lakes rise in very wet years, after the snow melts, or when it rains on them for long.
## The water ruins what stands low, and leaves rich mud behind.

const REACH: int = 4
const WET_YEAR_CHANCE: float = 0.45
const THAW_CHANCE: float = 0.08
const RISE_PER_UPDATE: float = 0.12
const HIGH_WATER_TICKS: int = 220
const BUILDING_DAMAGE: float = 0.018
## Water under the player's rain that is enough to make a lake rise.
const LAKE_CELLS: int = 12
const MUD_HARVESTS: int = 2

## How high the water stands above normal, in cells of shore.
var level: float = 0.0
var peak: float = 0.0
var high_until: int = -1
## Cells that were flooded once. The village remembers them.
var marks: Dictionary[Vector2i, bool] = {}
var last_flood_tick: int = -100000
var _start_tick: int = -1
var _shore: Dictionary[Vector2i, int] = {}


func is_flooding() -> bool:
	return level > 0.0


func is_flooded(cell: Vector2i) -> bool:
	return level > 0.0 and _shore.get(cell, 100) <= level


func get_flooded_cells() -> Array[Vector2i]:
	return _shore.keys().filter(func(cell: Vector2i) -> bool: return is_flooded(cell))


func start_season(sim: Simulation) -> void:
	if _start_tick >= sim.tick or is_flooding():
		return
	var season: Calendar.Season = Calendar.get_season(sim.tick)
	var chance: float = 0.0
	if sim.moisture > 2.0 and season != Calendar.Season.WINTER:
		chance = WET_YEAR_CHANCE if season == Calendar.Season.SPRING else WET_YEAR_CHANCE / 2.0
	elif season == Calendar.Season.SPRING and sim.moisture > -1.0 and sim.tick > 0:
		chance = THAW_CHANCE
	if sim.rng.randf() < chance:
		_start_tick = sim.tick + sim.rng.randi_range(100, 600)
		peak = sim.rng.randf_range(1.2, REACH + 0.5)


func rise(sim: Simulation, height: float, text: String) -> void:
	_measure_shore(sim)
	if _shore.is_empty():
		return
	peak = height
	level = 0.1
	high_until = sim.tick + HIGH_WATER_TICKS
	last_flood_tick = sim.tick
	sim.dangers.report(sim, "flood", text, _get_nearest_shore(sim))


func update(sim: Simulation) -> void:
	if not is_flooding():
		if sim.tick >= _start_tick and _start_tick > 0:
			_start_tick = -1
			rise(sim, peak, "The lakes overflow after so much rain." if sim.moisture > 2.0
					else "Melting snow makes the lakes overflow.")
		else:
			_check_rain_on_lakes(sim)
		return
	level += RISE_PER_UPDATE if sim.tick < high_until else -RISE_PER_UPDATE
	level = minf(level, peak)
	for villager: Villager in sim.villagers:
		villager.is_wading = is_flooded(villager.cell)
	if level <= 0.0:
		level = 0.0
		Faith.blame(sim, "flood")
		return
	last_flood_tick = sim.tick
	_ruin(sim)


## Rain from the player can make a lake rise in a year that is damp already.
func _check_rain_on_lakes(sim: Simulation) -> void:
	if sim.moisture < 1.0:
		return
	for use: PowerUse in sim.spirit.get_active(sim.tick):
		if use.definition.kind != PowerDefinition.Kind.RAIN or use.start_tick <= last_flood_tick:
			continue
		var wet: int = 0
		for cell: Vector2i in Spirit.get_cells(sim, use):
			wet += 1 if sim.grid.is_water(cell) else 0
		if wet >= LAKE_CELLS:
			rise(sim, 2.0 + sim.rng.randf() * 1.5, "Heavy rain on the lake makes it overflow.")
			return


func _ruin(sim: Simulation) -> void:
	for cell: Vector2i in get_flooded_cells():
		marks[cell] = true
		if sim.grid.is_reachable(cell):
			sim.rich_soil[cell] = MUD_HARVESTS
	for field: Field in sim.fields:
		for plot: CropPlot in field.plots:
			if plot.stage != CropPlot.Stage.BARE and is_flooded(plot.cell):
				plot.clear()
				sim.plots_lost += 1
	for item: Item in sim.items.duplicate():
		if item.place == Item.Place.GROUND and item.is_free() and is_flooded(item.cell):
			sim.use_up(item)
	for building: Building in sim.buildings:
		if building.is_complete() and is_flooded(building.get_door_cell()):
			building.condition = maxf(building.condition - BUILDING_DAMAGE, 0.0)


## Measures once how far each cell near the water is from it.
func _measure_shore(sim: Simulation) -> void:
	if not _shore.is_empty():
		return
	var edge: Array[Vector2i] = []
	for y: int in sim.grid.size.y:
		for x: int in sim.grid.size.x:
			if sim.grid.is_water(Vector2i(x, y)):
				edge.append(Vector2i(x, y))
	for distance: int in range(1, REACH + 1):
		var next_edge: Array[Vector2i] = []
		for cell: Vector2i in edge:
			for offset: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var next: Vector2i = cell + offset
				if sim.grid.contains(next) and not sim.grid.is_water(next) and not _shore.has(next):
					_shore[next] = distance
					next_edge.append(next)
		edge = next_edge


func _get_nearest_shore(sim: Simulation) -> Vector2i:
	var nearest: Vector2i = sim.storehouse.origin
	var nearest_distance: float = INF
	for cell: Vector2i in _shore:
		var distance: float = Vector2(cell).distance_squared_to(Vector2(sim.storehouse.origin))
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = cell
	return nearest
