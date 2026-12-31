class_name Newcomers
extends RefCounted
## Brings wandering groups. They ask a living village for a place, and search the ruins
## of a dead one before they settle there or move on.

## Something worth looking at happened.
signal noticed(text: String, cell: Vector2i)

const VISIT_CHANCE: float = 0.06
const SMALL_VILLAGE: int = 6
## Word of empty land spreads, so the chance grows with each year it lies empty.
const EMPTY_CHANCE: float = 0.1
const EMPTY_CHANCE_PER_YEAR: float = 0.08
const MAX_EMPTY_CHANCE: float = 0.45
const SCAVENGE_TICKS: int = 450
const MEALS_PER_TRAVELLER: int = 3
const WELCOME_FROM: float = 0.5
const SETTLE_FROM: float = 0.5
## What one traveller can carry away from a ruin.
const LOOT_PIECES: int = 2
const LOOT_MEALS: int = 4
## New camps keep this far from the old one.
const CAMP_DISTANCE: float = 18.0

var band: Band
var joined: int = 0
var turned_away: int = 0


func start_season(sim: Simulation) -> void:
	if band != null or Calendar.get_season(sim.tick) == Calendar.Season.WINTER:
		return
	var chance: float = VISIT_CHANCE
	if sim.is_abandoned():
		var years: float = float(sim.tick - sim.abandoned_tick) / Calendar.TICKS_PER_YEAR
		if years < 0.5:
			return
		chance = minf(EMPTY_CHANCE + EMPTY_CHANCE_PER_YEAR * years, MAX_EMPTY_CHANCE)
	elif sim.tick < Calendar.TICKS_PER_YEAR * 2:
		return
	if sim.rng.randf() < chance:
		come(sim)


func come(sim: Simulation) -> void:
	var entry: Vector2i = _find_entry(sim)
	if entry == Vector2i(-1, -1):
		return
	var is_empty: bool = sim.is_abandoned()
	band = Band.new(entry, sim.storehouse.get_door_cell())
	if is_empty:
		band.members = Population.create_band(sim, sim.rng.randi_range(6, 9), entry, true)
		band.reason = "They heard of an empty village and hope to find something useful."
	else:
		band.members = Population.create_band(sim, sim.rng.randi_range(2, 4), entry, false)
		band.reason = "They are looking for a place to live."
	_tell(sim, "%d travellers arrive at the ruins of %s." % [band.members.size(), sim.get_village_name()]
			if is_empty else "%d travellers come and ask for a home." % band.members.size(), entry)
	for traveller: Villager in band.members:
		_send(sim, traveller, band.target)


func step(sim: Simulation) -> void:
	if band == null:
		return
	for traveller: Villager in band.members:
		if traveller.is_moving():
			VillagerBody.walk(sim, traveller)
	if sim.tick % 10 != 0:
		return
	match band.state:
		Band.State.ARRIVING:
			if _is_everyone_still():
				_arrive(sim)
		Band.State.SCAVENGING:
			_scavenge(sim)
		Band.State.LEAVING:
			if _is_everyone_still():
				band = null


func _arrive(sim: Simulation) -> void:
	if sim.is_abandoned():
		band.state = Band.State.SCAVENGING
		band.scavenge_until = sim.tick + SCAVENGE_TICKS
		band.reason = "They search the ruins and think about staying."
		return
	var welcome: VillageChoice = weigh_welcome(sim)
	if welcome.score >= WELCOME_FROM:
		_join(sim, welcome.reason)
	else:
		turned_away += band.members.size()
		_leave(sim, "%s turns the travellers away. %s" % [sim.get_village_name(), welcome.reason])


## How the village feels about taking the travellers in, and the main reason.
func weigh_welcome(sim: Simulation) -> VillageChoice:
	var prudence: float = sim.character.values[VillageCharacter.Value.PRUDENCE]
	var score: float = 0.6 + 0.5 * (sim.get_store_fullness() - 0.5) - 0.1 * prudence
	var reason: String = "There is food enough to share." if score >= WELCOME_FROM else (
			"People fear for their own food.")
	if sim.get_adults().size() < SMALL_VILLAGE:
		score += 0.35
		reason = "So few people are left that every hand counts."
	if sim.is_food_critical():
		score -= 0.3
		reason = "The store is nearly empty."
	score += sim.rng.randf_range(-VillageCouncil.MISJUDGEMENT, VillageCouncil.MISJUDGEMENT)
	var is_welcome: bool = score >= WELCOME_FROM
	if is_welcome and sim.is_food_critical():
		reason = "They are desperate for more hands."
	elif not is_welcome and not sim.is_food_critical():
		reason = "People fear for their own food."
	return VillageChoice.new(null, reason, score)


func _join(sim: Simulation, reason: String) -> void:
	var names: Array[String] = []
	for traveller: Villager in band.members:
		names.append(traveller.name)
		joined += 1
		traveller.follows = null
		if traveller.job != Villager.Job.CHILD:
			traveller.job_reason = "Brought the trade from elsewhere"
		_move_in(sim, traveller)
	_tell(sim, "%s takes in %s. %s" % [
		sim.get_village_name(), _join_names(names), reason], band.target)
	band = null
	TradePlanner.update(sim)


## Travellers become villagers and put the food they carried into the store.
static func _move_in(sim: Simulation, traveller: Villager) -> void:
	traveller.path.clear()
	traveller.move_progress = 0.0
	sim.villagers.append(traveller)
	for index: int in MEALS_PER_TRAVELLER:
		sim.bring_meal()


func _scavenge(sim: Simulation) -> void:
	for traveller: Villager in band.members:
		if traveller.is_moving() or sim.rng.randf() > 0.12:
			continue
		var building: Building = sim.buildings[sim.rng.randi_range(0, sim.buildings.size() - 1)]
		_send(sim, traveller, building.get_door_cell())
	if sim.tick < band.scavenge_until:
		return
	var choice: VillageChoice = weigh_settling(sim)
	if choice.score >= SETTLE_FROM:
		_settle(sim, choice.reason)
	else:
		_loot(sim)
		_leave(sim, "The travellers take what they can carry and move on. %s" % choice.reason)


func weigh_settling(sim: Simulation) -> VillageChoice:
	var bushes: int = 0
	for bush: BerryBush in sim.bushes:
		if Vector2(bush.cell).distance_to(Vector2(sim.storehouse.origin)) < 18.0:
			bushes += 1
	var useful: int = sim.larder.size() / 4
	for building: Building in sim.buildings:
		useful += building.materials.size()
	var superstition: float = 0.0
	for traveller: Villager in band.members:
		superstition += traveller.superstition / band.members.size()
	var gifts: float = minf(bushes / 26.0, 1.0) * 0.4 + minf(useful / 30.0, 1.0) * 0.3
	var fear: float = minf(sim.graves.size() * 0.015, 0.35) * superstition * 1.5
	var score: float = 0.4 + gifts - fear + sim.rng.randf_range(-0.2, 0.2)
	if score >= SETTLE_FROM:
		return VillageChoice.new(null, "The land and the ruins have enough to offer.", score)
	return VillageChoice.new(null, "So many graves frighten them." if fear > 0.2
			else "They found too little here.", score)


func _settle(sim: Simulation, reason: String) -> void:
	var old_name: String = sim.get_village_name()
	var place: Vector2i = sim.storehouse.origin
	# A storehouse that still stands is worth staying for.
	if sim.storehouse.is_ruin and sim.rng.randf() < 0.5:
		var camp: Vector2i = _find_camp(sim)
		if camp != Vector2i(-1, -1):
			place = camp
	var settlers: Array[Villager] = band.members
	band = null
	var is_same_place: bool = place == sim.storehouse.origin
	sim.found_village(place)
	for settler: Villager in settlers:
		if settler.is_adult(sim.tick):
			# They plan their trades anew.
			settler.job = Villager.Job.CHILD
		_move_in(sim, settler)
		_send(sim, settler, sim.storehouse.get_door_cell())
	sim.note_population()
	TradePlanner.update(sim)
	var where: String = "among the ruins of %s" % old_name if is_same_place else (
			"at a new place, away from the ruins of %s" % old_name)
	_tell(sim, "%d travellers found %s %s. %s" % [
		settlers.size(), sim.get_village_name(), where, reason], place)


## They leave with tools, food and what they can pull out of the ruins.
func _loot(sim: Simulation) -> void:
	for traveller: Villager in band.members:
		var item: Item = sim.find_stored(Item.Kind.TOOL)
		if item != null:
			sim.use_up(item)
			traveller.tool_life = Villager.TOOL_LIFE
		for index: int in mini(LOOT_MEALS, sim.larder.size()):
			sim.larder.pop_front()
		var taken: int = 0
		for building: Building in sim.buildings:
			while building.is_ruin and taken < LOOT_PIECES and not building.materials.is_empty():
				sim.use_up(sim.take_from_ruin(building))
				taken += 1


func _leave(sim: Simulation, text: String) -> void:
	_tell(sim, text, band.members[0].cell)
	band.state = Band.State.LEAVING
	band.reason = "They look for a better place."
	for traveller: Villager in band.members:
		_send(sim, traveller, band.entry)


func _is_everyone_still() -> bool:
	return not band.members.any(func(traveller: Villager) -> bool: return traveller.is_moving())


func _tell(sim: Simulation, text: String, cell: Vector2i) -> void:
	sim.log_event(text)
	noticed.emit(text, cell)


static func _send(sim: Simulation, traveller: Villager, target: Vector2i) -> void:
	traveller.path = sim.grid.find_path(traveller.cell, target)
	traveller.destination = target
	traveller.move_progress = 0.0


static func _join_names(names: Array[String]) -> String:
	if names.size() == 1:
		return names[0]
	return "%s and %s" % [", ".join(names.slice(0, -1)), names.back()]


## A cell at the edge of the map from which people can walk in.
static func _find_entry(sim: Simulation) -> Vector2i:
	var size: Vector2i = sim.grid.size
	for attempt: int in 200:
		var cell: Vector2i = Vector2i(
				sim.rng.randi_range(0, size.x - 1), sim.rng.randi_range(0, size.y - 1))
		match sim.rng.randi_range(0, 3):
			0:
				cell.x = 0
			1:
				cell.x = size.x - 1
			2:
				cell.y = 0
			_:
				cell.y = size.y - 1
		if sim.grid.is_reachable(cell) and sim.grid.is_walkable(cell):
			return cell
	return Vector2i(-1, -1)


## Room for a camp far enough from the old one, with berries nearby if possible.
static func _find_camp(sim: Simulation) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	var best_score: float = -INF
	for attempt: int in 150:
		var origin: Vector2i = Vector2i(
				sim.rng.randi_range(6, sim.grid.size.x - 8), sim.rng.randi_range(6, sim.grid.size.y - 8))
		var distance: float = Vector2(origin).distance_to(Vector2(sim.storehouse.origin))
		if distance < CAMP_DISTANCE:
			continue
		if not sim.is_site_free(Rect2i(origin, Simulation.STOREHOUSE.size)):
			continue
		var score: float = sim.rng.randf() * 3.0
		for bush: BerryBush in sim.bushes:
			if Vector2(bush.cell).distance_to(Vector2(origin)) < 14.0:
				score += 1.0
		for y: int in range(-5, 7):
			for x: int in range(-5, 8):
				if not sim.grid.is_walkable(origin + Vector2i(x, y)):
					score -= 0.2
		if score > best_score:
			best_score = score
			best = origin
	return best
