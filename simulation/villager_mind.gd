class_name VillagerMind
extends RefCounted
## Lists what a villager could do now and scores each option. The best score wins.

const DISTANCE_COST: float = 0.01
## Resting beats work that people only half want to do.
const REST_SCORE: float = 0.2
## How keen people are to do a vital trade that nobody in the village has.
const STEPPING_IN: float = 0.6
const CHILD_HELP: float = 0.5
## How keen everyone is to find food when the store is nearly empty.
const EMERGENCY: float = 0.9


static func decide(sim: Simulation, villager: Villager) -> VillagerTask:
	var options: Array[VillagerTask] = [
		VillagerTask.new(VillagerTask.Kind.REST, REST_SCORE, "Rest", "Nothing else is worth the effort right now.")
	]
	FoodOptions.add_to(sim, villager, options)
	if villager.job != Villager.Job.CHILD:
		WoodOptions.add_to(sim, villager, options)
		CraftOptions.add_to(sim, villager, options)
	if villager.get_age(sim.tick) >= Villager.HELPER_AGE:
		Faith.consider_prayer(sim, villager, options)
	options.sort_custom(_is_better)
	villager.options = options
	return options[0]


## How willing a villager is to do a certain trade. Most people stick to their own.
static func get_will(sim: Simulation, villager: Villager, trade: Villager.Job) -> float:
	if villager.job == trade:
		return 1.0
	if sim.workers.get(trade, 0) == 0 and trade != Villager.Job.MINER and trade != Villager.Job.SMITH:
		return STEPPING_IN
	return villager.helpfulness


static func get_travel_cost(from: Vector2i, to: Vector2i) -> float:
	return minf(Vector2(from).distance_to(Vector2(to)) * DISTANCE_COST, 0.5)


static func _is_better(a: VillagerTask, b: VillagerTask) -> bool:
	return a.kind < b.kind if is_equal_approx(a.score, b.score) else a.score > b.score
