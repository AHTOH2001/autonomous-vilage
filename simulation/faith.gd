class_name Faith
extends RefCounted
## What people make of the spirit. Each person decides for themselves whether a strange
## event was luck, and what they feel about whoever sent it. Talk spreads both.

## People this many cells outside the affected area still see it.
const SIGHT: float = 9.0
const AWE_FROM_WONDER: float = 0.28
const AWE_FROM_DOUBT: float = 0.04
## Each season some of the wonder and of the feelings fade, so people can forgive.
const AWE_KEPT: float = 0.97
const OPINION_KEPT: float = 0.96
## How far one season of talk moves someone towards what the others think.
const TALK: float = 0.15
## Believers who go hungry ask why the spirit let it happen.
const HUNGER_DOUBT: float = 0.1
const DISASTER_DOUBT: float = 0.1
## Children take over most of what their parents believe.
const INHERITED: float = 0.8
## How much trust makes a village careless with its fields, and how much fear makes it hoard.
const EFFECT_ON_FARMING: float = 0.35
## A village acts on its belief together from this strength.
const SHARED_BELIEF: float = 0.06
const MEMORIES: int = 2
const PRAYER_PAUSE: int = Calendar.TICKS_PER_SEASON / 2
const PRAYER_TICKS: int = 60


static func witness(sim: Simulation, use: PowerUse, benefit: float) -> void:
	var saw: int = 0
	var believed: int = 0
	for villager: Villager in sim.villagers:
		if villager.get_age(sim.tick) < Villager.SELF_RELIANT_AGE:
			continue
		var distance: float = Vector2(use.cell).distance_to(Vector2(villager.cell))
		if distance > use.definition.radius + SIGHT:
			continue
		saw += 1
		villager.noticed_tick = sim.tick
		var chance: float = (
				villager.superstition * 0.5 + villager.awe * 0.5 + use.definition.strangeness)
		if sim.rng.randf() >= chance:
			villager.awe = minf(villager.awe + AWE_FROM_DOUBT, 1.0)
			villager.noticed_feeling = 0.0
			_remember(sim, villager, "Took the %s for chance" % use.definition.spoken_name)
			continue
		believed += 1
		villager.awe = minf(villager.awe + AWE_FROM_WONDER, 1.0)
		# Strong feelings are hard to push further in the same direction.
		var room: float = 1.0 - maxf(villager.opinion * signf(benefit), 0.0)
		villager.opinion = clampf(villager.opinion + benefit * room, -1.0, 1.0)
		villager.noticed_feeling = benefit
		_remember(sim, villager, "%s the %s" % [_get_feeling(benefit), use.definition.spoken_name])
	if saw == 0:
		sim.log_event("Nobody saw the %s." % use.definition.spoken_name)
	elif believed == 0:
		sim.log_event("%s saw the %s and took it for chance." % [
			_count_people(saw), use.definition.spoken_name])
	else:
		sim.log_event("%s saw the %s. %d of them think someone sent it." % [
			_count_people(saw), use.definition.spoken_name, believed])


## People talk, forget a little, and blame the spirit for hunger.
static func live_through_season(sim: Simulation) -> void:
	var awe: float = get_awe(sim)
	if awe <= 0.0:
		return
	var opinion: float = get_opinion(sim)
	var is_hungry: bool = sim.is_food_critical()
	for villager: Villager in sim.villagers:
		villager.awe = lerpf(villager.awe, awe, TALK) * AWE_KEPT
		villager.opinion = lerpf(villager.opinion, opinion, TALK) * OPINION_KEPT
		if is_hungry and villager.opinion > 0.0:
			villager.opinion = maxf(villager.opinion - HUNGER_DOUBT * villager.awe * 2.0, -0.1)
	if is_hungry and awe > 0.3 and opinion > 0.15:
		sim.log_event("The store is empty, and people ask why the spirit lets them go hungry.")


## Believers wonder why the spirit let a disaster happen.
static func blame(sim: Simulation, what: String) -> void:
	if get_awe(sim) < 0.25:
		return
	for villager: Villager in sim.villagers:
		villager.opinion = maxf(villager.opinion - DISASTER_DOUBT * villager.awe, -1.0)
	sim.log_event("People wonder whether the spirit sent the %s." % what)


static func inherit(child: Villager) -> void:
	child.awe = (child.parents[0].awe + child.parents[1].awe) / 2.0 * INHERITED
	child.opinion = (child.parents[0].opinion + child.parents[1].opinion) / 2.0 * INHERITED
	child.superstition = (child.parents[0].superstition + child.parents[1].superstition) / 2.0


## From 0 when nobody suspects a spirit to 1 when everyone is sure.
static func get_awe(sim: Simulation) -> float:
	var total: float = 0.0
	for villager: Villager in sim.villagers:
		total += villager.awe
	return total / maxi(sim.villagers.size(), 1)


## From -1 for fear to 1 for trust. Those who believe more count for more.
static func get_opinion(sim: Simulation) -> float:
	var total: float = 0.0
	var weight: float = 0.0
	for villager: Villager in sim.villagers:
		total += villager.opinion * villager.awe
		weight += villager.awe
	return total / weight if weight > 0.0 else 0.0


## How strongly belief moves the village, from -1 out of fear to 1 out of trust.
static func get_pull(sim: Simulation) -> float:
	return get_awe(sim) * get_opinion(sim)


static func get_farming_factor(sim: Simulation) -> float:
	return 1.0 - EFFECT_ON_FARMING * get_pull(sim)


static func add_shrine_to_council(sim: Simulation, choices: Array[VillageCouncil.Choice]) -> void:
	var pull: float = get_pull(sim)
	if absf(pull) < SHARED_BELIEF or sim.has_building(VillageCouncil.SHRINE):
		return
	var reason: String = "They want to thank whoever helps them." if pull > 0.0 else (
			"They hope to calm whoever harms them.")
	VillageCouncil.add_choice(
			sim, choices, VillageCouncil.SHRINE, reason, 0.4 + 1.2 * absf(pull))


static func consider_prayer(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	if villager.is_hungry() or sim.is_food_critical():
		return
	if sim.tick - villager.last_prayer_tick < PRAYER_PAUSE:
		return
	var devotion: float = villager.awe * absf(villager.opinion)
	var shrine: Building = sim.find_building(VillageCouncil.SHRINE)
	if shrine == null or devotion < SHARED_BELIEF:
		return
	var option: VillagerTask = VillagerTask.new(
			VillagerTask.Kind.PRAY, 0.3 + devotion,
			"Give thanks at the shrine" if villager.opinion > 0.0 else "Plead at the shrine",
			"They are grateful to the spirit." if villager.opinion > 0.0
			else "They are afraid of the spirit and hope to calm it.")
	option.building = shrine
	options.append(option)


static func pray(sim: Simulation, villager: Villager) -> void:
	if villager.task.step == 0:
		VillagerBody.go_to(sim, villager, villager.task.building.get_door_cell())
	elif not villager.task.building.is_complete():
		VillagerBody.abandon(villager)
	elif VillagerBody.work(sim, villager, PRAYER_TICKS):
		villager.last_prayer_tick = sim.tick
		sim.spirit.receive_prayer()
		VillagerBody.finish(villager)


static func _get_feeling(benefit: float) -> String:
	if benefit >= 0.2:
		return "Was thankful for"
	if benefit > -0.05:
		return "Wondered about"
	return "Was upset by" if benefit > -0.3 else "Was horrified by"


static func _remember(sim: Simulation, villager: Villager, what: String) -> void:
	villager.memories.push_front("%s in year %d" % [what, Calendar.get_year(sim.tick)])
	if villager.memories.size() > MEMORIES:
		villager.memories.pop_back()


static func _count_people(amount: int) -> String:
	return "1 person" if amount == 1 else "%d people" % amount
