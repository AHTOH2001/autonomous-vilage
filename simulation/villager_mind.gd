class_name VillagerMind
extends RefCounted
## Lists what a villager could do now and scores each option. The best score wins.

const DISTANCE_COST: float = 0.01
## Resting beats work that people only half want to do.
const REST_SCORE: float = 0.2
## How keen people are to do a vital trade that nobody in the village has.
const STEPPING_IN: float = 0.6
## From this hunger people think of eating before they go far.
const PECKISH: float = 0.25
## The work at the far end takes about as long as walking this many cells.
const WORK_IN_CELLS: float = 25.0
const CHILD_HELP: float = 0.5
## How keen everyone is to find food when the store is nearly empty.
const EMERGENCY: float = 0.9


static func decide(sim: Simulation, villager: Villager) -> VillagerTask:
	var options: Array[VillagerTask] = [
		VillagerTask.new(VillagerTask.Kind.REST, REST_SCORE, "Rest", "Nothing else is worth the effort right now.")
	]
	sim.dangers.wolves.add_options(sim, villager, options)
	sim.dangers.sickness.add_options(sim, villager, options)
	if villager.job != Villager.Job.CHILD and not villager.is_sick():
		sim.dangers.fire.add_options(sim, villager, options)
	FoodOptions.add_to(sim, villager, options)
	if villager.job != Villager.Job.CHILD:
		WoodOptions.add_to(sim, villager, options)
		CraftOptions.add_to(sim, villager, options)
	if villager.get_age(sim.tick) >= Villager.HELPER_AGE:
		Faith.consider_prayer(sim, villager, options)
	options.sort_custom(_is_better)
	if _should_eat_first(sim, villager, options[0]):
		var meal: VillagerTask = VillagerTask.new(
				VillagerTask.Kind.EAT, options[0].score + 0.01, "Eat before a long trip",
				"They want to do this next, but it is far away: %s." % options[0].label.to_lower())
		meal.claims.append(sim.find_stored_meal())
		options.push_front(meal)
	villager.options = options
	return options[0]


## Nobody sets off on a trip that hunger would cut short.
static func _should_eat_first(sim: Simulation, villager: Villager, plan: VillagerTask) -> bool:
	if plan.is_urgent() or plan.target_cell == Vector2i.ZERO or villager.hunger < PECKISH:
		return false
	var target: Vector2 = Vector2(plan.target_cell)
	var way: float = target.distance_to(Vector2(villager.cell)) + target.distance_to(
			Vector2(sim.storehouse.origin))
	return not villager.can_travel(way * VillagerBody.DETOUR + WORK_IN_CELLS) and sim.find_stored_meal() != null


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
