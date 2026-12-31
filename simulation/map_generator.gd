class_name MapGenerator
extends RefCounted
## Creates random land with a clearing where a camp can start.

const MAX_ATTEMPTS: int = 50
const CLEARING_RADIUS: int = 5
const MIN_LAND_SHARE: float = 0.55
const WATER_LEVEL: float = -0.28
const BUSHES: int = 26
const ORE_CHANCE: float = 0.4
## Rock starts this far from the camp, so mining always means a walk.
const ROCK_DISTANCE: float = 9.0


## Fills in the simulation's grid and trees, and returns the camp's position.
static func generate(sim: Simulation, map_size: Vector2i) -> Vector2i:
	for attempt: int in MAX_ATTEMPTS:
		var grid: WorldGrid = _create_land(sim.rng, map_size)
		var camp: Vector2i = _find_clearing(sim.rng, grid)
		if camp == Vector2i(-1, -1):
			continue
		if grid.mark_reachable_from(camp) < map_size.x * map_size.y * MIN_LAND_SHARE:
			continue
		sim.grid = grid
		_plant_forest(sim, camp)
		_place_rocks(sim, camp)
		_scatter_bushes(sim, camp)
		return camp
	push_error("No usable map found for seed %d" % sim.run_seed)
	sim.grid = WorldGrid.new(map_size)
	sim.grid.mark_reachable_from(map_size / 2)
	_plant_forest(sim, map_size / 2)
	return map_size / 2


static func _create_land(rng: RandomNumberGenerator, map_size: Vector2i) -> WorldGrid:
	var grid: WorldGrid = WorldGrid.new(map_size)
	var height: FastNoiseLite = _create_noise(rng, 0.045)
	for y: int in map_size.y:
		for x: int in map_size.x:
			if height.get_noise_2d(x, y) < WATER_LEVEL:
				grid.set_water(Vector2i(x, y))
	return grid


static func _find_clearing(rng: RandomNumberGenerator, grid: WorldGrid) -> Vector2i:
	for attempt: int in 40:
		var cell: Vector2i = Vector2i(
				rng.randi_range(grid.size.x / 4, grid.size.x * 3 / 4),
				rng.randi_range(grid.size.y / 4, grid.size.y * 3 / 4))
		if _is_dry_around(grid, cell):
			return cell
	return Vector2i(-1, -1)


static func _is_dry_around(grid: WorldGrid, center: Vector2i) -> bool:
	for y: int in range(-CLEARING_RADIUS, CLEARING_RADIUS + 1):
		for x: int in range(-CLEARING_RADIUS, CLEARING_RADIUS + 1):
			if not grid.is_walkable(center + Vector2i(x, y)):
				return false
	return true


static func _plant_forest(sim: Simulation, camp: Vector2i) -> void:
	var density: FastNoiseLite = _create_noise(sim.rng, 0.07)
	for y: int in sim.grid.size.y:
		for x: int in sim.grid.size.x:
			var cell: Vector2i = Vector2i(x, y)
			if sim.grid.is_water(cell):
				continue
			if Vector2(cell).distance_to(Vector2(camp)) < CLEARING_RADIUS:
				continue
			var chance: float = 0.55 if density.get_noise_2d(x, y) > 0.08 else 0.03
			if sim.rng.randf() < chance:
				var age: int = sim.rng.randi_range(0, int(ForestTree.MATURE_AGE * 2.0))
				sim.add_tree(cell, sim.tick - age)


## Rock lies in a few outcrops. Some hold ore, so not every village can make tools easily.
static func _place_rocks(sim: Simulation, camp: Vector2i) -> void:
	for outcrop: int in sim.rng.randi_range(3, 6):
		var kind: Item.Kind = Item.Kind.ORE if sim.rng.randf() < ORE_CHANCE else Item.Kind.STONE
		var cell: Vector2i = Vector2i(
				sim.rng.randi_range(2, sim.grid.size.x - 3), sim.rng.randi_range(2, sim.grid.size.y - 3))
		var taken: Dictionary[Vector2i, bool] = {}
		for index: int in sim.rng.randi_range(5, 10):
			var is_far: bool = Vector2(cell).distance_to(Vector2(camp)) >= ROCK_DISTANCE
			if is_far and sim.grid.is_reachable(cell) and not taken.has(cell) and not _has_rock(sim, cell):
				taken[cell] = true
				sim.trees.erase(cell)
				sim.add_rock(cell, kind)
			cell += Vector2i(sim.rng.randi_range(-1, 1), sim.rng.randi_range(-1, 1))


static func _has_rock(sim: Simulation, cell: Vector2i) -> bool:
	return sim.rocks.any(func(rock: Rock) -> bool: return rock.cell == cell)


## Berry bushes stand in small groups, so some camps have food close by and others do not.
static func _scatter_bushes(sim: Simulation, camp: Vector2i) -> void:
	var taken: Dictionary[Vector2i, bool] = {}
	for attempt: int in 400:
		if taken.size() >= BUSHES:
			return
		var center: Vector2i = Vector2i(
				sim.rng.randi_range(0, sim.grid.size.x - 1), sim.rng.randi_range(0, sim.grid.size.y - 1))
		for index: int in sim.rng.randi_range(2, 6):
			var cell: Vector2i = center + Vector2i(
					sim.rng.randi_range(-2, 2), sim.rng.randi_range(-2, 2))
			if not sim.grid.is_reachable(cell) or sim.trees.has(cell) or taken.has(cell) or _has_rock(sim, cell):
				continue
			if Vector2(cell).distance_to(Vector2(camp)) >= CLEARING_RADIUS:
				taken[cell] = true
				sim.add_bush(cell)


static func _create_noise(rng: RandomNumberGenerator, frequency: float) -> FastNoiseLite:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = rng.randi_range(0, 1_000_000)
	noise.frequency = frequency
	return noise
