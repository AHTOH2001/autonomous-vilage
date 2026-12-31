class_name VillagerMind
extends RefCounted
## Lists what a villager could do now and scores each option. The best score wins.

const DISTANCE_COST: float = 0.01
## How keen people are on work that is not their own job.
const HELPING_OUT: float = 0.45
const CHILD_HELP: float = 0.5
## How keen everyone is to find food when the store is nearly empty.
const EMERGENCY: float = 0.9


static func decide(sim: Simulation, villager: Villager) -> VillagerTask:
	var options: Array[VillagerTask] = [
		VillagerTask.new(VillagerTask.Kind.REST, 0.1, "Rest", "There is nothing useful to do.")
	]
	FoodOptions.add_to(sim, villager, options)
	if villager.job != Villager.Job.CHILD:
		WoodOptions.add_to(sim, villager, options)
	options.sort_custom(_is_better)
	villager.options = options
	return options[0]


## How willing a villager is to do the work of a certain job.
static func get_will(villager: Villager, job: Villager.Job) -> float:
	return 1.0 if villager.job == job else HELPING_OUT


static func get_travel_cost(from: Vector2i, to: Vector2i) -> float:
	return minf(Vector2(from).distance_to(Vector2(to)) * DISTANCE_COST, 0.5)


static func _is_better(a: VillagerTask, b: VillagerTask) -> bool:
	return a.kind < b.kind if is_equal_approx(a.score, b.score) else a.score > b.score
