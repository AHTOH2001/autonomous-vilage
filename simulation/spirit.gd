class_name Spirit
extends RefCounted
## The player in the world. It can change the land but never tells anyone what to do.

const POWERS: Array[PowerDefinition] = [
	preload("res://data/powers/rain.tres"),
	preload("res://data/powers/rich_soil.tres"),
	preload("res://data/powers/forest.tres"),
	preload("res://data/powers/drought.tres"),
	preload("res://data/powers/blight.tres"),
]
const MAX_STRENGTH: float = 100.0
const STARTING_STRENGTH: float = 60.0
const RECOVERY_PER_TICK: float = 45.0 / Calendar.TICKS_PER_YEAR
const STRENGTH_PER_PRAYER: float = 2.0
## How far rain and drought shift the water in the soil, and how fast.
const RAIN_WATER: float = 1.5
const DROUGHT_WATER: float = -3.0
const SOAKING_TICKS: float = 150.0
## Harvests that come out better after the soil was enriched.
const RICH_HARVESTS: int = 3
const FOREST_TREES: int = 14

var strength: float = STARTING_STRENGTH
## Every use so far, oldest first. With the seed, this is enough to replay a run.
var uses: Array[PowerUse] = []


func recover() -> void:
	strength = minf(strength + RECOVERY_PER_TICK, MAX_STRENGTH)


func receive_prayer() -> void:
	strength = minf(strength + STRENGTH_PER_PRAYER, MAX_STRENGTH)


func get_active(tick: int) -> Array[PowerUse]:
	var active: Array[PowerUse] = []
	for use: PowerUse in uses:
		if use.is_active(tick):
			active.append(use)
	return active


## Why a power cannot be used now, or an empty text if it can.
func get_obstacle(power: PowerDefinition, tick: int) -> String:
	if strength < power.cost:
		return "You need %d strength." % roundi(power.cost)
	if not power.works_in_winter and Calendar.get_season(tick) == Calendar.Season.WINTER:
		return "The land sleeps in winter."
	return ""


## Returns false if nothing happened.
func use_power(sim: Simulation, power: PowerDefinition, cell: Vector2i) -> bool:
	if not sim.grid.contains(cell) or not get_obstacle(power, sim.tick).is_empty():
		return false
	strength -= power.cost
	var use: PowerUse = PowerUse.new(power, cell, sim.tick)
	uses.append(use)
	# People judge what it does to them, so weigh it up before the land changes.
	var benefit: float = _get_benefit(sim, use)
	match power.kind:
		PowerDefinition.Kind.RAIN:
			for bush: BerryBush in sim.bushes:
				if use.covers(bush.cell):
					bush.ready_tick -= Calendar.TICKS_PER_SEASON
		PowerDefinition.Kind.RICH_SOIL:
			_enrich(sim, use)
		PowerDefinition.Kind.FOREST:
			_seed_forest(sim, use)
		PowerDefinition.Kind.DROUGHT:
			for bush: BerryBush in sim.bushes:
				if use.covers(bush.cell):
					bush.ready_tick = maxi(bush.ready_tick, use.end_tick)
		PowerDefinition.Kind.BLIGHT:
			_blight(sim, use)
	Faith.witness(sim, use, benefit)
	return true


func is_raining_on(cell: Vector2i, tick: int) -> bool:
	for use: PowerUse in get_active(tick):
		if use.definition.kind == PowerDefinition.Kind.RAIN and use.covers(cell):
			return true
	return false


## Rain and drought act on the fields for as long as they last.
func act_on_fields(sim: Simulation) -> void:
	var active: Array[PowerUse] = get_active(sim.tick)
	for field: Field in sim.fields:
		for plot: CropPlot in field.plots:
			var wanted: float = 0.0
			var is_touched: bool = false
			for use: PowerUse in active:
				if not use.covers(plot.cell):
					continue
				if use.definition.kind == PowerDefinition.Kind.RAIN:
					wanted += RAIN_WATER
					is_touched = true
				elif use.definition.kind == PowerDefinition.Kind.DROUGHT:
					wanted += DROUGHT_WATER
					is_touched = true
			if is_touched:
				plot.water = move_toward(plot.water, wanted, absf(wanted) / SOAKING_TICKS)
			else:
				plot.dry_out()


## From about -0.7 for a disaster to 0.6 for a blessing.
func _get_benefit(sim: Simulation, use: PowerUse) -> float:
	var crops: int = 0
	var plots: int = 0
	for field: Field in sim.fields:
		for plot: CropPlot in field.plots:
			if use.covers(plot.cell):
				plots += 1
				crops += 1 if plot.stage != CropPlot.Stage.BARE else 0
	match use.definition.kind:
		PowerDefinition.Kind.RAIN:
			if crops == 0:
				return 0.03
			return clampf(_get_extra_meals(sim, RAIN_WATER) * 0.35, -0.5, 0.6)
		PowerDefinition.Kind.DROUGHT:
			if crops == 0:
				return -0.08
			return clampf(_get_extra_meals(sim, DROUGHT_WATER) * 0.35, -0.6, 0.5)
		PowerDefinition.Kind.RICH_SOIL:
			return 0.4 if plots > 0 else 0.1
		PowerDefinition.Kind.FOREST:
			return 0.3 if sim.count_mature_trees_near_store() < 12 else 0.08
	return -0.15 - minf(crops * 0.05, 0.55)


static func _get_extra_meals(sim: Simulation, water: float) -> float:
	return CropPlot.get_meals(sim.moisture + water) - CropPlot.get_meals(sim.moisture)


static func _enrich(sim: Simulation, use: PowerUse) -> void:
	for cell: Vector2i in get_cells(sim, use):
		if sim.grid.is_reachable(cell):
			sim.rich_soil[cell] = RICH_HARVESTS


static func _seed_forest(sim: Simulation, use: PowerUse) -> void:
	var free: Array[Vector2i] = []
	for cell: Vector2i in get_cells(sim, use):
		if sim.can_tree_grow(cell):
			free.append(cell)
	for index: int in mini(FOREST_TREES, free.size()):
		var cell: Vector2i = free.pop_at(sim.rng.randi_range(0, free.size() - 1))
		sim.add_tree(cell, sim.tick - roundi(sim.rng.randf() * ForestTree.YOUNG_AGE))


static func _blight(sim: Simulation, use: PowerUse) -> void:
	for field: Field in sim.fields:
		for plot: CropPlot in field.plots:
			if use.covers(plot.cell) and plot.stage != CropPlot.Stage.BARE:
				plot.clear()
				sim.plots_lost += 1
	for bush: BerryBush in sim.bushes:
		if use.covers(bush.cell):
			bush.ready_tick = maxi(bush.ready_tick, sim.tick + BerryBush.RECOVERY_TICKS)
	for cell: Vector2i in get_cells(sim, use):
		sim.rich_soil.erase(cell)


static func get_cells(sim: Simulation, use: PowerUse) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var reach: int = ceili(use.definition.radius)
	for y: int in range(-reach, reach + 1):
		for x: int in range(-reach, reach + 1):
			var cell: Vector2i = use.cell + Vector2i(x, y)
			if use.covers(cell) and sim.grid.contains(cell):
				cells.append(cell)
	return cells
