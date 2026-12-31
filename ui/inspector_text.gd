class_name InspectorText
extends RefCounted
## Describes a villager, building or tree in words, including why it does what it does.

const TRAVELLERS_AT_VILLAGE_HINT: String = "The village decides for itself whether strangers may stay. A full store helps them, and so does a small village that needs hands."
const TRAVELLERS_AT_RUINS_HINT: String = "They may settle here, settle nearby or take what they can carry. Berries and useful ruins tempt them to stay. Many graves frighten the superstitious."
const BUSH_HINT: String = "Foragers pick berries in summer and autumn. A picked bush needs three seasons to recover, less if you send rain."
## More would not fit in the window.
const OPTIONS_SHOWN: int = 4


static func describe(sim: Simulation, subject: RefCounted) -> String:
	if subject is Villager:
		return _describe_villager(sim, subject)
	if subject is Building:
		return _describe_building(sim, subject)
	if subject is ForestTree:
		return _describe_tree(sim, subject)
	if subject is Rock:
		return _describe_rock(subject)
	if subject is BerryBush:
		return _describe_bush(sim, subject)
	if subject is Field:
		return _describe_field(sim, subject)
	if subject is Grave:
		return _describe_grave(subject)
	if subject is Wolf:
		return _describe_wolf(sim, subject)
	if subject is GroundSpot:
		var spot: GroundSpot = subject
		var ground: String = GroundText.describe(sim, spot.cell)
		# The soil may be used up or the water gone since the click.
		return ground if not ground.is_empty() else "[b]Grass[/b]\nPlain open ground"
	return _describe_village(sim)


## What the village as a whole makes of the player.
static func describe_belief(sim: Simulation) -> String:
	if sim.is_abandoned():
		return "Nobody is left to notice you."
	var awe: float = Faith.get_awe(sim)
	if awe < 0.05:
		return "They have not noticed you."
	var opinion: float = Faith.get_opinion(sim)
	var feeling: String = "do not know what to make of you"
	if opinion > 0.45:
		feeling = "trust you, and grow careless"
	elif opinion > 0.12:
		feeling = "are grateful to you"
	elif opinion < -0.45:
		feeling = "live in fear of you"
	elif opinion < -0.12:
		feeling = "are wary of you"
	var who: String = "Nearly all" if awe > 0.6 else ("Many" if awe > 0.3 else "A few")
	return "%s %s." % [who, feeling]


static func _describe_villager_belief(villager: Villager) -> Array[String]:
	if villager.memories.is_empty() and villager.awe < 0.05:
		return []
	var thought: String = "Suspects a spirit is at work"
	if villager.awe < 0.15:
		thought = "Does not believe in spirits"
	elif villager.opinion > 0.12:
		thought = "Trusts the spirit" if villager.opinion > 0.45 else "Is grateful to the spirit"
	elif villager.opinion < -0.12:
		thought = "Fears the spirit" if villager.opinion < -0.45 else "Is wary of the spirit"
	var lines: Array[String] = ["\n[b]About you[/b]\n%s" % thought]
	lines.append_array(villager.memories)
	return lines


static func _describe_village(sim: Simulation) -> String:
	var lines: Array[String] = ["[b]%s[/b]" % sim.get_village_name()]
	if sim.is_abandoned():
		lines.append("Empty since year %d\n\nThe buildings fall apart and the forest comes back. Sooner or later travellers will find this place." % sim.chapters.back().end_year)
	else:
		lines.append(_describe_trades(sim))
		lines.append(_describe_character(sim))
	lines.append("\n[b]Goal[/b]\n%s" % sim.village_goal)
	lines.append("[b]Why[/b]\n%s" % sim.village_reason)
	if sim.council.size() > 1 and not sim.is_abandoned():
		lines.append("\n[b]What they weighed up[/b]")
		for choice: VillageChoice in sim.council.slice(0, OPTIONS_SHOWN):
			lines.append("%d  %s" % [roundi(choice.score * 100.0), choice.label])
	lines.append("\n%d born, %d buried" % [sim.births, sim.graves.size()])
	if sim.followed_parent + sim.chose_own_way > 0:
		lines.append("%d took up a parent's trade, %d did not" % [
			sim.followed_parent, sim.chose_own_way])
	return "\n".join(lines)


static func _describe_trades(sim: Simulation) -> String:
	var counts: Array[String] = []
	for job: Villager.Job in Villager.JOB_NAMES:
		var count: int = 0
		for villager: Villager in sim.villagers:
			count += 1 if villager.job == job else 0
		if count > 0:
			counts.append("%s %d" % [Villager.JOB_NAMES[job], count])
	return ", ".join(counts)


static func _describe_character(sim: Simulation) -> String:
	var character: VillageCharacter = sim.character
	var mood: String = "content"
	if sim.is_food_critical():
		mood = "afraid of hunger"
	elif character.unrest > 0.6:
		mood = "close to changing its ways"
	elif character.unrest > 0.2:
		mood = "uneasy"
	var family: String = "strong" if character.tradition > 0.75 else "weak"
	return "\n[b]Character[/b]\nCares most about %s\nThe mood is %s\nFamily tradition is %s\nThinks one field feeds %d people" % [
		VillageCharacter.VALUE_NAMES[character.get_top_value()], mood, family,
		roundi(sim.believed_people_per_field)]


static func _describe_villager(sim: Simulation, villager: Villager) -> String:
	if sim.newcomers.band != null and sim.newcomers.band.members.has(villager):
		return _describe_traveller(sim, villager)
	if not sim.villagers.has(villager):
		return "[b]%s[/b]\nDied" % villager.name
	var lines: Array[String] = [
		"[b]%s[/b], %d" % [villager.name, villager.get_age(sim.tick)],
		_describe_job(sim, villager),
		"Health %d%%, %s" % [roundi(villager.health * 100.0), _describe_hunger(villager)],
	]
	if villager.is_sick():
		lines.append("[color=#b5e07a]Sick[/color]")
	if villager.partner != null:
		lines.append("Lives with %s" % villager.partner.name)
	if not villager.parents.is_empty():
		lines.append("Child of %s and %s" % [villager.parents[0].name, villager.parents[1].name])
	if villager.home == null:
		lines.append("Has no home")
	if villager.job != Villager.Job.CHILD:
		lines.append_array(_describe_working_life(villager))
	lines.append_array(_describe_villager_belief(villager))
	if villager.task != null:
		lines.append_array([
			"",
			"[b]Doing[/b]\n%s" % villager.task.label,
			"[b]Why[/b]\n%s" % villager.task.reason,
		])
	if villager.options.size() > 1:
		lines.append("\n[b]What they weighed up[/b]")
		for option: VillagerTask in villager.options.slice(0, OPTIONS_SHOWN):
			lines.append("%d  %s" % [roundi(option.score * 100.0), option.label])
	return "\n".join(lines)


static func _describe_job(sim: Simulation, villager: Villager) -> String:
	if villager.job == Villager.Job.CHILD:
		return "Child"
	var skill: float = villager.get_skill(sim.tick)
	var level: String = "Skilled" if skill >= 1.0 else "New"
	var attitude: String = "rarely helps others"
	if villager.helpfulness > 0.22:
		attitude = "willing to help others"
	elif villager.helpfulness > 0.14:
		attitude = "reluctant to help others"
	return "%s %s, %s" % [level, Villager.JOB_NAMES[villager.job].to_lower(), attitude]


static func _describe_working_life(villager: Villager) -> Array[String]:
	var lines: Array[String] = ["\n[b]Why this trade[/b]\n%s" % villager.job_reason]
	if not villager.parents.is_empty():
		var hardship: float = TradePlanner.get_hardship(villager)
		if hardship > 0.5:
			lines.append("Grew up hungry")
		elif hardship > 0.1:
			lines.append("Knew some hunger as a child")
		else:
			lines.append("Grew up well fed")
	if villager.workplace != null:
		lines.append("Works at the %s" % villager.workplace.definition.display_name.to_lower())
	lines.append("Has a good tool" if villager.tool_life > 0.0 else "Has no good tool")
	return lines


static func _describe_traveller(sim: Simulation, traveller: Villager) -> String:
	var trade: String = "A child on the road with their parents"
	if traveller.job != Villager.Job.CHILD:
		trade = "Traveller, %s by trade" % traveller.get_job_name().to_lower()
	var hint: String = TRAVELLERS_AT_VILLAGE_HINT
	if sim.newcomers.band.state == Band.State.LEAVING:
		hint = "They leave the way they came."
	elif sim.is_abandoned():
		hint = TRAVELLERS_AT_RUINS_HINT
	return "[b]%s[/b], %d\n%s\n\n%s\n\n%s" % [traveller.name, traveller.get_age(sim.tick),
			trade, sim.newcomers.band.reason, hint]


static func _describe_hunger(villager: Villager) -> String:
	if villager.is_starving():
		return "[color=#ff8080]starving[/color]"
	return "hungry" if villager.is_hungry() else "well fed"


static func _describe_rock(rock: Rock) -> String:
	if rock.yields == Item.Kind.ORE:
		return "[b]Ore[/b]\nA smith makes tools from it. Miners dig it out once the village has a miner's lodge.\n\n%d pieces left. It does not grow back." % rock.pieces_left
	return "[b]Rock[/b]\nGives stone for smithies and granaries. Miners dig it out once the village has a miner's lodge.\n\n%d pieces left. It does not grow back." % rock.pieces_left


static func _describe_wolf(sim: Simulation, wolf: Wolf) -> String:
	if not sim.dangers.wolves.pack.has(wolf):
		return "[b]Wolf[/b]\nGone"
	var state: String = "Looking for someone who is alone"
	if sim.dangers.wolves.is_leaving:
		state = "On its way home"
	elif sim.tick < wolf.scared_until:
		state = "Running away"
	return "[b]Wolf[/b]\n%s\n\nWolves come in winter, sooner where the forest is thin. Three adults together scare them off, and they leave in spring." % state


static func _describe_bush(sim: Simulation, bush: BerryBush) -> String:
	if bush.is_ripe(sim.tick):
		return "[b]Berry bush[/b]\nRipe, enough for %d meals\n\n%s" % [BerryBush.MEALS, BUSH_HINT]
	if sim.tick < bush.ready_tick:
		return "[b]Berry bush[/b]\nBare and recovering\n\n%s" % BUSH_HINT
	return "[b]Berry bush[/b]\nNothing to pick now\n\n%s" % BUSH_HINT


static func _describe_field(sim: Simulation, field: Field) -> String:
	var hint: String = "Farmers sow in spring and early summer, pull weeds while the grain grows, and must cut it soon after it ripens. Whatever still stands in winter is lost."
	var rich: int = sim.count_rich_soil(field.get_rect())
	if rich > 0:
		hint += "\n\n[b]Rich soil on %d plots[/b]\n%s" % [rich, GroundText.RICH_SOIL]
	return "[b]Field[/b]\n%d plots growing, %d of them weedy\n%d plots ripe\n%d plots bare\n\n%s" % [
		field.count_plots(CropPlot.Stage.GROWING),
		field.count_weedy_plots(),
		field.count_plots(CropPlot.Stage.RIPE),
		field.count_plots(CropPlot.Stage.BARE),
		hint,
	]


static func _describe_grave(grave: Grave) -> String:
	return "[b]%s[/b]\nDied of %s in year %d, aged %d" % [
		grave.name, grave.cause, grave.year, grave.age]


static func _describe_building(sim: Simulation, building: Building) -> String:
	var lines: Array[String] = ["[b]%s[/b]" % building.definition.display_name]
	if sim.dangers.fire.flames.has(building.origin):
		lines.append("[color=#ff8080]On fire[/color]")
	lines.append("%s\n" % building.definition.description)
	if building == sim.storehouse:
		lines.append("Condition %d%%" % roundi(building.condition * 100.0))
		lines.append("%d meals in store" % sim.larder.size())
		for kind: Item.Kind in [Item.Kind.LOG, Item.Kind.STONE, Item.Kind.ORE, Item.Kind.TOOL]:
			lines.append("%d %s in store" % [
				sim.count_placed(kind, Item.Place.STORED), Item.KIND_NAMES[kind]])
		return "\n".join(lines)
	if building.is_ruin:
		lines.append("In ruins. %d logs and stones can still be used." % building.materials.size())
		if building.is_former:
			lines.append("Those who live here now take it apart, or build it up again.")
		return "\n".join(lines)
	if building.is_complete():
		lines.append("Condition %d%%" % roundi(building.condition * 100.0))
		var residents: Array[String] = []
		for villager: Villager in sim.villagers:
			if villager.home == building:
				residents.append(villager.name)
		if not residents.is_empty():
			lines.append("Home of %s" % ", ".join(residents))
		elif building.definition.residents > 0:
			lines.append("Nobody lives here")
	else:
		lines.append("Building the %s" % building.get_stage_name())
		if building.can_be_worked_on():
			lines.append("%d%% done" % roundi(building.get_stage_progress() * 100.0))
		else:
			lines.append("Waiting for materials")
	var workers: Array[String] = []
	for villager: Villager in sim.villagers:
		if villager.workplace == building:
			workers.append(villager.name)
	if not workers.is_empty():
		lines.append("Workplace of %s" % ", ".join(workers))
	lines.append("")
	for kind: Item.Kind in Building.MATERIALS:
		if building.definition.get_total(kind) > 0:
			lines.append("%d of %d %s" % [building.count_materials(kind),
				building.definition.get_total(kind), Item.KIND_NAMES[kind]])
	var sources: Dictionary[int, bool] = {}
	for item: Item in building.materials:
		if item.kind == Item.Kind.LOG:
			sources[item.source_id] = true
	lines.append("Wood from %d different trees" % sources.size())
	return "\n".join(lines)


static func _describe_tree(sim: Simulation, tree: ForestTree) -> String:
	var titles: Dictionary[ForestTree.Stage, String] = {
		ForestTree.Stage.SAPLING: "Sapling",
		ForestTree.Stage.YOUNG: "Young tree",
		ForestTree.Stage.MATURE: "Mature tree",
		ForestTree.Stage.STUMP: "Stump",
	}
	var stage: ForestTree.Stage = tree.get_stage(sim.tick)
	var lines: Array[String] = ["[b]%s[/b]" % titles[stage]]
	if stage == ForestTree.Stage.STUMP:
		lines.append("Waiting to be replanted by a woodcutter")
		return "\n".join(lines)
	lines.append("%.1f years old" % (tree.get_age(sim.tick) / Calendar.TICKS_PER_YEAR))
	if stage == ForestTree.Stage.MATURE:
		lines.append("Ready to be felled for %d logs" % Simulation.LOGS_PER_TREE)
	else:
		var share: float = tree.get_age(sim.tick) / ForestTree.MATURE_AGE
		lines.append("%d%% grown. Only full-grown trees are felled." % roundi(share * 100.0))
	if tree.planted_by_villager:
		lines.append("Planted by a woodcutter")
	if sim.rich_soil.has(tree.cell):
		lines.append("\n%s" % GroundText.describe_rich_soil(sim, tree.cell))
	return "\n".join(lines)
