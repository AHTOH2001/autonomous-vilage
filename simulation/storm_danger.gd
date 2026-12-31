class_name StormDanger
extends RefCounted
## Storms are common in wet years and in autumn. Dry storms bring lightning without rain.

const CHANCE: Dictionary[Calendar.Season, float] = {
	Calendar.Season.SPRING: 0.06,
	Calendar.Season.SUMMER: 0.08,
	Calendar.Season.AUTUMN: 0.13,
	Calendar.Season.WINTER: 0.05,
}
const WET_YEAR_FACTOR: float = 1.8
const BUILDING_DAMAGE: float = 0.006
const TREE_CHANCE: float = 0.22
const LIGHTNING_CHANCE: float = 0.12

var start_tick: int = -1
var end_tick: int = -1
var strength: float = 1.0
var last_strike: Vector2i
## One storm starts at most one fire.
var has_started_fire: bool = false
var last_strike_tick: int = -1000


func is_blowing(tick: int) -> bool:
	return tick >= start_tick and tick < end_tick


func is_raining(sim: Simulation) -> bool:
	return is_blowing(sim.tick) and sim.moisture > -1.0


func start_season(sim: Simulation) -> void:
	var chance: float = CHANCE[Calendar.get_season(sim.tick)]
	if sim.moisture > 2.0:
		chance *= WET_YEAR_FACTOR
	if sim.rng.randf() < chance:
		start(sim, sim.tick + sim.rng.randi_range(50, 600))


func start(sim: Simulation, from_tick: int) -> void:
	start_tick = from_tick
	end_tick = start_tick + sim.rng.randi_range(150, 260)
	has_started_fire = false
	strength = sim.rng.randf_range(0.6, 1.6)


func update(sim: Simulation) -> void:
	if not is_blowing(sim.tick):
		return
	if sim.tick - start_tick < Dangers.INTERVAL:
		sim.dangers.report(sim, "storm", "A storm sweeps over the land." if is_raining(sim)
				else "A dry storm brings lightning but no rain.", sim.storehouse.origin)
	for building: Building in sim.buildings:
		if building.is_complete():
			# Buildings that were not looked after suffer most.
			building.condition -= BUILDING_DAMAGE * strength * (1.5 - building.condition)
			building.condition = maxf(building.condition, 0.0)
	if sim.rng.randf() < TREE_CHANCE * strength:
		_blow_down_tree(sim)
	if sim.rng.randf() < LIGHTNING_CHANCE:
		_strike(sim)


## The wood is not lost: the logs lie there for whoever fetches them.
func _blow_down_tree(sim: Simulation) -> void:
	var tree: ForestTree = _pick_tree(sim)
	if tree != null and tree.is_free() and tree.get_stage(sim.tick) == ForestTree.Stage.MATURE:
		sim.fell_tree(tree)


func _strike(sim: Simulation) -> void:
	var tree: ForestTree = _pick_tree(sim)
	if tree == null:
		return
	last_strike = tree.cell
	last_strike_tick = sim.tick
	# Rain keeps the flames small, but a dry storm can burn down a forest.
	if has_started_fire:
		return
	if sim.dangers.fire.get_dryness(sim, tree.cell) > 0.3 and sim.dangers.fire.ignite(sim, tree.cell):
		has_started_fire = true
		sim.dangers.report(sim, "fire", "Lightning sets the woods on fire.", tree.cell)


static func _pick_tree(sim: Simulation) -> ForestTree:
	if sim.trees.is_empty():
		return null
	var trees: Array[ForestTree] = sim.trees.values()
	return trees[sim.rng.randi_range(0, trees.size() - 1)]
