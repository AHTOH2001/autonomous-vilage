extends SceneTree
## Runs the simulation without a screen and checks what each step promises.
## godot --headless --path . --script res://tests/run_tests.gd

const SEEDS: Array[int] = [1, 7, 42, 1234, 80085]
const YEARS: int = 6
## Enough drops to tell a dense band from chance.
const TEST_DROPS: int = 8000
const RAIN_BANDS: int = 16
const TEST_SAVE: String = "user://test.village"

var _failures: int = 0
var _reported: Dictionary[String, bool] = {}


func _init() -> void:
	for seed_number: int in SEEDS:
		_test_village(seed_number)
	_test_same_seed_same_story()
	_test_building_waits_for_the_forest()
	_test_hungry_people_eat_from_a_full_store()
	_test_a_village_without_food_dies_out()
	_test_children_grow_up_and_work()
	_test_untended_grain_is_lost()
	_test_neglected_houses_collapse()
	_test_people_mostly_do_their_own_trade()
	_test_childhood_shapes_trades()
	_test_tools_are_made_and_used()
	_test_hard_times_change_the_village()
	_test_a_trade_ends_with_its_workplace()
	_test_villages_build_in_different_orders()
	_test_powers_cost_strength()
	_test_rain_helps_only_when_it_is_dry()
	_test_each_power_changes_the_land()
	_test_people_judge_the_spirit()
	_test_an_unseen_spirit_changes_no_minds()
	_test_same_uses_same_story()
	_test_fire_needs_dry_land_and_people_fight_it()
	_test_rain_puts_out_fire()
	_test_flood_ruins_and_enriches()
	_test_storms_break_what_is_worn()
	_test_storm_rain_falls_evenly()
	_test_everything_is_explained()
	_test_sickness_has_causes_and_spreads()
	_test_wolves_hunt_the_lonely_and_fear_groups()
	_test_empty_villages_fall_into_ruins()
	_test_newcomers_bring_a_dead_village_back()
	_test_villages_weigh_up_strangers()
	_test_a_loaded_game_continues_exactly()
	_test_a_broken_save_is_refused()
	print("All tests passed." if _failures == 0 else "%d checks failed." % _failures)
	quit(mini(_failures, 1))


func _test_village(seed_number: int) -> void:
	var sim: Simulation = Simulation.new(seed_number)
	while sim.tick < YEARS * Calendar.TICKS_PER_YEAR:
		sim.step()
		if sim.tick % 50 == 0:
			_check_world_is_consistent(sim)
	var houses: Array[Building] = sim.buildings.filter(func(building: Building) -> bool:
			return building.definition.id == &"house" and (building.is_complete() or building.is_ruin))
	_check(houses.size() >= 2, "seed %d houses its settlers" % seed_number)
	_check(sim.fields.size() > 0, "seed %d farms" % seed_number)
	_check(sim.births > 0, "seed %d has children" % seed_number)
	for building: Building in sim.buildings:
		if building.is_complete() and building != sim.storehouse:
			for kind: Item.Kind in Building.MATERIALS:
				_check(building.count_materials(kind) == building.definition.get_total(kind),
						"a finished building has all its materials")
	print("seed %d: %d people after %d years" % [seed_number, sim.villagers.size(), YEARS])


func _test_same_seed_same_story() -> void:
	var first: Simulation = Simulation.new(42)
	var second: Simulation = Simulation.new(42)
	for index: int in Calendar.TICKS_PER_YEAR * 3:
		first.step()
		second.step()
	_check(first.get_fingerprint() == second.get_fingerprint(), "the same seed repeats exactly")
	_check(Simulation.new(1).get_fingerprint() != Simulation.new(2).get_fingerprint(),
			"different seeds give different maps")


func _test_building_waits_for_the_forest() -> void:
	var sim: Simulation = Simulation.new(7)
	sim.dangers.is_enabled = false
	_keep_mature_trees(sim, 2)
	for index: int in Calendar.TICKS_PER_YEAR:
		sim.step()
	_check(sim.count_buildings(&"house") == 0, "building stops when the forest runs out")
	_check(sim.felled_tree_ids.size() == 2, "both trees were felled before the pause")
	while sim.count_buildings(&"house") == 0 and sim.tick < Calendar.TICKS_PER_YEAR * 12:
		sim.step()
	_check(sim.count_buildings(&"house") > 0, "building resumes when trees regrow")


func _test_hungry_people_eat_from_a_full_store() -> void:
	var sim: Simulation = Simulation.new(3)
	for index: int in 400:
		sim.store_item(Item.new(Item.Kind.GRAIN, -1, sim.storehouse.get_door_cell(), 0))
	while sim.tick < Calendar.TICKS_PER_YEAR:
		sim.step()
		for villager: Villager in sim.villagers:
			_check(not villager.is_starving(), "nobody starves beside a full store")


func _test_a_village_without_food_dies_out() -> void:
	var sim: Simulation = Simulation.new(5)
	var founders: int = sim.villagers.size()
	sim.larder.clear()
	sim.bushes.clear()
	while not sim.is_abandoned() and sim.tick < Calendar.TICKS_PER_YEAR * 2:
		# Whatever grows is lost, so there is nothing to eat at all.
		for field: Field in sim.fields:
			for plot: CropPlot in field.plots:
				plot.clear()
		sim.step()
	_check(sim.is_abandoned(), "a village without food dies out")
	_check(sim.graves.size() == founders + sim.births, "everyone has a grave")
	for index: int in Calendar.TICKS_PER_YEAR:
		sim.step()
	_check(sim.buildings.size() > 0, "the world goes on after the village is gone")


func _test_children_grow_up_and_work() -> void:
	var sim: Simulation = Simulation.new(9)
	var child: Villager = sim.villagers[0]
	child.birth_tick = -(Villager.ADULT_AGE * Calendar.TICKS_PER_YEAR) + 100
	child.job = Villager.Job.CHILD
	for index: int in Calendar.TICKS_PER_SEASON + 1:
		sim.step()
	_check(child.job != Villager.Job.CHILD, "children take up a job when they grow up")


func _test_untended_grain_is_lost() -> void:
	var weedy: CropPlot = CropPlot.new(1, Vector2i.ZERO)
	weedy.sow()
	for index: int in int(CropPlot.TICKS_TO_CHOKE) + 2:
		weedy.grow(1.0, 1.0)
	_check(weedy.stage == CropPlot.Stage.BARE, "weeds choke grain that nobody tends")
	var late: CropPlot = CropPlot.new(2, Vector2i.ZERO)
	late.sow()
	while late.stage == CropPlot.Stage.GROWING:
		late.pull_weeds()
		late.grow(1.0, 1.0)
	_check(late.stage == CropPlot.Stage.RIPE, "weeded grain ripens")
	for index: int in CropPlot.TICKS_TO_WITHER + 1:
		late.grow(1.0, 1.0)
	_check(late.stage == CropPlot.Stage.BARE, "ripe grain withers if nobody cuts it")


func _test_neglected_houses_collapse() -> void:
	var sim: Simulation = Simulation.new(7)
	while sim.count_buildings(&"house") == 0:
		sim.step()
	for villager: Villager in sim.villagers.duplicate():
		sim.bury(villager, "a test")
	for index: int in Calendar.TICKS_PER_YEAR * 5:
		sim.step()
	_check(sim.count_buildings(&"house") == 0, "houses of a dead village fall into ruins")
	_check_world_is_consistent(sim)


func _test_people_mostly_do_their_own_trade() -> void:
	var own: int = 0
	var other: int = 0
	for seed_number: int in [2, 4, 7]:
		var sim: Simulation = Simulation.new(seed_number)
		while sim.tick < Calendar.TICKS_PER_YEAR * 5:
			sim.step()
			for villager: Villager in sim.villagers:
				if villager.task == null or villager.job == Villager.Job.CHILD:
					continue
				if villager.task.trade == villager.job:
					own += 1
				elif villager.task.trade != Villager.Job.CHILD:
					other += 1
	print("work in their own trade: %d%%" % (own * 100 / (own + other)))
	_check(own > other * 3, "people mostly do their own trade")


## The same family, once after good years and once after hunger.
func _test_childhood_shapes_trades() -> void:
	var good: int = _count_followers(0)
	var hard: int = _count_followers(roundi(
			Villager.ADULT_AGE * Calendar.TICKS_PER_YEAR * TradePlanner.HARD_CHILDHOOD))
	print("follow a parent: %d of 200 after good years, %d of 200 after hard years" % [good, hard])
	_check(good > 140, "after good years most people follow a parent")
	_check(hard < 60, "after hard years few people follow a parent")


func _count_followers(starving_ticks: int) -> int:
	var sim: Simulation = Simulation.new(8)
	sim.step()
	var parents: Array[Villager] = [sim.villagers[0], sim.villagers[1]]
	for index: int in 200:
		var child: Villager = Villager.new(sim.take_id(), "Child", Villager.Sex.FEMALE,
				-Villager.ADULT_AGE * Calendar.TICKS_PER_YEAR, sim.storehouse.get_door_cell())
		child.parents = parents
		child.starving_ticks_as_child = starving_ticks
		sim.villagers.append(child)
	TradePlanner.update(sim)
	return sim.followed_parent


func _test_tools_are_made_and_used() -> void:
	var sim: Simulation = Simulation.new(6)
	sim.dangers.is_enabled = false
	sim.character.values[VillageCharacter.Value.INDUSTRY] = VillageCharacter.HIGHEST
	sim.rocks.clear()
	var offset: int = 0
	for kind: Item.Kind in [Item.Kind.STONE, Item.Kind.STONE, Item.Kind.ORE, Item.Kind.ORE]:
		offset += 1
		sim.add_rock(sim.storehouse.origin + Vector2i(-3 + offset, -5), kind)
	while sim.tick < Calendar.TICKS_PER_YEAR * 8 and sim.used_up.get(Item.Kind.TOOL, 0) == 0:
		sim.step()
		if sim.tick % 50 == 0:
			_check_world_is_consistent(sim)
	_check(sim.used_up.get(Item.Kind.TOOL, 0) > 0, "an industrious village makes and uses tools")


func _test_hard_times_change_the_village() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var character: VillageCharacter = VillageCharacter.new(rng)
	for index: int in 20:
		character.live_through_season(rng, false, true, 0)
	_check(character.changes == 0, "a content village keeps its ways")
	for index: int in 5:
		character.live_through_season(rng, true, false, 1)
	_check(character.changes > 0, "hard times make a village change its ways")


func _test_a_trade_ends_with_its_workplace() -> void:
	var sim: Simulation = Simulation.new(4)
	sim.step()
	sim.villagers[2].take_job(Villager.Job.MINER, sim.tick)
	TradePlanner.update(sim)
	_check(sim.villagers[2].job != Villager.Job.MINER, "nobody mines without a lodge")
	sim.place_building(VillageCouncil.SMITHY, Vector2i(2, 2))
	var smithy: Building = sim.buildings.back()
	var heir: Villager = sim.villagers[3]
	heir.take_job(Villager.Job.FARMER, sim.tick)
	heir.follows = sim.villagers[0]
	smithy.stage = smithy.definition.get_stage_count()
	TradePlanner.update(sim)
	_check(sim.villagers.any(func(villager: Villager) -> bool:
			return villager.job == Villager.Job.SMITH and villager.workplace == smithy),
			"a new smithy gets its own smith")
	_check(heir.job == Villager.Job.FARMER, "nobody is taken out of a family trade")


func _test_villages_build_in_different_orders() -> void:
	var orders: Dictionary[String, bool] = {}
	for seed_number: int in range(1, 7):
		var sim: Simulation = Simulation.new(seed_number)
		while sim.tick < Calendar.TICKS_PER_YEAR * 3:
			sim.step()
		var order: String = ""
		for building: Building in sim.buildings:
			order += building.definition.id + " "
		orders[order] = true
	print("%d different building orders in 6 villages" % orders.size())
	_check(orders.size() >= 3, "villages choose differently")


func _test_powers_cost_strength() -> void:
	var sim: Simulation = Simulation.new(3)
	var rain: PowerDefinition = Spirit.POWERS[0]
	var center: Vector2i = sim.storehouse.get_door_cell()
	_check(sim.spirit.use_power(sim, rain, center), "a power works with enough strength")
	_check(is_equal_approx(sim.spirit.strength, Spirit.STARTING_STRENGTH - rain.cost), "it costs strength")
	sim.spirit.strength = rain.cost - 1.0
	_check(not sim.spirit.use_power(sim, rain, center), "a weak spirit can do nothing")
	sim.step()
	_check(sim.spirit.strength > rain.cost - 1.0, "strength comes back")
	sim.spirit.strength = Spirit.MAX_STRENGTH
	_check(not sim.spirit.use_power(sim, rain, Vector2i(-5, -5)), "powers stay on the map")
	sim.tick = Calendar.TICKS_PER_SEASON * 3
	_check(not sim.spirit.use_power(sim, rain, center), "it cannot rain in winter")


func _test_rain_helps_only_when_it_is_dry() -> void:
	var meals: Dictionary[float, Array] = {}
	for moisture: float in [-2.0, 3.0]:
		meals[moisture] = [_grow_one_plot(moisture, false), _grow_one_plot(moisture, true)]
	print("average meals per plot without and with rain: dry year %s, wet year %s" % [
		meals[-2.0], meals[3.0]])
	_check(meals[-2.0][1] > meals[-2.0][0] + 0.4, "rain helps in a dry year")
	_check(meals[3.0][1] < meals[3.0][0] - 0.2, "rain hurts in a wet year")


## Grows a well tended field and returns what one plot would give before rounding.
func _grow_one_plot(moisture: float, has_rain: bool) -> float:
	var sim: Simulation = Simulation.new(3)
	sim.villagers.clear()
	sim.moisture = moisture
	sim.lay_field(sim.storehouse.origin + Vector2i(6, 6))
	var plot: CropPlot = sim.fields[0].plots[5]
	plot.sow()
	if has_rain:
		sim.spirit.use_power(sim, Spirit.POWERS[0], plot.cell)
	while plot.stage == CropPlot.Stage.GROWING:
		plot.pull_weeds()
		sim.spirit.act_on_fields(sim)
		plot.grow(moisture, 1.0)
		sim.tick += 1
	return CropPlot.get_meals(plot.get_average_moisture())


func _test_each_power_changes_the_land() -> void:
	var sim: Simulation = Simulation.new(3)
	sim.lay_field(sim.storehouse.origin + Vector2i(6, 6))
	var field: Field = sim.fields[0]
	var center: Vector2i = field.plots[5].cell
	for plot: CropPlot in field.plots:
		plot.sow()
	sim.spirit.strength = Spirit.MAX_STRENGTH
	var usual: int = sim.get_plot_meals(field.plots[5])
	sim.spirit.use_power(sim, Spirit.POWERS[1], center)
	_check(sim.get_plot_meals(field.plots[5]) > usual, "rich soil gives a bigger harvest")
	sim.spirit.use_power(sim, Spirit.POWERS[4], center)
	_check(field.plots[5].stage == CropPlot.Stage.BARE, "blight kills crops")
	_check(not sim.rich_soil.has(center), "blight spoils rich soil")
	sim.spirit.strength = Spirit.MAX_STRENGTH
	var trees: int = sim.trees.size()
	sim.spirit.use_power(sim, Spirit.POWERS[2], sim.storehouse.origin + Vector2i(-9, 0))
	_check(sim.trees.size() > trees, "a forest grows")
	sim.spirit.use_power(sim, Spirit.POWERS[3], center)
	for index: int in 200:
		sim.spirit.act_on_fields(sim)
	_check(field.plots[5].water < -2.0, "drought dries the soil")


## The same villages with a kind, a cruel and an absent spirit.
func _test_people_judge_the_spirit() -> void:
	var opinions: Dictionary[String, float] = {"kind": 0.0, "cruel": 0.0}
	var shrines: int = 0
	for style: String in opinions:
		for seed_number: int in [3, 5, 7]:
			var sim: Simulation = Simulation.new(seed_number)
			while sim.tick < Calendar.TICKS_PER_YEAR * 5 and not sim.is_abandoned():
				SamplePlayer.act(sim, style)
				sim.step()
				if sim.tick % 50 == 0:
					_check_world_is_consistent(sim)
			opinions[style] += Faith.get_opinion(sim) / 3.0
			shrines += 1 if sim.has_building(VillageCouncil.SHRINE) else 0
	print("opinion of a kind spirit %.2f, of a cruel one %.2f, shrines in %d of 6 villages" % [
		opinions["kind"], opinions["cruel"], shrines])
	_check(opinions["kind"] > 0.1, "people come to like a kind spirit")
	_check(opinions["cruel"] < -0.1, "people come to fear a cruel spirit")
	_check(shrines > 0, "belief leads some villages to build a shrine")


func _test_an_unseen_spirit_changes_no_minds() -> void:
	var sim: Simulation = Simulation.new(3)
	for index: int in Calendar.TICKS_PER_YEAR * 2:
		sim.step()
	_check(Faith.get_awe(sim) == 0.0, "nobody believes in a spirit that does nothing")
	_check(not sim.has_building(VillageCouncil.SHRINE), "nobody builds a shrine without a reason")


func _test_same_uses_same_story() -> void:
	var first: Simulation = Simulation.new(5)
	while first.tick < Calendar.TICKS_PER_YEAR * 3:
		SamplePlayer.act(first, "kind")
		first.step()
	_check(first.spirit.uses.size() > 0, "the sample player used powers")
	var second: Simulation = Simulation.new(5)
	var next: int = 0
	while second.tick < first.tick:
		while next < first.spirit.uses.size() and first.spirit.uses[next].start_tick == second.tick:
			var use: PowerUse = first.spirit.uses[next]
			second.spirit.use_power(second, use.definition, use.cell)
			next += 1
		second.step()
	_check(first.get_fingerprint() == second.get_fingerprint(), "the same uses give the same story")


func _test_fire_needs_dry_land_and_people_fight_it() -> void:
	var fires: Dictionary[float, int] = {}
	for moisture: float in [-2.0, 3.0]:
		var sim: Simulation = _create_quiet_village(3)
		sim.moisture = moisture
		sim.tick = Calendar.TICKS_PER_SEASON + 1
		var cells: Array[Vector2i] = sim.trees.keys()
		for index: int in 12:
			sim.dangers.fire.ignite(sim, cells[index * 20])
		while not sim.dangers.fire.flames.is_empty():
			sim.tick += 10
			sim.dangers.fire.update(sim)
		fires[moisture] = sim.dangers.fire.burnt_trees
	print("trees burnt by 12 flames: %d in a dry year, %d in a wet year" % [fires[-2.0], fires[3.0]])
	_check(fires[-2.0] > fires[3.0] + 3, "fire spreads further in a dry year")
	_check(fires[-2.0] < 600, "fire does not burn the whole map")

	var saved: int = 0
	for seed_number: int in range(1, 7):
		var village: Simulation = Simulation.new(seed_number)
		while village.count_buildings(&"house") == 0:
			village.step()
		var house: Building = village.buildings.filter(func(building: Building) -> bool:
				return building.definition.id == &"house" and building.is_complete())[0]
		house.condition = 1.0
		village.dangers.fire.ignite(village, house.origin)
		while village.dangers.fire.flames.has(house.origin):
			village.step()
		saved += 1 if house.is_complete() else 0
	print("houses saved from fire: %d of 6" % saved)
	_check(saved >= 2, "people can save a burning house")


func _test_rain_puts_out_fire() -> void:
	var sim: Simulation = _create_quiet_village(3)
	sim.moisture = -2.0
	sim.tick = Calendar.TICKS_PER_SEASON + 1
	var cell: Vector2i = sim.trees.keys()[40]
	sim.dangers.fire.ignite(sim, cell)
	sim.spirit.use_power(sim, Spirit.POWERS[0], cell)
	for index: int in 4:
		sim.tick += 10
		sim.dangers.fire.update(sim)
	_check(sim.dangers.fire.flames.is_empty(), "your rain puts out a fire")
	_check(sim.trees.has(cell), "the tree is saved")


func _test_flood_ruins_and_enriches() -> void:
	var sim: Simulation = _create_quiet_village(5)
	sim.dangers.flood.rise(sim, 3.0, "A test flood.")
	for index: int in 40:
		sim.tick += 10
		sim.dangers.flood.update(sim)
	_check(sim.dangers.flood.marks.size() > 10, "low ground is flooded and remembered")
	_check(not sim.rich_soil.is_empty(), "a flood leaves rich mud")
	for index: int in 60:
		sim.tick += 10
		sim.dangers.flood.update(sim)
	_check(not sim.dangers.flood.is_flooding(), "the water goes down again")


func _test_storms_break_what_is_worn() -> void:
	var sim: Simulation = _create_quiet_village(5)
	for condition: float in [1.0, 0.4]:
		sim.place_building(VillageCouncil.HOUSE, sim.storehouse.origin + Vector2i(5, 5))
		sim.buildings.back().stage = 4
		sim.buildings.back().condition = condition
	sim.dangers.storm.start(sim, sim.tick)
	while sim.dangers.storm.is_blowing(sim.tick):
		sim.dangers.storm.update(sim)
		sim.tick += 10
	var sound: Building = sim.buildings[1]
	var worn: Building = sim.buildings[2]
	_check(sound.condition < 1.0, "a storm damages buildings")
	_check(0.4 - worn.condition > 1.0 - sound.condition, "worn buildings suffer more")
	_check(sim.felled_tree_ids.size() == sim.stumps.size(), "blown down trees leave logs and a stump")


func _test_everything_is_explained() -> void:
	for file: String in ResourceLoader.list_directory("res://data/buildings"):
		var building: BuildingDefinition = load("res://data/buildings/" + file)
		_check(not building.description.is_empty(), "%s has a description" % building.display_name)
	for power: PowerDefinition in Spirit.POWERS:
		_check(not power.description.is_empty(), "%s has a description" % power.display_name)
	var sim: Simulation = _create_quiet_village(3)
	var cell: Vector2i = sim.storehouse.get_door_cell()
	_check(GroundText.describe(sim, cell).is_empty(), "plain grass needs no explanation")
	sim.rich_soil[cell] = 2
	_check(GroundText.describe(sim, cell).contains("2 more harvests"), "rich soil is explained")


## Rain once bunched up in a band that crawled up the map.
func _test_storm_rain_falls_evenly() -> void:
	var area: Vector2 = Vector2(Simulation.MAP_SIZE) * WorldView.CELL_SIZE
	var fullest: int = 0
	for time: int in range(0, 60, 5):
		var bands: PackedInt32Array = PackedInt32Array()
		bands.resize(RAIN_BANDS)
		for index: int in TEST_DROPS:
			var drop: Vector2 = WorldView.get_drop_position(
					index, time, area, WorldView.RAIN_VELOCITY)
			bands[mini(int(drop.y / area.y * RAIN_BANDS), RAIN_BANDS - 1)] += 1
		for amount: int in bands:
			fullest = maxi(fullest, amount)
	var average: float = float(TEST_DROPS) / RAIN_BANDS
	print("fullest band of rain holds %.2f times the average" % (fullest / average))
	_check(fullest < average * 1.25, "storm rain falls evenly over the map")


func _test_sickness_has_causes_and_spreads() -> void:
	var sim: Simulation = _create_quiet_village(3)
	var calm: float = _sum(sim.dangers.sickness.get_risks(sim).values())
	for villager: Villager in sim.villagers:
		villager.health = 0.5
	_check(_sum(sim.dangers.sickness.get_risks(sim).values()) > calm + 0.5, "weak people fall ill more easily")
	var caught: int = 0
	var cared: bool = false
	for seed_number: int in range(1, 7):
		var village: Simulation = Simulation.new(seed_number)
		village.dangers.sickness.start(village, "A test sickness.")
		for index: int in 1500:
			village.step()
			for villager: Villager in village.villagers:
				if villager.task != null and villager.task.kind == VillagerTask.Kind.CARE:
					cared = true
		for villager: Villager in village.villagers:
			caught += 1 if villager.immune_until > 0 or villager.is_sick() else 0
		caught += village.deaths.get("sickness", 0)
	print("caught a sickness: %d of 60" % caught)
	_check(caught > 10 and caught < 55, "sickness spreads, but not to everyone")
	_check(cared, "people nurse the sick")


func _test_wolves_hunt_the_lonely_and_fear_groups() -> void:
	var sim: Simulation = _create_quiet_village(3)
	var wolves: WolfDanger = sim.dangers.wolves
	wolves.come(sim, "Test wolves.")
	_check(wolves.pack.size() >= 2, "wolves come in a pack")
	var loner: Villager = sim.villagers[0]
	sim.villagers.assign([loner])
	loner.cell = wolves.pack[0].cell
	for index: int in 6:
		sim.tick += 10
		wolves.update(sim)
	_check(loner.health < 1.0 and loner.last_harm == "wolves", "wolves bite people who are alone")
	var group: Simulation = _create_quiet_village(3)
	group.dangers.wolves.come(group, "Test wolves.")
	for villager: Villager in group.villagers:
		villager.job = Villager.Job.FARMER
		villager.cell = group.dangers.wolves.pack[0].cell
	group.dangers.wolves.update(group)
	_check(group.dangers.wolves.pack[0].scared_until > group.tick, "wolves fear a group")


## A village at its very start in which no danger comes by itself.
func _create_quiet_village(seed_number: int) -> Simulation:
	var sim: Simulation = Simulation.new(seed_number)
	sim.dangers.is_enabled = false
	return sim


static func _sum(values: Array) -> float:
	var total: float = 0.0
	for value: float in values:
		total += value
	return total


func _keep_mature_trees(sim: Simulation, amount: int) -> void:
	var kept: Array[ForestTree] = []
	for tree: ForestTree in sim.trees.values():
		if tree.get_stage(0) == ForestTree.Stage.MATURE and sim.grid.is_reachable(tree.cell):
			kept.append(tree)
	sim.trees.clear()
	for tree: ForestTree in kept.slice(0, amount):
		sim.trees[tree.cell] = tree


## Things may never appear, vanish or be promised twice, and nobody may get stuck.
func _create_dead_village(seed_number: int) -> Simulation:
	var sim: Simulation = _create_quiet_village(seed_number)
	while sim.tick < Calendar.TICKS_PER_YEAR * 5:
		sim.step()
	for villager: Villager in sim.villagers.duplicate():
		sim.bury(villager, "a test")
	return sim


func _test_empty_villages_fall_into_ruins() -> void:
	var sim: Simulation = _create_dead_village(7)
	_check(sim.chapters.back().is_over(), "a dead village has an end in the history")
	_check(sim.fields.size() > 0, "the village had fields")
	while sim.tick < Calendar.TICKS_PER_YEAR * 25:
		# Nobody ever comes here.
		sim.newcomers.band = null
		sim.step()
		if sim.tick % 100 == 0:
			_check_world_is_consistent(sim)
		if sim.newcomers.band != null:
			sim.newcomers.band = null
	var standing: int = 0
	var remains: int = 0
	for building: Building in sim.buildings:
		standing += 0 if building.is_ruin else 1
		remains += building.materials.size()
	_check(standing == 0, "every building of an empty village falls down in the end")
	_check(remains > 0, "ruins keep something to salvage")
	_check(sim.fields.is_empty(), "fields go wild")


func _test_newcomers_bring_a_dead_village_back() -> void:
	var refounded: int = 0
	var salvaged: int = 0
	for seed_number: int in range(1, 6):
		var sim: Simulation = _create_dead_village(seed_number)
		while sim.is_abandoned() and sim.tick < Calendar.TICKS_PER_YEAR * 25:
			sim.step()
		for index: int in Calendar.TICKS_PER_SEASON:
			sim.step()
		_check(sim.character.changes == 0, "a new village does not inherit old grief")
		for index: int in Calendar.TICKS_PER_YEAR * 2:
			sim.step()
			if index % 50 == 0:
				_check_world_is_consistent(sim)
			for villager: Villager in sim.villagers:
				if villager.task != null and villager.task.kind == VillagerTask.Kind.SALVAGE:
					salvaged += 1
		refounded += 1 if sim.chapters.size() > 1 else 0
	print("%d of 5 dead villages were settled again" % refounded)
	_check(refounded >= 4, "newcomers settle in most dead villages")
	_check(salvaged > 0, "newcomers take old ruins apart")


func _test_villages_weigh_up_strangers() -> void:
	var welcome_when_rich: int = 0
	var welcome_when_poor: int = 0
	for index: int in 20:
		for is_rich: bool in [true, false]:
			var sim: Simulation = _create_quiet_village(100 + index)
			if is_rich:
				for meal: int in 200:
					sim.bring_meal()
			else:
				sim.larder.clear()
			sim.newcomers.come(sim)
			while sim.newcomers.band != null:
				sim.step()
			if sim.newcomers.joined > 0:
				welcome_when_rich += 1 if is_rich else 0
				welcome_when_poor += 0 if is_rich else 1
	print("strangers welcome with full stores %d of 20, with empty ones %d of 20" % [
		welcome_when_rich, welcome_when_poor])
	_check(welcome_when_rich > welcome_when_poor + 8, "food decides whether strangers may stay")


func _test_a_loaded_game_continues_exactly() -> void:
	var busy: Simulation = Simulation.new(3)
	while busy.tick < Calendar.TICKS_PER_YEAR * 6 + 1234:
		busy.step()
	var visited: Simulation = _create_dead_village(8)
	while visited.newcomers.band == null:
		visited.step()
	for index: int in 70:
		visited.step()
	for sim: Simulation in [busy, visited]:
		var problem: String = SaveStore.write_to(TEST_SAVE, sim)
		_check(problem.is_empty(), "a game can be saved")
		var loaded: Simulation = SaveStore.load_game(TEST_SAVE)
		_check(loaded != null, "a game can be loaded")
		if loaded == null:
			continue
		for index: int in Calendar.TICKS_PER_YEAR * 2:
			sim.step()
			loaded.step()
		_check(loaded.get_fingerprint() == sim.get_fingerprint() and loaded.history == sim.history,
				"a loaded game continues exactly like the original")
		_check_world_is_consistent(loaded)
	DirAccess.remove_absolute(TEST_SAVE)


func _test_a_broken_save_is_refused() -> void:
	var file: FileAccess = FileAccess.open_compressed(
			TEST_SAVE, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	file.store_var({"version": SaveStore.VERSION + 1})
	file.close()
	_check(SaveStore.load_game(TEST_SAVE) == null, "a save from a newer version is refused")
	DirAccess.remove_absolute(TEST_SAVE)


func _check_world_is_consistent(sim: Simulation) -> void:
	for kind: Item.Kind in [Item.Kind.LOG, Item.Kind.STONE, Item.Kind.ORE, Item.Kind.TOOL]:
		var built_in: int = 0
		for building: Building in sim.buildings:
			built_in += building.count_materials(kind)
		_check(sim.count_items(kind) + built_in + sim.used_up.get(kind, 0) == sim.created.get(kind, 0),
				"all %s are accounted for" % Item.KIND_NAMES[kind])
	_check(sim.created.get(Item.Kind.LOG, 0) == sim.felled_tree_ids.size() * Simulation.LOGS_PER_TREE,
			"every log comes from a felled tree")
	for building: Building in sim.buildings:
		for kind: Item.Kind in Building.MATERIALS:
			var promised: int = building.on_the_way.get(kind, 0)
			_check(promised >= 0 and (promised == 0 or building.get_missing(kind) >= promised),
					"promised materials match what the site needs")
	var carried_items: int = 0
	for item: Item in sim.items:
		carried_items += 1 if item.place == Item.Place.CARRIED else 0
	var in_hands: int = 0
	for villager: Villager in sim.villagers:
		in_hands += villager.carried.size()
		_check(sim.grid.is_walkable(villager.cell), "%s stands on open ground" % villager.name)
	_check(in_hands == carried_items, "carried items are in someone's hands")


func _check(passed: bool, what: String) -> void:
	if not passed and not _reported.has(what):
		_reported[what] = true
		_failures += 1
		printerr("FAILED: ", what)
