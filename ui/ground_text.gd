class_name GroundText
extends RefCounted
## Explains a piece of ground: what lies there and why it matters.

const RICH_SOIL: String = "Grain grown here ripens faster, and each plot gives one more meal. The village likes to lay new fields on it."


## Returns an empty text for plain grass.
static func describe(sim: Simulation, cell: Vector2i) -> String:
	var parts: Array[String] = []
	var flood: FloodDanger = sim.dangers.flood
	if sim.grid.is_water(cell):
		parts.append("[b]Lake[/b]\nNobody can cross it. It can flood the land around it in a very wet year, when snow melts, or when you make it rain on the lake in a damp year.")
	elif flood.is_flooded(cell):
		parts.append("[b]Flooded ground[/b]\nThe water ruins crops, damages buildings and carries off what lies on the ground. It leaves rich mud when it goes down.")
	var goods: String = _describe_goods(sim, cell)
	if not goods.is_empty():
		parts.append(goods)
	if sim.rich_soil.has(cell) and not flood.is_flooded(cell):
		parts.append(describe_rich_soil(sim, cell))
	if flood.marks.has(cell) and not flood.is_flooded(cell):
		parts.append("[b]Flood mark[/b]\nThis ground was under water once. The village remembers and avoids building here.")
	for use: PowerUse in sim.spirit.get_active(sim.tick):
		if use.covers(cell) and use.definition.duration_ticks > Calendar.TICKS_PER_SEASON / 4:
			parts.append("[b]%s[/b]\nYou sent this. %s" % [
				use.definition.display_name, use.definition.description])
	return "\n\n".join(parts)


static func describe_rich_soil(sim: Simulation, cell: Vector2i) -> String:
	var harvests: int = sim.rich_soil[cell]
	return "[b]Rich soil[/b]\n%s\n\nIt lasts for %s. You can make it with your Rich soil power, and floods leave it behind." % [
		RICH_SOIL, "1 more harvest" if harvests == 1 else "%d more harvests" % harvests]


static func _describe_goods(sim: Simulation, cell: Vector2i) -> String:
	var counts: Dictionary[Item.Kind, int] = {}
	for item: Item in sim.items:
		if item.place == Item.Place.GROUND and item.cell == cell:
			counts[item.kind] = counts.get(item.kind, 0) + 1
	if counts.is_empty():
		return ""
	var lines: Array[String] = ["[b]Lying on the ground[/b]"]
	for kind: Item.Kind in counts:
		lines.append("%d %s" % [counts[kind], Item.KIND_NAMES[kind]])
	lines.append("Someone has to carry this to the storehouse before it can be used.")
	return "\n".join(lines)
