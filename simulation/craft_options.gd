class_name CraftOptions
extends RefCounted
## What a villager could do about stone, ore and tools.

const STONE_RESERVE: int = 14
const ORE_RESERVE: int = 10
const MIN_TOOL_RESERVE: int = 4


static func add_to(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	_consider_taking_tool(sim, villager, options)
	_consider_mining(sim, villager, options)
	_consider_forging(sim, villager, options)


static func _consider_taking_tool(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	if villager.tool_life > 0.0:
		return
	var tool_item: Item = sim.find_stored(Item.Kind.TOOL)
	if tool_item == null:
		return
	var option: VillagerTask = VillagerTask.new(
			VillagerTask.Kind.TAKE_TOOL, 1.2, "Fetch a tool", "A good tool makes their work faster.")
	option.claims.append(tool_item)
	options.append(option)


static func _consider_mining(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	if not TradePlanner.is_possible(sim, Villager.Job.MINER):
		return
	var short_of: Dictionary[Item.Kind, int] = {
		Item.Kind.STONE: STONE_RESERVE + sim.get_site_demand(Item.Kind.STONE)
				- sim.count_items(Item.Kind.STONE),
		Item.Kind.ORE: (ORE_RESERVE if TradePlanner.is_possible(sim, Villager.Job.SMITH) else 0)
				- sim.count_items(Item.Kind.ORE),
	}
	for kind: Item.Kind in short_of:
		if short_of[kind] <= 0:
			continue
		var rock: Rock = sim.find_rock(villager.cell, kind)
		if rock == null:
			continue
		var option: VillagerTask = VillagerTask.new(
				VillagerTask.Kind.MINE,
				(0.95 + 0.02 * short_of[kind]
						- VillagerMind.get_travel_cost(villager.cell, rock.cell))
						* VillagerMind.get_will(sim, villager, Villager.Job.MINER),
				"Mine %s" % Item.KIND_NAMES[kind],
				"The village wants %d more pieces of %s." % [short_of[kind], Item.KIND_NAMES[kind]])
		option.trade = Villager.Job.MINER
		option.target_cell = rock.cell
		option.claims.append(rock)
		options.append(option)


static func _consider_forging(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	var smithy: Building = sim.find_building(VillageCouncil.SMITHY)
	if smithy == null or not smithy.workbench.is_free():
		return
	# There is one workbench, so helpers would only keep the smith from it.
	if villager.job != Villager.Job.SMITH and sim.workers.get(Villager.Job.SMITH, 0) > 0:
		return
	var without_tool: int = 0
	for other: Villager in sim.villagers:
		if other.job != Villager.Job.CHILD and other.tool_life <= 0.0:
			without_tool += 1
	var short_of: int = maxi(without_tool, MIN_TOOL_RESERVE) - sim.count_items(Item.Kind.TOOL)
	var ore: Item = sim.find_stored(Item.Kind.ORE)
	var timber: Item = sim.find_stored(Item.Kind.LOG)
	if short_of <= 0 or ore == null or timber == null:
		return
	var option: VillagerTask = VillagerTask.new(
			VillagerTask.Kind.FORGE,
			1.05 * VillagerMind.get_will(sim, villager, Villager.Job.SMITH),
			"Forge a tool",
			"%d people work without a good tool." % without_tool if without_tool > 0
			else "Tools wear out, so the village keeps a few spare.")
	option.trade = Villager.Job.SMITH
	option.building = smithy
	option.claims = [ore, timber, smithy.workbench]
	options.append(option)
