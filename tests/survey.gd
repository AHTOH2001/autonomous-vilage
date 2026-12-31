extends SceneTree
## Runs many villages without a screen and reports how long they last and why people die.
## godot --headless --path . --script res://tests/survey.gd -- [years] [first seed] [last seed] [player]
## The player is "none", "kind" or "cruel" and uses powers whenever there is enough strength.


func _init() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var years: int = arguments[0].to_int() if arguments.size() > 0 else 60
	var first: int = arguments[1].to_int() if arguments.size() > 1 else 1
	var last: int = arguments[2].to_int() if arguments.size() > 2 else 10
	var player: String = arguments[3] if arguments.size() > 3 else "none"
	for seed_number: int in range(first, last + 1):
		_run(seed_number, years, player)
	quit()


func _run(seed_number: int, years: int, player: String) -> void:
	var sim: Simulation = Simulation.new(seed_number)
	var population: Array[int] = []
	var peak: int = 0
	var first_hunger: String = "never"
	while sim.tick < years * Calendar.TICKS_PER_YEAR and not sim.is_abandoned():
		if sim.tick % (Calendar.TICKS_PER_YEAR * 5) == 0:
			population.append(sim.villagers.size())
		SamplePlayer.act(sim, player)
		sim.step()
		if first_hunger == "never" and sim.deaths.has("hunger"):
			first_hunger = "year %d" % Calendar.get_year(sim.tick)
		peak = maxi(peak, sim.villagers.size())
	var ending: String = "alive" if not sim.is_abandoned() else (
			"gone in year %d" % Calendar.get_year(sim.tick))
	var ruins: int = 0
	for building: Building in sim.buildings:
		ruins += 1 if building.is_ruin else 0
	var built: Dictionary[String, int] = {}
	for building: Building in sim.buildings:
		if building.is_complete():
			built[building.definition.display_name] = built.get(building.definition.display_name, 0) + 1
	print("seed %d: %s, people every 5 years %s, peak %d, born %d, deaths %s, first starved %s, fields %d, ruins %d, last grain loss %d%%\n    %s, tools made %d, cares about %s, changed %d times, followed parent %d, did not %d\n    player %s used %d powers, awe %.2f, opinion %.2f, shrine %s\n    dangers %s, trees burnt %d" % [
		seed_number, ending, population, peak, sim.births, sim.deaths, first_hunger, sim.fields.size(), ruins,
		roundi(sim.grain_loss * 100.0), built, sim.created.get(Item.Kind.TOOL, 0),
		VillageCharacter.VALUE_NAMES[sim.character.get_top_value()], sim.character.changes,
		sim.followed_parent, sim.chose_own_way, player, sim.spirit.uses.size(), Faith.get_awe(sim),
		Faith.get_opinion(sim), sim.has_building(VillageCouncil.SHRINE),
		sim.dangers.counts, sim.dangers.fire.burnt_trees])
