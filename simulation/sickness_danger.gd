class_name SicknessDanger
extends RefCounted
## Sickness breaks out where people are crowded, hungry, homeless or recently flooded.
## It passes between people who are close together. The family nurses the sick.

const INTERVAL: int = 50
const BASE_CHANCE: float = 0.005
const CATCH_CHANCE: float = 0.075
const CONTACT: float = 2.0
const IMMUNE_TICKS: int = Calendar.TICKS_PER_YEAR * 4
const HEALTH_LOSS: float = 1.0 / 750.0
## Rest and care make a sickness milder and shorter.
const REST_FACTOR: float = 0.55
const CARE_TICKS: int = 50
const CARE_EFFECT: int = 180

## How dangerous the current sickness is. 1 is average.
var severity: float = 1.0
var _deaths_at_start: int = 0
var _is_spreading: bool = false


func count_sick(sim: Simulation) -> int:
	var count: int = 0
	for villager: Villager in sim.villagers:
		count += 1 if villager.is_sick() else 0
	return count


func update(sim: Simulation) -> void:
	_weaken(sim)
	if sim.tick % INTERVAL != 0 or sim.is_abandoned():
		return
	if count_sick(sim) > 0:
		_spread(sim)
		return
	if _is_spreading:
		_is_spreading = false
		var died: int = sim.deaths.get("sickness", 0) - _deaths_at_start
		sim.log_event("The sickness is over. It killed %d." % died if died > 0
				else "The sickness is over, and everyone lived.")
		if died > 0:
			Faith.blame(sim, "sickness")
	var risks: Dictionary[String, float] = get_risks(sim)
	var total: float = 0.0
	var main_cause: String = risks.keys()[0]
	for cause: String in risks:
		total += risks[cause]
		if risks[cause] > risks[main_cause]:
			main_cause = cause
	if sim.rng.randf() < total * BASE_CHANCE:
		start(sim, "Sickness breaks out. %s" % main_cause)


func start(sim: Simulation, text: String) -> void:
	var weakest: Villager = null
	for villager: Villager in sim.villagers:
		if villager.immune_until <= sim.tick and (weakest == null or villager.health < weakest.health):
			weakest = villager
	if weakest == null:
		return
	severity = sim.rng.randf_range(0.5, 1.6)
	_deaths_at_start = sim.deaths.get("sickness", 0)
	_is_spreading = true
	_infect(sim, weakest)
	sim.dangers.report(sim, "sickness", text, weakest.cell)


## What makes an outbreak likely now, with how much each cause adds.
func get_risks(sim: Simulation) -> Dictionary[String, float]:
	var people: float = maxi(sim.villagers.size(), 1)
	var homeless: int = 0
	var weak: int = 0
	for villager: Villager in sim.villagers:
		homeless += 1 if villager.home == null else 0
		weak += 1 if villager.health < 0.7 else 0
	return {
		"Many people live close together.": clampf((people - 8.0) / 25.0, 0.0, 0.8),
		"Too many people sleep outside.": homeless / people * 0.6,
		"Hunger has made people weak.": weak / people * 1.2,
		"The flood fouled the water.":
				0.8 if sim.tick - sim.dangers.flood.last_flood_tick < Calendar.TICKS_PER_SEASON else 0.0,
		"It is a cold winter.":
				0.25 if Calendar.get_season(sim.tick) == Calendar.Season.WINTER else 0.0,
	}


func add_options(sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	if villager.is_sick():
		options.append(VillagerTask.new(
				VillagerTask.Kind.REST, 1.9, "Rest and recover", "They are sick and feel weak."))
		return
	if not villager.is_adult(sim.tick):
		return
	for other: Villager in sim.villagers:
		if not other.is_sick() or other == villager or not other.care.is_free():
			continue
		var is_close: bool = other == villager.partner or villager.is_family_of(other)
		var option: VillagerTask = VillagerTask.new(
				VillagerTask.Kind.CARE,
				(1.15 if is_close else 0.7 * villager.helpfulness + 0.1)
						- VillagerMind.get_travel_cost(villager.cell, other.cell),
				"Care for %s" % other.name,
				"%s is sick and needs help." % other.name)
		option.patient = other
		option.claims.append(other.care)
		options.append(option)


static func care_for(sim: Simulation, villager: Villager) -> void:
	var patient: Villager = villager.task.patient
	if not patient.is_sick() or patient.health <= 0.0:
		VillagerBody.finish(villager)
	elif villager.task.step == 0:
		VillagerBody.go_to(sim, villager, patient.cell, true)
	elif VillagerBody.work(sim, villager, CARE_TICKS):
		patient.sick_ticks = maxi(patient.sick_ticks - CARE_EFFECT, 1)
		VillagerBody.finish(villager)


func _weaken(sim: Simulation) -> void:
	for villager: Villager in sim.villagers:
		if not villager.is_sick():
			continue
		villager.sick_ticks -= Dangers.INTERVAL
		if villager.sick_ticks <= 0:
			villager.sick_ticks = 0
			villager.immune_until = sim.tick + IMMUNE_TICKS
			continue
		var loss: float = HEALTH_LOSS * Dangers.INTERVAL * severity / villager.toughness
		if villager.task != null and villager.task.kind == VillagerTask.Kind.REST:
			loss *= REST_FACTOR
		villager.hurt(loss, "sickness")


func _spread(sim: Simulation) -> void:
	for sick: Villager in sim.villagers.filter(func(one: Villager) -> bool: return one.is_sick()):
		for other: Villager in sim.villagers:
			if other.is_sick() or other.immune_until > sim.tick:
				continue
			if Vector2(sick.cell).distance_to(Vector2(other.cell)) > CONTACT:
				continue
			if sim.rng.randf() < CATCH_CHANCE / other.toughness:
				_infect(sim, other)


func _infect(sim: Simulation, villager: Villager) -> void:
	villager.sick_ticks = sim.rng.randi_range(500, 900)
	if villager.task != null and not villager.task.is_urgent():
		VillagerBody.abandon(villager)
