class_name Simulation
extends RefCounted
## The whole world and its clock. It has no graphics: the view only reads from it.

const TICKS_PER_SECOND: int = 10
const MAP_SIZE: Vector2i = Vector2i(64, 44)
## Grown settlers. The first couple also brings two children.
const SETTLERS: int = 8
const STARTING_MEALS: int = 40
const LOGS_PER_TREE: int = 3
const PLAN_INTERVAL: int = 20
const RICH_SOIL_MEALS: int = 1
const RICH_SOIL_GROWTH: float = 1.15
## Trees within this distance of the store count as the village's own wood.
const WOODLAND_RADIUS: float = 16.0
## Share of a fallen building that can still be used when nobody is there to clear it.
const RUIN_SALVAGE: float = 0.6
const WEAR_INTERVAL: int = 50
## How much longer food keeps in a village with a granary.
const GRANARY_KEEPING: float = 2.0
## Chance each tick that one random tree tries to seed a neighbour.
const SEEDING_CHANCE: float = 0.012
## The village tries to store this many meals for each person.
const MEALS_WANTED_PER_PERSON: float = 9.0
const CRITICAL_MEALS_PER_PERSON: float = 1.5
const STOREHOUSE: BuildingDefinition = preload("res://data/buildings/storehouse.tres")

var run_seed: int
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var tick: int = 0
var grid: WorldGrid
## Trees and stumps, by the cell they stand on.
var trees: Dictionary[Vector2i, ForestTree] = {}
## Stumps that have not been replanted.
var stumps: Array[ForestTree] = []
var rocks: Array[Rock] = []
var bushes: Array[BerryBush] = []
var fields: Array[Field] = []
## Every log, plus food that is not in the store. Logs built into a house move there.
var items: Array[Item] = []
## Food in the storehouse, oldest first.
var larder: Array[Item] = []
var buildings: Array[Building] = []
var villagers: Array[Villager] = []
var graves: Array[Grave] = []
var storehouse: Building
var felled_tree_ids: Dictionary[int, bool] = {}
## How wet this year is. Grain likes it best around CropPlot.BEST_MOISTURE.
var moisture: float = 0.0
## Cells with rich soil, and how many better harvests they still give.
var rich_soil: Dictionary[Vector2i, int] = {}
## The player's side of the world.
var spirit: Spirit = Spirit.new()
var dangers: Dangers = Dangers.new()
var newcomers: Newcomers = Newcomers.new()
## Every village that stood here, in order. The last one is the current one.
var chapters: Array[Chapter] = []
var abandoned_tick: int = -1
## Where this village buries its dead, or (-1, -1) if nobody has died yet.
var graveyard: Vector2i = Vector2i(-1, -1)
## How many people the village thinks one field can feed. It is often wrong.
var believed_people_per_field: float
var weather: String = ""
var village_goal: String = ""
var village_reason: String = ""
var next_council_tick: int = 0
var history: Array[String] = []
var births: int = 0
## How many adults there are in each trade.
var workers: Dictionary[Villager.Job, int] = {}
## Plots sown this year, and how many of those were lost to weeds, neglect or snow.
var plots_sown: int = 0
var plots_lost: int = 0
## Share of the last harvest that was lost.
var grain_loss: float = 0.0
## How many pieces of each kind were ever made or used up.
var created: Dictionary[Item.Kind, int] = {}
var used_up: Dictionary[Item.Kind, int] = {}
var spoiled_last_year: int = 0
var character: VillageCharacter
## What the council weighed up at its last meeting, best first.
var council: Array[VillageChoice] = []
## Young people who took up a parent's trade, and those who did not.
var followed_parent: int = 0
var chose_own_way: int = 0
var deaths: Dictionary[String, int] = {}
var _next_id: int = 0
var _spoiled_this_year: int = 0
var _untimely_deaths: int = 0


## A blank world is filled in from a saved game.
func _init(seed_number: int, is_blank: bool = false) -> void:
	if is_blank:
		return
	run_seed = seed_number
	rng.seed = seed_number
	var camp: Vector2i = MapGenerator.generate(self, MAP_SIZE)
	storehouse = Building.new(take_id(), STOREHOUSE, camp - STOREHOUSE.size / 2)
	storehouse.stage = STOREHOUSE.get_stage_count()
	buildings.append(storehouse)
	grid.block(storehouse.get_rect())
	for index: int in STARTING_MEALS:
		store_item(_add_item(Item.Kind.GRAIN, -1, storehouse.get_door_cell()))
	_begin_chapter()
	character = VillageCharacter.new(rng)
	believed_people_per_field = rng.randf_range(6.0, 12.0)
	Population.create_settlers(self, SETTLERS)
	note_population()
	log_event("%d people found %s, with food for one season." % [
		villagers.size(), get_village_name()])


func step() -> void:
	if tick % Calendar.TICKS_PER_SEASON == 0:
		_start_season()
	if tick % PLAN_INTERVAL == 0 and not is_abandoned():
		VillagePlanner.update(self)
	for villager: Villager in villagers.duplicate():
		villager.live(tick)
		if villager.health <= 0.0:
			bury(villager, villager.last_harm)
		else:
			VillagerBody.act(self, villager)
	spirit.recover()
	dangers.step(self)
	newcomers.step(self)
	note_population()
	_grow_crops()
	_wear_down_buildings()
	_spread_forest()
	tick += 1


## True once nobody is left. The world goes on without them.
func is_abandoned() -> bool:
	return villagers.is_empty()


func get_village_name() -> String:
	return chapters.back().name if not chapters.is_empty() else ""


func note_population() -> void:
	chapters.back().most_people = maxi(chapters.back().most_people, villagers.size())


## Starts a new village. Its people arrive afterwards. At the same place they take over
## whatever still stands, and elsewhere the old village is given up for good.
func found_village(origin: Vector2i) -> void:
	_begin_chapter()
	abandoned_tick = -1
	character = VillageCharacter.new(rng)
	believed_people_per_field = rng.randf_range(6.0, 12.0)
	council.clear()
	next_council_tick = tick
	grain_loss = 0.0
	plots_sown = 0
	plots_lost = 0
	# They do not grieve for people they never met.
	_untimely_deaths = 0
	graveyard = Vector2i(-1, -1)
	if origin == storehouse.origin:
		if storehouse.is_ruin:
			storehouse.restore()
	else:
		_give_up_old_village()
		storehouse = Building.new(take_id(), STOREHOUSE, origin)
		storehouse.stage = STOREHOUSE.get_stage_count()
		buildings.append(storehouse)
		grid.block(storehouse.get_rect())
	for building: Building in buildings.duplicate():
		building.is_former = building.is_ruin
		if building.is_ruin:
			clear_ruin_if_empty(building)
	village_goal = "Settle in"
	village_reason = "They have only just arrived."


## Travellers bring some food of their own.
func bring_meal() -> void:
	store_item(_add_item(Item.Kind.GRAIN, -1, storehouse.get_door_cell()))


## Pulls one piece out of a ruin. It is loose again, like anything else.
func take_from_ruin(ruin: Building) -> Item:
	var item: Item = ruin.materials.pop_back()
	item.cell = ruin.get_door_cell()
	item.place = Item.Place.GROUND
	items.append(item)
	return item


## Nothing useful is left, so grass grows over the place.
func clear_ruin_if_empty(ruin: Building) -> void:
	if ruin.materials.is_empty() and ruin != storehouse:
		buildings.erase(ruin)
		grid.unblock(ruin.get_rect())


func take_id() -> int:
	_next_id += 1
	return _next_id


func log_event(text: String) -> void:
	history.append("%s: %s" % [Calendar.describe(tick), text])


# --- Forest and wood ---


func add_tree(cell: Vector2i, planted_tick: int) -> ForestTree:
	var tree: ForestTree = ForestTree.new(
			take_id(), cell, planted_tick, rng.randf_range(0.8, 1.25))
	trees[cell] = tree
	return tree


func can_tree_grow(cell: Vector2i) -> bool:
	if trees.has(cell) or not grid.is_walkable(cell):
		return false
	# Nobody keeps an empty village clear of trees.
	if _is_near_construction(cell, 0 if is_abandoned() else 2):
		return false
	for bush: BerryBush in bushes:
		if bush.cell == cell:
			return false
	for rock: Rock in rocks:
		if rock.cell == cell:
			return false
	for grave: Grave in graves:
		if grave.cell == cell:
			return false
	return true


func count_mature_trees_near_store() -> int:
	var count: int = 0
	var center: Vector2 = Vector2(storehouse.get_door_cell())
	for tree: ForestTree in trees.values():
		if (tree.get_stage(tick) == ForestTree.Stage.MATURE
				and center.distance_to(Vector2(tree.cell)) <= WOODLAND_RADIUS):
			count += 1
	return count


func fell_tree(tree: ForestTree) -> void:
	tree.felled_tick = tick
	stumps.append(tree)
	felled_tree_ids[tree.id] = true
	for index: int in LOGS_PER_TREE:
		_add_item(Item.Kind.LOG, tree.id, tree.cell)


func replant(stump: ForestTree) -> void:
	stumps.erase(stump)
	add_tree(stump.cell, tick).planted_by_villager = true


func build_in(item: Item, building: Building) -> void:
	item.place = Item.Place.IN_BUILDING
	item.claimed_by = -1
	building.materials.append(item)
	items.erase(item)


## Spends something for good, such as a log on a repair.
func use_up(item: Item) -> void:
	items.erase(item)
	used_up[item.kind] = used_up.get(item.kind, 0) + 1


## An unclaimed piece in the store, or null.
func find_stored(kind: Item.Kind) -> Item:
	for item: Item in items:
		if item.kind == kind and item.place == Item.Place.STORED and item.is_free():
			return item
	return null


## Pieces that are not built in, wherever they are.
func count_items(kind: Item.Kind) -> int:
	var count: int = 0
	for item: Item in items:
		count += 1 if item.kind == kind else 0
	return count


func count_placed(kind: Item.Kind, place: Item.Place) -> int:
	var count: int = 0
	for item: Item in items:
		count += 1 if item.kind == kind and item.place == place else 0
	return count


## Pieces that unfinished buildings still need.
func get_site_demand(kind: Item.Kind) -> int:
	var demand: int = 0
	for building: Building in buildings:
		demand += building.get_remaining(kind)
	return demand


## Loose logs plus those from trees that are being felled right now.
func get_log_supply() -> int:
	var supply: int = count_items(Item.Kind.LOG)
	for villager: Villager in villagers:
		if villager.task != null and villager.task.kind == VillagerTask.Kind.FELL_TREE:
			supply += LOGS_PER_TREE
	return supply


# --- Rock and tools ---


func add_rock(cell: Vector2i, kind: Item.Kind) -> void:
	rocks.append(Rock.new(take_id(), cell, kind))


func has_rock(kind: Item.Kind) -> bool:
	return rocks.any(func(rock: Rock) -> bool: return rock.yields == kind)


## The nearest unclaimed rock of a kind, or null.
func find_rock(from: Vector2i, kind: Item.Kind) -> Rock:
	var nearest: Rock = null
	var nearest_distance: float = INF
	for rock: Rock in rocks:
		if rock.yields != kind or not rock.is_free():
			continue
		var distance: float = Vector2(from).distance_squared_to(Vector2(rock.cell))
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = rock
	return nearest


func break_rock(rock: Rock, pieces: int) -> Array[Item]:
	var broken: Array[Item] = []
	for index: int in mini(pieces, rock.pieces_left):
		broken.append(_add_item(rock.yields, rock.id, rock.cell))
	rock.pieces_left -= broken.size()
	if rock.pieces_left <= 0:
		rocks.erase(rock)
	return broken


func create_tool(smithy: Building) -> Item:
	return _add_item(Item.Kind.TOOL, smithy.id, smithy.get_door_cell())


# --- Food ---


func add_bush(cell: Vector2i) -> void:
	bushes.append(BerryBush.new(take_id(), cell))


func pick_bush(bush: BerryBush) -> Array[Item]:
	bush.ready_tick = tick + BerryBush.RECOVERY_TICKS
	return _create_food(Item.Kind.BERRIES, bush.id, bush.cell, BerryBush.MEALS)


func lay_field(origin: Vector2i) -> void:
	var field: Field = Field.new(take_id(), origin)
	for y: int in Field.SIZE.y:
		for x: int in Field.SIZE.x:
			field.plots.append(CropPlot.new(take_id(), origin + Vector2i(x, y)))
	fields.append(field)
	log_event("The village clears ground for a field.")


## The nearest unclaimed plot at a certain stage, or null.
func find_plot(from: Vector2i, stage: CropPlot.Stage) -> CropPlot:
	var nearest: CropPlot = null
	var nearest_distance: float = INF
	for field: Field in fields:
		for plot: CropPlot in field.plots:
			if plot.stage != stage or not plot.is_free():
				continue
			var distance: float = Vector2(from).distance_squared_to(Vector2(plot.cell))
			if distance < nearest_distance:
				nearest_distance = distance
				nearest = plot
	return nearest


## The weediest unclaimed plot, or null. Nearness settles close calls.
func find_weedy_plot(from: Vector2i) -> CropPlot:
	var best: CropPlot = null
	var best_score: float = -INF
	for field: Field in fields:
		for plot: CropPlot in field.plots:
			if not plot.is_weedy() or not plot.is_free():
				continue
			var score: float = plot.weeds - Vector2(from).distance_to(Vector2(plot.cell)) * 0.03
			if score > best_score:
				best_score = score
				best = plot
	return best


func get_plot_at(cell: Vector2i) -> CropPlot:
	for field: Field in fields:
		if field.get_rect().has_point(cell):
			var place: Vector2i = cell - field.get_rect().position
			return field.plots[place.y * Field.SIZE.x + place.x]
	return null


func is_near_field(cell: Vector2i, margin: int) -> bool:
	for field: Field in fields:
		if field.get_rect().grow(margin).has_point(cell):
			return true
	return false


## How wet the ground is here: the weather, plus rain or drought from the player.
func get_wetness(cell: Vector2i) -> float:
	var wetness: float = moisture
	for use: PowerUse in spirit.get_active(tick):
		if not use.covers(cell):
			continue
		if use.definition.kind == PowerDefinition.Kind.RAIN:
			wetness += 4.0
		elif use.definition.kind == PowerDefinition.Kind.DROUGHT:
			wetness += Spirit.DROUGHT_WATER
	return wetness


## Destroys some stored meals and, with a certain chance, one other thing in the store.
func lose_stock(meals: int, goods_chance: float) -> void:
	for index: int in meals:
		var meal: Item = find_stored_meal()
		if meal != null:
			larder.erase(meal)
	if rng.randf() >= goods_chance:
		return
	for item: Item in items:
		if item.place == Item.Place.STORED and item.is_free():
			use_up(item)
			return


## True when the village sowed more than its farmers could look after.
func lost_much_grain() -> bool:
	return grain_loss > 0.2


func cut_plot(plot: CropPlot) -> Array[Item]:
	var meals: int = get_plot_meals(plot)
	plot.clear()
	if rich_soil.has(plot.cell):
		rich_soil[plot.cell] -= 1
		if rich_soil[plot.cell] <= 0:
			rich_soil.erase(plot.cell)
	return _create_food(Item.Kind.GRAIN, plot.id, plot.cell, meals)


## How much a ripe plot gives.
func get_plot_meals(plot: CropPlot) -> int:
	return roundi(CropPlot.get_meals(plot.get_average_moisture())) + (
			RICH_SOIL_MEALS if rich_soil.has(plot.cell) else 0)


func count_flood_marks(rect: Rect2i) -> int:
	var count: int = 0
	for cell: Vector2i in dangers.flood.marks:
		count += 1 if rect.has_point(cell) else 0
	return count


func count_rich_soil(rect: Rect2i) -> int:
	var count: int = 0
	for cell: Vector2i in rich_soil:
		count += 1 if rect.has_point(cell) else 0
	return count


## Grain can be sown until early summer. Later it would not ripen in time.
func is_sowing_time() -> bool:
	var season: Calendar.Season = Calendar.get_season(tick)
	if season == Calendar.Season.SPRING:
		return true
	return season == Calendar.Season.SUMMER and Calendar.get_season_progress(tick) < 0.2


## The oldest unclaimed meal in the store, or null.
func find_stored_meal() -> Item:
	for item: Item in larder:
		if item.is_free():
			return item
	return null


## Puts something a villager carried into the storehouse.
func store_item(item: Item) -> void:
	item.place = Item.Place.STORED
	item.claimed_by = -1
	if item.is_food():
		items.erase(item)
		larder.append(item)


func eat(villager: Villager, meal: Item) -> void:
	villager.eat_meal()
	if meal.place == Item.Place.STORED:
		larder.erase(meal)
	else:
		items.erase(meal)


## From 0 for an empty store to 1 for as much food as the village wants.
func get_store_fullness() -> float:
	return larder.size() / maxf(villagers.size() * MEALS_WANTED_PER_PERSON, 1.0)


func is_food_critical() -> bool:
	return larder.size() < villagers.size() * CRITICAL_MEALS_PER_PERSON


# --- People and buildings ---


func count_workers() -> void:
	workers.clear()
	for villager: Villager in villagers:
		workers[villager.job] = workers.get(villager.job, 0) + 1


func is_empty_home(building: Building) -> bool:
	for villager: Villager in villagers:
		if villager.home == building:
			return false
	return true


func get_adults() -> Array[Villager]:
	return villagers.filter(func(villager: Villager) -> bool: return villager.is_adult(tick))


## Removes someone who died and marks a grave. What they carried drops to the ground.
func bury(villager: Villager, cause: String) -> void:
	VillagerBody.abandon(villager)
	villagers.erase(villager)
	count_workers()
	if villager.partner != null:
		villager.partner.partner = null
	deaths[cause] = deaths.get(cause, 0) + 1
	if cause != "old age":
		_untimely_deaths += 1
	graves.append(Grave.new(villager, cause, _find_grave_cell(), tick))
	log_event("%s dies of %s, aged %d." % [villager.name, cause, villager.get_age(tick)])
	if is_abandoned():
		abandoned_tick = tick
		chapters.back().end_year = Calendar.get_year(tick)
		chapters.back().ending = "The last one, %s, died of %s." % [villager.name, cause]
		village_goal = "Nobody is left"
		village_reason = "The last villager died of %s." % cause
		log_event("%s stands empty." % get_village_name())


func has_room(home: Building) -> bool:
	var residents: int = 0
	for villager: Villager in villagers:
		if villager.home == home:
			residents += 1
	return residents < home.definition.residents


func place_building(definition: BuildingDefinition, origin: Vector2i) -> void:
	var building: Building = Building.new(take_id(), definition, origin)
	building.wear_rate = rng.randf_range(0.8, 1.3)
	buildings.append(building)
	grid.block(building.get_rect())


func finish_stage(building: Building) -> void:
	if building.is_complete():
		log_event("The %s is finished." % building.definition.display_name.to_lower())


## True if there is one, finished or still being built.
func has_building(definition: BuildingDefinition) -> bool:
	return buildings.any(func(building: Building) -> bool:
			return building.definition == definition and not building.is_ruin)


## A finished building of one kind, or null.
func find_building(definition: BuildingDefinition) -> Building:
	for building: Building in buildings:
		if building.definition == definition and building.is_complete():
			return building
	return null


## Finished buildings of one kind.
func count_buildings(definition_id: StringName) -> int:
	var count: int = 0
	for building: Building in buildings:
		if building.is_complete() and building.definition.id == definition_id:
			count += 1
	return count


## A site needs clear ground and a free border, so that no way is ever cut off.
func is_site_free(rect: Rect2i) -> bool:
	var border: Rect2i = rect.grow(1)
	if border.intersects(storehouse.get_rect().grow_individual(3, 0, 2, 0)):
		# The stock is piled up on both sides of the storehouse.
		return false
	for field: Field in fields:
		if field.get_rect().intersects(border):
			return false
	for y: int in range(border.position.y, border.end.y):
		for x: int in range(border.position.x, border.end.x):
			var cell: Vector2i = Vector2i(x, y)
			if not grid.is_walkable(cell) or not grid.is_reachable(cell):
				return false
			if rect.has_point(cell) and trees.has(cell):
				return false
	for bush: BerryBush in bushes:
		if rect.has_point(bush.cell):
			return false
	for rock: Rock in rocks:
		if border.has_point(rock.cell):
			return false
	for grave: Grave in graves:
		if rect.has_point(grave.cell):
			return false
	for item: Item in items:
		if item.place == Item.Place.GROUND and rect.has_point(item.cell):
			return false
	for villager: Villager in villagers:
		# Nobody may be walled in, including someone about to step onto the site.
		if rect.has_point(villager.cell):
			return false
		if villager.is_moving() and rect.has_point(villager.path[0]):
			return false
	return true


## A number that is the same only when two worlds are the same.
func get_fingerprint() -> int:
	var parts: Array = [tick, rng.state, history.size(), graves.size(), spirit.strength,
			dangers.fire.flames.size(), dangers.flood.level, dangers.wolves.pack.size(),
			chapters.size(), newcomers.band.members.size() if newcomers.band != null else 0]
	for villager: Villager in villagers:
		parts.append_array([villager.name, villager.cell, villager.hunger, villager.health,
			villager.awe, villager.opinion])
	for tree: ForestTree in trees.values():
		parts.append_array([tree.id, tree.cell, tree.planted_tick, tree.felled_tick])
	for building: Building in buildings:
		parts.append_array([building.origin, building.stage, building.work_done, building.condition])
	for item: Item in items + larder:
		parts.append_array([item.kind, item.source_id, item.place, item.cell])
	return parts.hash()


func _start_season() -> void:
	match Calendar.get_season(tick):
		Calendar.Season.SPRING:
			_choose_weather()
		Calendar.Season.WINTER:
			for field: Field in fields:
				for plot: CropPlot in field.plots:
					if plot.stage != CropPlot.Stage.BARE:
						plots_lost += 1
					plot.clear()
			grain_loss = float(plots_lost) / maxi(plots_sown, 1)
			if lost_much_grain():
				log_event("%d of %d sown plots were lost." % [plots_lost, plots_sown])
			plots_sown = 0
			plots_lost = 0
			spoiled_last_year = _spoiled_this_year
			_spoiled_this_year = 0
	_spoil_food()
	newcomers.start_season(self)
	if is_abandoned():
		_overgrow()
		return
	note_population()
	if tick > 0:
		var change: String = character.live_through_season(
				rng, is_food_critical(), get_store_fullness() > 0.5, _untimely_deaths)
		_untimely_deaths = 0
		if not change.is_empty():
			log_event(change)
		Faith.live_through_season(self)
		Population.update_season(self)
		if is_abandoned():
			return
	dangers.start_season(self)
	VillagePlanner.plan_season(self)


## Each year has its own weather, and the harvest follows from it.
func _choose_weather() -> void:
	var rain: float = rng.randfn(0.0, 1.0)
	if rain < -0.8:
		weather = "Dry"
		moisture = -2.0
	elif rain > 1.2:
		weather = "Wet and cold"
		moisture = 3.0
	elif rain > 0.4:
		weather = "Mild"
		moisture = 1.0
	else:
		weather = "Ordinary"
		moisture = 0.0


func _grow_crops() -> void:
	spirit.act_on_fields(self)
	if Calendar.get_season(tick) == Calendar.Season.WINTER:
		return
	for field: Field in fields:
		for plot: CropPlot in field.plots:
			# Weeds do not spread evenly, so every plot needs care at a different time.
			var weed_rate: float = 0.7 + plot.id % 7 * 0.1
			var richness: float = RICH_SOIL_GROWTH if rich_soil.has(plot.cell) else 1.0
			if plot.grow(moisture, weed_rate, richness):
				plots_lost += 1


func _wear_down_buildings() -> void:
	if tick % WEAR_INTERVAL != 0:
		return
	for building: Building in buildings:
		if not building.is_complete():
			continue
		var is_neglected: bool = is_abandoned() or (
				building.definition.residents > 0 and is_empty_home(building))
		building.wear_down(WEAR_INTERVAL, is_neglected)
		if building.condition <= 0.0 and (building != storehouse or is_abandoned()):
			collapse(building, "A neglected %s collapses." % building.definition.display_name.to_lower())


func collapse(building: Building, text: String) -> void:
	for item: Item in building.collapse(RUIN_SALVAGE if is_abandoned() else 0.0):
		used_up[item.kind] = used_up.get(item.kind, 0) + 1
	for villager: Villager in villagers:
		if villager.home == building:
			villager.home = null
	if building == storehouse:
		_scatter_stock()
	log_event(text)


## What lay in the storehouse ends up in the open beside it.
func _scatter_stock() -> void:
	for meal: Item in larder:
		items.append(meal)
	larder.clear()
	for item: Item in items:
		if item.place == Item.Place.STORED:
			item.place = Item.Place.GROUND
			item.cell = storehouse.get_door_cell()


func _begin_chapter() -> void:
	var names: Array[String] = Chapter.NAMES.duplicate()
	for chapter: Chapter in chapters:
		names.erase(chapter.name)
	if names.is_empty():
		names = Chapter.NAMES
	var chapter: Chapter = Chapter.new(
			names[rng.randi_range(0, names.size() - 1)], Calendar.get_year(tick))
	chapter.first_event = history.size()
	chapters.append(chapter)


## Without people the fields go wild after a year, and the forest may take them back.
func _overgrow() -> void:
	if fields.is_empty() or tick - abandoned_tick < Calendar.TICKS_PER_YEAR:
		return
	fields.clear()
	log_event("Grass grows over the fields of %s." % get_village_name())


func _give_up_old_village() -> void:
	for building: Building in buildings:
		if not building.is_ruin:
			for item: Item in building.collapse(RUIN_SALVAGE):
				used_up[item.kind] = used_up.get(item.kind, 0) + 1
	_scatter_stock()
	fields.clear()


func _spoil_food() -> void:
	var had: int = larder.size()
	var keeping: float = GRANARY_KEEPING if find_building(VillageCouncil.GRANARY) != null else 1.0
	larder = larder.filter(func(item: Item) -> bool:
			return not item.is_free() or not item.is_spoiled(tick, keeping))
	var spoiled: int = had - larder.size()
	_spoiled_this_year += spoiled
	if spoiled >= 25:
		log_event("%d meals have spoiled." % spoiled)


func _create_food(kind: Item.Kind, source: int, cell: Vector2i, amount: int) -> Array[Item]:
	var food: Array[Item] = []
	for index: int in amount:
		food.append(_add_item(kind, source, cell))
	return food


func _add_item(kind: Item.Kind, source: int, cell: Vector2i) -> Item:
	var item: Item = Item.new(kind, source, cell, tick)
	items.append(item)
	created[kind] = created.get(kind, 0) + 1
	return item


## Graves lie in rows a little away from the storehouse.
func _find_grave_cell() -> Vector2i:
	var taken: Dictionary[Vector2i, bool] = {}
	for grave: Grave in graves:
		taken[grave.cell] = true
	for bush: BerryBush in bushes:
		taken[bush.cell] = true
	for rock: Rock in rocks:
		taken[rock.cell] = true
	if graveyard == Vector2i(-1, -1):
		graveyard = storehouse.get_door_cell() + Vector2i(rng.randi_range(-9, 9), 9)
	var start: Vector2i = graveyard
	for radius: int in range(0, 20):
		for y: int in range(-radius, radius + 1):
			for x: int in range(-radius, radius + 1):
				var cell: Vector2i = start + Vector2i(x, y)
				if taken.has(cell) or trees.has(cell) or not grid.is_walkable(cell):
					continue
				if not _is_near_construction(cell, 1):
					return cell
	return storehouse.get_door_cell()


func _is_near_construction(cell: Vector2i, margin: int) -> bool:
	for building: Building in buildings:
		if building.get_rect().grow(margin).has_point(cell):
			return true
	for field: Field in fields:
		if field.get_rect().grow(margin).has_point(cell):
			return true
	return false


func _spread_forest() -> void:
	if trees.is_empty() or rng.randf() >= SEEDING_CHANCE:
		return
	var parent: ForestTree = trees.values()[rng.randi_range(0, trees.size() - 1)]
	var cell: Vector2i = parent.cell + Vector2i(rng.randi_range(-2, 2), rng.randi_range(-2, 2))
	if parent.get_stage(tick) == ForestTree.Stage.MATURE and can_tree_grow(cell):
		add_tree(cell, tick)
