class_name VillageCouncil
extends RefCounted
## Weighs up what the village could build next. Needs, character and misjudgement all count.

const HUT: BuildingDefinition = preload("res://data/buildings/woodcutter_hut.tres")
const HOUSE: BuildingDefinition = preload("res://data/buildings/house.tres")
const LODGE: BuildingDefinition = preload("res://data/buildings/miners_lodge.tres")
const SMITHY: BuildingDefinition = preload("res://data/buildings/smithy.tres")
const GRANARY: BuildingDefinition = preload("res://data/buildings/granary.tres")
const SHRINE: BuildingDefinition = preload("res://data/buildings/shrine.tres")

## The village only starts to build what scores at least this much.
const WORTH_BUILDING: float = 0.45
## How far a judgement can be off, up or down.
const MISJUDGEMENT: float = 0.15
## A hungry village cares less about anything but food and shelter.
const HUNGRY_FACTOR: float = 0.35
const ADULTS_FOR_CRAFTS: int = 6


## One thing the village could do, with the reason and the final score.
class Choice extends RefCounted:
	var definition: BuildingDefinition
	var label: String
	var reason: String
	var score: float

	func _init(what: BuildingDefinition, why: String, how_much: float) -> void:
		definition = what
		label = "Build a %s" % what.display_name.to_lower() if what != null else "Save up"
		reason = why
		score = how_much


## Returns all choices, best first. A choice without a definition means building nothing.
static func weigh_up(sim: Simulation) -> Array[Choice]:
	var character: VillageCharacter = sim.character
	var prudence: float = character.values[VillageCharacter.Value.PRUDENCE]
	var industry: float = character.values[VillageCharacter.Value.INDUSTRY]
	var comfort: float = character.values[VillageCharacter.Value.COMFORT]
	var adults: int = sim.get_adults().size()
	var choices: Array[Choice] = [
		Choice.new(null, "Nothing seems worth the wood and the work.", WORTH_BUILDING)
	]

	var homeless: int = 0
	for villager: Villager in sim.villagers:
		homeless += 1 if villager.home == null else 0
	if homeless > 0:
		add_choice(sim, choices, HOUSE, "1 person sleeps outside." if homeless == 1 else "%d people sleep outside." % homeless,
				(0.45 + 0.12 * homeless) * lerpf(1.0, comfort, 0.6), true)
	if not sim.has_building(HUT):
		add_choice(sim, choices, HUT, "Woodcutters work faster from a hut of their own.",
				0.7 * lerpf(1.0, industry, 0.5))
	if not sim.has_building(LODGE) and adults >= ADULTS_FOR_CRAFTS and not sim.rocks.is_empty():
		add_choice(sim, choices, LODGE, "There is rock nearby that could be mined.", 0.6 * industry)
	if sim.has_building(LODGE):
		if not sim.has_building(SMITHY) and adults >= ADULTS_FOR_CRAFTS and sim.has_rock(Item.Kind.ORE):
			add_choice(sim, choices, SMITHY, "Tools would make everyone's work faster.", 0.65 * industry)
		if not sim.has_building(GRANARY):
			var spoiled_share: float = minf(sim.spoiled_last_year / (sim.villagers.size() * 3.0), 1.0)
			add_choice(sim, choices, GRANARY, "%d meals spoiled last year." % sim.spoiled_last_year,
					(0.35 + 0.5 * spoiled_share) * prudence, true)
	Faith.add_shrine_to_council(sim, choices)
	choices.sort_custom(func(a: Choice, b: Choice) -> bool: return a.score > b.score)
	return choices


## Adds a choice with its score, slightly misjudged.
static func add_choice(
		sim: Simulation, choices: Array[Choice], definition: BuildingDefinition,
		reason: String, score: float, is_vital: bool = false) -> void:
	if sim.is_food_critical() and not is_vital:
		score *= HUNGRY_FACTOR
	score += sim.rng.randf_range(-MISJUDGEMENT, MISJUDGEMENT)
	choices.append(Choice.new(definition, reason, maxf(score, 0.0)))
