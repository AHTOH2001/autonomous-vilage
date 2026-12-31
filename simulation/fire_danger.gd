class_name FireDanger
extends RefCounted
## Fire starts from lightning, a forge, a worn hearth or dry woods. It spreads through
## whatever is dry enough to burn, and dies in the rain.

const TREE_TICKS: int = 150
const CROP_TICKS: int = 80
const BUILDING_TICKS: int = 900
const STORE_TICKS: int = 350
## How fast a burning building loses its condition, per update.
const BUILDING_DAMAGE: float = 0.025
const SPREAD_CHANCE: float = 0.17
const SPARK_CHANCE: float = 0.12
const WILDFIRE_CHANCE: float = 0.18
const FORGE_CHANCE: float = 0.0008
const HEARTH_CHANCE: float = 0.00002
const BURN: float = 0.03
const FIGHT_TICKS: int = 35
## How much one spell of fighting takes out of a burning building.
const FIGHT_EFFECT: int = 260
## People only fight fires that threaten something of theirs.
const THREAT_DISTANCE: float = 4.0

var flames: Dictionary[Vector2i, Flame] = {}
var burnt_trees: int = 0


func start_season(sim: Simulation) -> void:
	var season: Calendar.Season = Calendar.get_season(sim.tick)
	if season != Calendar.Season.SUMMER and season != Calendar.Season.AUTUMN:
		return
	if sim.trees.is_empty() or sim.rng.randf() >= WILDFIRE_CHANCE:
		return
	var cells: Array[Vector2i] = sim.trees.keys()
	var cell: Vector2i = cells[sim.rng.randi_range(0, cells.size() - 1)]
	# Only woods that are really dry catch fire by themselves.
	if get_dryness(sim, cell) > 0.7 and ignite(sim, cell):
		sim.dangers.report(sim, "fire", "The dry woods catch fire.", cell)


func update(sim: Simulation) -> void:
	_start_in_buildings(sim)
	for flame: Flame in flames.values():
		_burn(sim, flame)


## From 0 for soaked to 1 for tinder.
func get_dryness(sim: Simulation, cell: Vector2i) -> float:
	if Calendar.get_season(sim.tick) == Calendar.Season.WINTER or sim.dangers.storm.is_raining(sim):
		return 0.0
	return clampf((1.2 - sim.get_wetness(cell)) / 3.0, 0.0, 1.0)


## Sets whatever stands on a cell alight. Returns false if nothing there can burn.
func ignite(sim: Simulation, cell: Vector2i) -> bool:
	if flames.has(cell):
		return false
	for building: Building in sim.buildings:
		if building.get_rect().has_point(cell):
			if not building.is_complete() or flames.has(building.origin):
				return false
			var ticks: int = STORE_TICKS if building == sim.storehouse else BUILDING_TICKS
			flames[building.origin] = Flame.new(building.origin, ticks, building)
			return true
	var tree: ForestTree = sim.trees.get(cell)
	if tree != null and tree.felled_tick < 0:
		flames[cell] = Flame.new(cell, TREE_TICKS)
		return true
	var plot: CropPlot = sim.get_plot_at(cell)
	if plot != null and plot.stage != CropPlot.Stage.BARE and plot.growth > 0.5:
		flames[cell] = Flame.new(cell, CROP_TICKS)
		return true
	return false


func fight(sim: Simulation, villager: Villager) -> void:
	var flame: Flame = villager.task.flame
	if villager.task.step == 0:
		if flame.building != null:
			VillagerBody.go_to(sim, villager, WoodWork.get_work_spot(flame.building, villager.id))
		else:
			VillagerBody.go_to(sim, villager, flame.cell, true)
	elif flames.get(flame.cell) != flame:
		VillagerBody.finish(villager)
	elif VillagerBody.work(sim, villager, FIGHT_TICKS):
		flame.ticks_left -= FIGHT_EFFECT
		if flame.ticks_left <= 0:
			_put_out(sim, flame)
		VillagerBody.finish(villager)


func add_options(sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	var nearest: Flame = null
	var nearest_distance: float = 30.0
	for flame: Flame in flames.values():
		if not flame.is_free() or not _is_threat(sim, flame):
			continue
		var distance: float = Vector2(villager.cell).distance_to(Vector2(flame.cell))
		# A burning building matters more than a burning tree beside it.
		if flame.building != null:
			distance -= 8.0
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = flame
	if nearest == null:
		return
	var what: String = "fire"
	if nearest.building != null:
		what = "burning %s" % nearest.building.definition.display_name.to_lower()
	var option: VillagerTask = VillagerTask.new(
			VillagerTask.Kind.FIGHT_FIRE, 2.2, "Fight the %s" % what,
			"The fire threatens the village.")
	option.flame = nearest
	if nearest.building == null:
		option.claims.append(nearest)
	options.append(option)


func raise_alarm(sim: Simulation) -> void:
	for flame: Flame in flames.values():
		if flame.building != null or _is_threat(sim, flame):
			Dangers.call_for_help(sim, flame.cell, 6, 25.0)
			return


func _start_in_buildings(sim: Simulation) -> void:
	for building: Building in sim.buildings:
		if not building.is_complete():
			continue
		var chance: float = 0.0
		var cause: String = ""
		if building.definition == VillageCouncil.SMITHY and not building.workbench.is_free():
			chance = FORGE_CHANCE * get_dryness(sim, building.origin)
			cause = "Sparks from the forge set the smithy on fire."
		elif building.definition.residents > 0 and not sim.is_empty_home(building):
			# The worse the state of a house, the more dangerous its hearth.
			chance = HEARTH_CHANCE * (1.0 + 4.0 * (1.0 - building.condition))
			cause = "A hearth sets a house on fire."
		if chance > 0.0 and sim.rng.randf() < chance and ignite(sim, building.origin):
			sim.dangers.report(sim, "fire", cause, building.origin)


func _burn(sim: Simulation, flame: Flame) -> void:
	flame.ticks_left -= Dangers.INTERVAL
	if get_dryness(sim, flame.cell) <= 0.0 and _is_rained_on(sim, flame.cell):
		flame.ticks_left -= Dangers.INTERVAL * 8
	if flame.building != null:
		if not _burn_building(sim, flame):
			return
	_hurt_people(sim, flame)
	if flame.ticks_left <= 0:
		_put_out(sim, flame)
	else:
		_spread(sim, flame)


## Returns false when the building is gone.
func _burn_building(sim: Simulation, flame: Flame) -> bool:
	var building: Building = flame.building
	if not building.is_complete():
		flames.erase(flame.cell)
		return false
	if building == sim.storehouse:
		sim.lose_stock(1, 0.08)
		building.condition = maxf(building.condition - BUILDING_DAMAGE, 0.1)
		return true
	building.condition -= BUILDING_DAMAGE
	if building.condition > 0.0:
		return true
	flames.erase(flame.cell)
	sim.collapse(building, "The %s burns down." % building.definition.display_name.to_lower())
	Faith.blame(sim, "fire")
	return false


func _put_out(sim: Simulation, flame: Flame) -> void:
	flames.erase(flame.cell)
	if flame.building != null:
		return
	# A fire that was fought in time leaves the tree or the grain standing.
	if flame.ticks_left <= -FIGHT_EFFECT / 4 or _is_rained_on(sim, flame.cell):
		return
	var tree: ForestTree = sim.trees.get(flame.cell)
	if tree != null and tree.felled_tick < 0:
		sim.trees.erase(flame.cell)
		burnt_trees += 1
	var plot: CropPlot = sim.get_plot_at(flame.cell)
	if plot != null and plot.stage != CropPlot.Stage.BARE:
		plot.clear()
		sim.plots_lost += 1


func _spread(sim: Simulation, flame: Flame) -> void:
	var dryness: float = get_dryness(sim, flame.cell)
	if flame.building != null:
		dryness = maxf(dryness, 0.15)
	if sim.rng.randf() >= SPREAD_CHANCE * dryness:
		return
	var from: Rect2i = Rect2i(flame.cell, Vector2i.ONE)
	if flame.building != null:
		from = flame.building.get_rect()
	var around: Rect2i = from.grow(3 if sim.rng.randf() < SPARK_CHANCE else 1)
	ignite(sim, Vector2i(
			sim.rng.randi_range(around.position.x, around.end.x - 1),
			sim.rng.randi_range(around.position.y, around.end.y - 1)))


func _hurt_people(sim: Simulation, flame: Flame) -> void:
	for villager: Villager in sim.villagers:
		if villager.cell == flame.cell:
			villager.hurt(BURN, "fire")


func _is_threat(sim: Simulation, flame: Flame) -> bool:
	if flame.building != null:
		return true
	for building: Building in sim.buildings:
		if not building.is_ruin and Vector2(building.origin).distance_to(Vector2(flame.cell)) <= THREAT_DISTANCE + 1.0:
			return true
	return sim.is_near_field(flame.cell, 2)


static func _is_rained_on(sim: Simulation, cell: Vector2i) -> bool:
	return sim.dangers.storm.is_raining(sim) or sim.spirit.is_raining_on(cell, sim.tick)
