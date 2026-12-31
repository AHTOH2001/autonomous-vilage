class_name FoodOptions
extends RefCounted
## What a villager could do about food: eat, forage, sow, harvest or tidy up.

const EAT_SCORE: float = 2.0
const FIND_FOOD_SCORE: float = 1.8


static func add_to(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	if villager.is_hungry():
		_consider_eating(sim, villager, options)
	var age: int = villager.get_age(sim.tick)
	if age < (Villager.SELF_RELIANT_AGE if villager.is_hungry() else Villager.HELPER_AGE):
		return
	_consider_foraging(sim, villager, options)
	_consider_storing(sim, villager, options)
	if age >= Villager.ADULT_AGE:
		_consider_sowing(sim, villager, options)
		_consider_weeding(sim, villager, options)
		_consider_harvesting(sim, villager, options)


static func _consider_eating(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	var meal: Item = sim.find_stored_meal()
	if meal == null:
		return
	var option: VillagerTask = VillagerTask.new(
			VillagerTask.Kind.EAT, EAT_SCORE + villager.hunger, "Eat at the storehouse",
			"They are hungry and there is food in store.")
	option.claims.append(meal)
	options.append(option)


static func _consider_foraging(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	var bush: BerryBush = null
	var nearest_distance: float = INF
	for candidate: BerryBush in sim.bushes:
		if not candidate.is_free() or not candidate.is_ripe(sim.tick):
			continue
		var distance: float = Vector2(villager.cell).distance_squared_to(Vector2(candidate.cell))
		if distance < nearest_distance:
			nearest_distance = distance
			bush = candidate
	if bush == null:
		return

	var score: float
	var reason: String
	if villager.is_hungry():
		score = FIND_FOOD_SCORE
		reason = "They are hungry and look for something to eat."
	else:
		var fullness: float = sim.get_store_fullness()
		if fullness >= 1.0:
			return
		score = 0.6 + 0.5 * (1.0 - fullness)
		if sim.is_food_critical():
			score *= maxf(VillagerMind.get_will(sim, villager, Villager.Job.FORAGER), VillagerMind.EMERGENCY)
			reason = "The store is almost empty, so everyone looks for food."
		elif villager.job == Villager.Job.CHILD:
			score *= VillagerMind.CHILD_HELP
			reason = "Children help to gather berries."
		else:
			score *= VillagerMind.get_will(sim, villager, Villager.Job.FORAGER)
			reason = "The store is %d%% full." % roundi(fullness * 100.0)
	var option: VillagerTask = VillagerTask.new(
			VillagerTask.Kind.FORAGE,
			score - VillagerMind.get_travel_cost(villager.cell, bush.cell), "Pick berries", reason)
	option.trade = Villager.Job.FORAGER
	option.target_cell = bush.cell
	option.claims.append(bush)
	options.append(option)


## Picks up food that was dropped, for example by someone who died.
static func _consider_storing(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	for item: Item in sim.items:
		if item.place != Item.Place.GROUND or not item.is_food() or not item.is_free():
			continue
		var option: VillagerTask = VillagerTask.new(
				VillagerTask.Kind.STORE_FOOD,
				1.2 - VillagerMind.get_travel_cost(villager.cell, item.cell),
				"Save dropped food", "Food is lying on the ground.")
		option.target_cell = item.cell
		for other: Item in sim.items:
			if (other.place == Item.Place.GROUND and other.is_food() and other.is_free()
					and other.cell == item.cell and option.claims.size() < Villager.FOOD_LIMIT):
				option.claims.append(other)
		options.append(option)
		return


static func _consider_sowing(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	if not sim.is_sowing_time():
		return
	var plot: CropPlot = sim.find_plot(villager.cell, CropPlot.Stage.BARE)
	if plot == null:
		return
	var option: VillagerTask = VillagerTask.new(
			VillagerTask.Kind.SOW,
			(1.05 - VillagerMind.get_travel_cost(villager.cell, plot.cell))
					* VillagerMind.get_will(sim, villager, Villager.Job.FARMER),
			"Sow grain", "Grain sown now can ripen before winter.")
	option.trade = Villager.Job.FARMER
	option.target_cell = plot.cell
	option.claims.append(plot)
	options.append(option)


static func _consider_weeding(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	var plot: CropPlot = sim.find_weedy_plot(villager.cell)
	if plot == null:
		return
	var option: VillagerTask = VillagerTask.new(
			VillagerTask.Kind.WEED,
			(0.8 + 0.4 * plot.weeds - VillagerMind.get_travel_cost(villager.cell, plot.cell))
					* VillagerMind.get_will(sim, villager, Villager.Job.FARMER),
			"Pull weeds", "Weeds slow the grain down and choke it in the end.")
	option.trade = Villager.Job.FARMER
	option.target_cell = plot.cell
	option.claims.append(plot)
	options.append(option)


static func _consider_harvesting(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	var plot: CropPlot = sim.find_plot(villager.cell, CropPlot.Stage.RIPE)
	if plot == null:
		return
	var will: float = VillagerMind.get_will(sim, villager, Villager.Job.FARMER)
	var reason: String = "Ripe grain withers if nobody cuts it in time."
	if sim.is_food_critical() and will < VillagerMind.EMERGENCY:
		will = VillagerMind.EMERGENCY
		reason = "The store is almost empty, so everyone helps with the harvest."
	var option: VillagerTask = VillagerTask.new(
			VillagerTask.Kind.HARVEST,
			(1.25 - VillagerMind.get_travel_cost(villager.cell, plot.cell)) * will,
			"Harvest grain", reason)
	option.trade = Villager.Job.FARMER
	option.target_cell = plot.cell
	option.claims.append(plot)
	options.append(option)
