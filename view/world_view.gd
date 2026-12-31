class_name WorldView
extends Node2D
## Draws the simulation with simple shapes. It reads the world and never changes it.

const CELL_SIZE: float = 24.0
const GRASS: Color = Color(0.47, 0.62, 0.36)
const WATER: Color = Color(0.29, 0.5, 0.64)
const SHORE: Color = Color(0.74, 0.69, 0.5)
const SNOW: Color = Color(0.89, 0.92, 0.94)
const ICE: Color = Color(0.6, 0.74, 0.82)
const SNOWY_SHORE: Color = Color(0.81, 0.83, 0.82)
const SHADOW: Color = Color(0.0, 0.0, 0.0, 0.16)
const LEAVES: Color = Color(0.2, 0.42, 0.24)
const YOUNG_LEAVES: Color = Color(0.36, 0.58, 0.29)
const WOOD: Color = Color(0.55, 0.38, 0.23)
const CUT_WOOD: Color = Color(0.83, 0.67, 0.44)
const EARTH: Color = Color(0.56, 0.47, 0.34)
const WALL: Color = Color(0.85, 0.77, 0.62)
const SKIN: Color = Color(0.94, 0.79, 0.65)
const HIGHLIGHT: Color = Color(1.0, 0.95, 0.6)
const RIPE_BERRY: Color = Color(0.78, 0.17, 0.3)
const BUSH: Color = Color(0.33, 0.47, 0.22)
const SOIL: Color = Color(0.47, 0.36, 0.25)
const SPROUT: Color = Color(0.55, 0.7, 0.28)
const WEED: Color = Color(0.2, 0.36, 0.16)
const RIPE_GRAIN: Color = Color(0.91, 0.75, 0.3)
const STONE: Color = Color(0.68, 0.68, 0.66)
const ORE: Color = Color(0.72, 0.45, 0.3)
const IRON: Color = Color(0.38, 0.42, 0.48)
const JOB_COLORS: Dictionary[Villager.Job, Color] = {
	Villager.Job.CHILD: Color(0.93, 0.9, 0.82),
	Villager.Job.FORAGER: Color(0.55, 0.3, 0.6),
	Villager.Job.FARMER: Color(0.36, 0.55, 0.2),
	Villager.Job.WOODCUTTER: Color(0.72, 0.25, 0.2),
	Villager.Job.BUILDER: Color(0.9, 0.62, 0.17),
	Villager.Job.MINER: Color(0.35, 0.45, 0.68),
	Villager.Job.SMITH: Color(0.24, 0.22, 0.26),
}
const DRY_SOIL: Color = Color(0.72, 0.6, 0.42)
const RICH_SOIL: Color = Color(0.3, 0.42, 0.14)
const THANKFUL: Color = Color(0.6, 0.95, 0.5)
const AFRAID: Color = Color(1.0, 0.45, 0.35)
const STORM_STREAKS: int = 700
## Movement of rain and snow in a storm, in pixels per tick.
const RAIN_VELOCITY: Vector2 = Vector2(12, 16)
const SNOW_VELOCITY: Vector2 = Vector2(4, 3)
const RAIN_DROPS: int = 70
const FLOOD_WATER: Color = Color(0.33, 0.52, 0.66, 0.72)
const FIRE_COLORS: Array[Color] = [
	Color(0.86, 0.26, 0.1), Color(0.97, 0.55, 0.13), Color(1.0, 0.85, 0.35),
]
const WOLF: Color = Color(0.36, 0.37, 0.41)
const SICK: Color = Color(0.55, 0.78, 0.35)
const FLASH_TICKS: float = 8.0
const REACTION_TICKS: float = 60.0
## How each season tints the land and the leaves.
const LAND_TINTS: Dictionary[Calendar.Season, Color] = {
	Calendar.Season.SPRING: Color(0.98, 1.05, 0.95),
	Calendar.Season.SUMMER: Color(1.0, 1.0, 0.92),
	Calendar.Season.AUTUMN: Color(1.12, 0.96, 0.78),
	Calendar.Season.WINTER: Color(1.0, 1.0, 1.0),
}
const LEAF_TINTS: Dictionary[Calendar.Season, Color] = {
	Calendar.Season.SPRING: Color(1.1, 1.15, 1.0),
	Calendar.Season.SUMMER: Color(1.0, 1.0, 1.0),
	Calendar.Season.AUTUMN: Color(2.2, 1.0, 0.7),
	Calendar.Season.WINTER: Color(2.3, 1.45, 2.3),
}
## Share of a season over which its colours blend in.
const TINT_BLEND: float = 0.3

var selected: RefCounted
## The power the player is about to use, if any.
var aiming: PowerDefinition
var _sim: Simulation
var _tick_fraction: float = 0.0
var _land: ImageTexture
var _snow: ImageTexture
var _leaf_tint: Color = Color.WHITE


func show_simulation(sim: Simulation) -> void:
	_sim = sim
	selected = null
	aiming = null
	_land = _paint_land(GRASS, SHORE, WATER)
	_snow = _paint_land(SNOW, SNOWY_SHORE, ICE)
	queue_redraw()


func refresh(tick_fraction: float) -> void:
	_tick_fraction = tick_fraction
	queue_redraw()


func get_world_rect() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(_sim.grid.size) * CELL_SIZE)


static func get_cell_center(cell: Vector2) -> Vector2:
	return (cell + Vector2(0.5, 0.5)) * CELL_SIZE


static func get_cell(point: Vector2) -> Vector2i:
	return Vector2i((point / CELL_SIZE).floor())


## Returns whatever stands at a point, or null.
func find_at(point: Vector2) -> RefCounted:
	var nearest: Villager = null
	var nearest_distance: float = CELL_SIZE * 0.7
	var people: Array[Villager] = _sim.villagers.duplicate()
	if _sim.newcomers.band != null:
		people.append_array(_sim.newcomers.band.members)
	for villager: Villager in people:
		var distance: float = _get_villager_point(villager).distance_to(point)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = villager
	if nearest != null:
		return nearest
	for wolf: Wolf in _sim.dangers.wolves.pack:
		if get_cell_center(wolf.get_position(_tick_fraction)).distance_to(point) < CELL_SIZE * 0.7:
			return wolf
	var cell: Vector2i = get_cell(point)
	for building: Building in _sim.buildings:
		if building.get_rect().has_point(cell):
			return building
	for bush: BerryBush in _sim.bushes:
		if bush.cell == cell:
			return bush
	for rock: Rock in _sim.rocks:
		if rock.cell == cell:
			return rock
	for grave: Grave in _sim.graves:
		if grave.cell == cell:
			return grave
	for field: Field in _sim.fields:
		if field.get_rect().has_point(cell):
			return field
	if _sim.trees.has(cell):
		return _sim.trees[cell]
	if _sim.grid.contains(cell) and not GroundText.describe(_sim, cell).is_empty():
		return GroundSpot.new(cell)
	# The stock lies in the open on both sides of the storehouse.
	if _sim.storehouse.get_rect().grow_individual(3, 0, 2, 0).has_point(cell):
		return _sim.storehouse
	return null


func _draw() -> void:
	if _sim == null:
		return
	_leaf_tint = _get_tint(LEAF_TINTS)
	draw_texture_rect(_land, get_world_rect(), false, _get_tint(LAND_TINTS))
	var snow_cover: float = _get_snow_cover()
	if snow_cover > 0.0:
		draw_texture_rect(_snow, get_world_rect(), false, Color(1.0, 1.0, 1.0, snow_cover))
	_draw_rich_soil()
	for field: Field in _sim.fields:
		_draw_field(field)
	for grave: Grave in _sim.graves:
		_draw_grave(grave)
	for bush: BerryBush in _sim.bushes:
		_draw_bush(bush)
	for rock: Rock in _sim.rocks:
		_draw_rock(rock)
	for tree: ForestTree in _sim.trees.values():
		_draw_tree(tree)
	_draw_flood()
	_draw_loose_items()
	for building: Building in _sim.buildings:
		_draw_building(building)
	_draw_selection()
	for villager: Villager in _sim.villagers:
		_draw_villager(villager)
	if _sim.newcomers.band != null:
		for traveller: Villager in _sim.newcomers.band.members:
			_draw_bundle(traveller)
			_draw_villager(traveller)
	for wolf: Wolf in _sim.dangers.wolves.pack:
		_draw_wolf(wolf)
	for flame: Flame in _sim.dangers.fire.flames.values():
		_draw_flame(flame)
	_draw_storm()
	for use: PowerUse in _sim.spirit.get_active(_sim.tick):
		_draw_power(use)
	for villager: Villager in _sim.villagers:
		_draw_reaction(villager)
	if aiming != null:
		_draw_aim()


func _get_tint(tints: Dictionary[Calendar.Season, Color]) -> Color:
	var season: Calendar.Season = Calendar.get_season(_sim.tick)
	var previous: Calendar.Season = posmod(season - 1, 4) as Calendar.Season
	var blend: float = minf(Calendar.get_season_progress(_sim.tick) / TINT_BLEND, 1.0)
	return tints[previous].lerp(tints[season], blend)


func _get_snow_cover() -> float:
	var blend: float = minf(Calendar.get_season_progress(_sim.tick) / TINT_BLEND, 1.0)
	match Calendar.get_season(_sim.tick):
		Calendar.Season.WINTER:
			return blend
		Calendar.Season.SPRING:
			return 1.0 - blend if _sim.tick >= Calendar.TICKS_PER_YEAR else 0.0
	return 0.0


func _paint_land(grass: Color, shore: Color, water: Color) -> ImageTexture:
	var size: Vector2i = _sim.grid.size
	var image: Image = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGB8)
	for y: int in size.y:
		for x: int in size.x:
			var cell: Vector2i = Vector2i(x, y)
			var color: Color = grass
			if _sim.grid.is_water(cell):
				color = water
			elif _touches_water(cell):
				color = shore
			# A little variation per cell. It must not use the simulation's generator.
			var shade: float = float(hash(cell) % 100) / 100.0 * 0.05
			image.set_pixel(x, y, color.darkened(shade))
	return ImageTexture.create_from_image(image)


func _touches_water(cell: Vector2i) -> bool:
	for offset: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if _sim.grid.contains(cell + offset) and _sim.grid.is_water(cell + offset):
			return true
	return false


func _draw_tree(tree: ForestTree) -> void:
	var center: Vector2 = get_cell_center(Vector2(tree.cell))
	match tree.get_stage(_sim.tick):
		ForestTree.Stage.STUMP:
			draw_circle(center, 5.0, WOOD)
			draw_circle(center, 3.5, CUT_WOOD)
		ForestTree.Stage.SAPLING:
			draw_line(center + Vector2(0, 4), center - Vector2(0, 3), WOOD, 1.5)
			draw_circle(center - Vector2(0, 4), 3.0, YOUNG_LEAVES * _leaf_tint.lerp(Color.WHITE, 0.45))
		ForestTree.Stage.YOUNG:
			draw_circle(center + Vector2(2, 3), 7.0, SHADOW)
			draw_circle(center, 7.0, YOUNG_LEAVES * _leaf_tint.lerp(Color.WHITE, 0.45))
		ForestTree.Stage.MATURE:
			draw_circle(center + Vector2(3, 4), 11.5, SHADOW)
			draw_circle(center, 11.5, LEAVES.darkened(float(tree.id % 5) * 0.04) * _leaf_tint)
			draw_circle(center - Vector2(3, 3), 5.5, LEAVES.lightened(0.12) * _leaf_tint)


func _draw_bush(bush: BerryBush) -> void:
	var center: Vector2 = get_cell_center(Vector2(bush.cell))
	draw_circle(center + Vector2(2, 3), 7.5, SHADOW)
	draw_circle(center - Vector2(3, 0), 5.5, BUSH * _leaf_tint.lerp(Color.WHITE, 0.6))
	draw_circle(center + Vector2(3, 1), 5.5, BUSH * _leaf_tint.lerp(Color.WHITE, 0.6))
	if bush.is_ripe(_sim.tick):
		for spot: Vector2 in [Vector2(-5, -2), Vector2(-1, 2), Vector2(3, -2), Vector2(6, 2)]:
			draw_circle(center + spot, 1.8, RIPE_BERRY)


func _draw_rock(rock: Rock) -> void:
	var center: Vector2 = get_cell_center(Vector2(rock.cell))
	var size: float = lerpf(0.45, 1.0, float(rock.pieces_left) / Rock.PIECES)
	var shade: float = float(rock.id % 4) * 0.05
	draw_circle(center + Vector2(2, 4), 10.0 * size, SHADOW)
	var outline: PackedVector2Array = PackedVector2Array()
	for index: int in 7:
		var reach: float = (9.0 + float(hash(rock.id * 7 + index) % 30) / 10.0) * size
		outline.append(center + Vector2.from_angle(TAU * index / 7.0) * reach)
	draw_colored_polygon(outline, STONE.darkened(0.2 + shade))
	draw_circle(center - Vector2(2, 3) * size, 4.5 * size, STONE.lightened(0.1))
	if rock.yields == Item.Kind.ORE:
		for spot: Vector2 in [Vector2(-4, 3), Vector2(3, -3), Vector2(5, 4)]:
			draw_circle(center + spot * size, 2.4, ORE)


func _draw_field(field: Field) -> void:
	for plot: CropPlot in field.plots:
		var corner: Vector2 = Vector2(plot.cell) * CELL_SIZE
		draw_rect(Rect2(corner, Vector2(CELL_SIZE, CELL_SIZE)).grow(-0.5), _get_soil_color(plot))
		if plot.stage == CropPlot.Stage.BARE:
			continue
		var color: Color = SPROUT.lerp(RIPE_GRAIN, smoothstep(0.6, 1.0, plot.growth))
		var height: float = lerpf(3.0, 15.0, plot.growth)
		for index: int in 4:
			var root: Vector2 = corner + Vector2(4.5 + index * 5.0, 20.0)
			draw_line(root, root - Vector2(0, height), color, 2.5)
		if plot.is_weedy():
			var spread: float = lerpf(2.5, 5.0, plot.weeds)
			for spot: Vector2 in [Vector2(6, 9), Vector2(17, 13), Vector2(9, 19)]:
				draw_circle(corner + spot, spread, WEED)


## Wet soil is darker and dry soil is paler. Rich soil has a green edge to it.
func _get_soil_color(plot: CropPlot) -> Color:
	var color: Color = SOIL.darkened(minf(plot.water, 2.0) * 0.18) if plot.water > 0.0 else (
			SOIL.lerp(DRY_SOIL, minf(-plot.water / 3.0, 1.0)))
	return color.lerp(RICH_SOIL, 0.35) if _sim.rich_soil.has(plot.cell) else color


func _draw_rich_soil() -> void:
	for cell: Vector2i in _sim.rich_soil:
		var center: Vector2 = get_cell_center(Vector2(cell))
		draw_circle(center, 13.0, Color(RICH_SOIL, 0.22))
		draw_circle(center + Vector2(hash(cell) % 9 - 4, hash(cell) / 9 % 9 - 4), 2.0, RICH_SOIL)


## Rain falls, drought shimmers, and the sudden powers flash and fade.
func _draw_power(use: PowerUse) -> void:
	var center: Vector2 = get_cell_center(Vector2(use.cell))
	var reach: float = (use.definition.radius + 0.5) * CELL_SIZE
	var time: float = _sim.tick + _tick_fraction
	var age: float = (time - use.start_tick) / use.definition.duration_ticks
	var color: Color = use.definition.color
	match use.definition.kind:
		PowerDefinition.Kind.RAIN:
			draw_circle(center, reach, Color(0.15, 0.25, 0.42, 0.24))
			for index: int in RAIN_DROPS:
				var fall: float = fmod(time / 7.0 + float(hash(index) % 100) / 100.0, 1.0)
				var angle: float = float(hash(index * 7) % 628) / 100.0
				var distance: float = sqrt(float(hash(index * 13) % 1000) / 1000.0) * reach
				var ground: Vector2 = center + Vector2.from_angle(angle) * distance
				var drop: Vector2 = ground - Vector2(6, 26) * (1.0 - fall)
				draw_line(drop - Vector2(2, 8), drop, Color(color, 0.75), 1.5)
		PowerDefinition.Kind.DROUGHT:
			var glow: float = 0.2 + sin(time / 25.0) * 0.04
			draw_circle(center, reach, Color(color, glow * minf((1.0 - age) * 6.0, 1.0)))
		_:
			draw_circle(center, reach, Color(color, 0.5 * (1.0 - age)))
			draw_arc(center, reach * age, 0.0, TAU, 48, Color(color, 1.0 - age), 3.0)


func _draw_flood() -> void:
	for cell: Vector2i in _sim.dangers.flood.get_flooded_cells():
		var corner: Vector2 = Vector2(cell) * CELL_SIZE
		draw_rect(Rect2(corner, Vector2(CELL_SIZE, CELL_SIZE)), FLOOD_WATER)
		var drift: float = fmod((_sim.tick + _tick_fraction) * 0.15 + hash(cell) % 24, CELL_SIZE - 8.0)
		draw_line(corner + Vector2(drift, 12), corner + Vector2(drift + 7, 12), Color(1, 1, 1, 0.3), 1.5)


func _draw_flame(flame: Flame) -> void:
	var rect: Rect2 = Rect2(Vector2(flame.cell) * CELL_SIZE, Vector2(CELL_SIZE, CELL_SIZE))
	var tongues: int = 3
	if flame.building != null:
		var place: Rect2 = Rect2(flame.building.get_rect())
		rect = Rect2(place.position * CELL_SIZE, place.size * CELL_SIZE)
		tongues = 9
	draw_circle(rect.get_center(), rect.size.x * 0.8, Color(1.0, 0.55, 0.15, 0.16))
	var time: float = _sim.tick + _tick_fraction
	for index: int in tongues:
		var spot: Vector2 = rect.position + rect.size * Vector2(
				float(hash(flame.cell.x * 31 + flame.cell.y * 7 + index) % 80 + 10) / 100.0,
				float(hash(flame.cell.y * 57 + flame.cell.x * 3 + index) % 60 + 30) / 100.0)
		var height: float = 11.0 + sin(time * 0.8 + index * 1.7) * 4.0
		draw_colored_polygon(PackedVector2Array([
			spot + Vector2(-4, 0), spot + Vector2(4, 0),
			spot + Vector2(sin(time * 0.5 + index) * 3.0, -height)]), FIRE_COLORS[index % 3])
		var rise: float = fmod(time / 18.0 + index / 3.0, 1.0)
		if index < 3:
			draw_circle(spot - Vector2(0, 12.0 + rise * 26.0), 3.0 + rise * 5.0,
					Color(0.2, 0.2, 0.2, 0.4 * (1.0 - rise)))


func _draw_wolf(wolf: Wolf) -> void:
	var point: Vector2 = get_cell_center(wolf.get_position(_tick_fraction))
	var forward: Vector2 = Vector2.RIGHT
	if not wolf.path.is_empty() and wolf.path[0] != wolf.cell:
		forward = Vector2(wolf.path[0] - wolf.cell).normalized()
	draw_circle(point + Vector2(1.5, 3), 6.0, SHADOW)
	draw_line(point - forward * 11.0, point - forward * 5.0, WOLF, 2.5)
	draw_line(point - forward * 5.0, point + forward * 5.0, WOLF, 8.0)
	draw_circle(point + forward * 7.0, 4.0, WOLF.lightened(0.12))
	for side: float in [-1.0, 1.0]:
		draw_circle(point + forward * 8.5 + forward.orthogonal() * side * 1.6, 0.9, HIGHLIGHT)


## Every drop crosses the whole map at its own speed and comes back in on the other side,
## so that the rain stays even everywhere.
static func get_drop_position(
		index: int, time: float, area: Vector2, velocity: Vector2) -> Vector2:
	var start: Vector2 = Vector2(hash(index * 3) % 10000, hash(index * 11) % 10000) / 10000.0
	var speed: float = 0.8 + float(hash(index * 17) % 100) / 250.0
	return (area * start + velocity * speed * time).posmodv(area)


## A storm darkens the whole map. Lightning shows where it struck.
func _draw_storm() -> void:
	var storm: StormDanger = _sim.dangers.storm
	var time: float = _sim.tick + _tick_fraction
	if storm.is_blowing(_sim.tick):
		var edge: float = minf(time - storm.start_tick, storm.end_tick - time) / 25.0
		var strength: float = clampf(edge, 0.0, 1.0)
		var world: Rect2 = get_world_rect()
		draw_rect(world, Color(0.1, 0.13, 0.2, 0.36 * strength))
		var is_snow: bool = Calendar.get_season(_sim.tick) == Calendar.Season.WINTER
		for index: int in STORM_STREAKS if storm.is_raining(_sim) else STORM_STREAKS / 5:
			var tip: Vector2 = world.position + get_drop_position(
					index, time, world.size, SNOW_VELOCITY if is_snow else RAIN_VELOCITY)
			if is_snow:
				draw_circle(tip, 2.0, Color(1, 1, 1, 0.8 * strength))
			else:
				draw_line(tip - Vector2(9, 12), tip, Color(0.75, 0.85, 1.0, 0.45 * strength), 1.5)
	var flash: float = 1.0 - (time - storm.last_strike_tick) / FLASH_TICKS
	if flash > 0.0 and flash <= 1.0:
		var ground: Vector2 = get_cell_center(Vector2(storm.last_strike))
		var bolt: PackedVector2Array = PackedVector2Array([
			ground + Vector2(26, -230), ground + Vector2(-8, -150), ground + Vector2(14, -140),
			ground + Vector2(-10, -60), ground + Vector2(8, -55), ground])
		draw_polyline(bolt, Color(1.0, 1.0, 0.85, flash), 4.0)
		draw_circle(ground, 26.0, Color(1.0, 1.0, 0.85, flash * 0.5))


## A mark over people who just saw the spirit act, coloured by what they felt.
func _draw_reaction(villager: Villager) -> void:
	var age: float = (_sim.tick + _tick_fraction - villager.noticed_tick) / REACTION_TICKS
	if age < 0.0 or age >= 1.0:
		return
	var point: Vector2 = _get_villager_point(villager) - Vector2(0, 17.0 + age * 8.0)
	var color: Color = Color.WHITE
	if villager.noticed_feeling > 0.05:
		color = THANKFUL
	elif villager.noticed_feeling < -0.05:
		color = AFRAID
	color.a = minf((1.0 - age) * 3.0, 1.0)
	draw_circle(point, 6.0, Color(0.1, 0.1, 0.1, 0.55 * color.a))
	draw_line(point - Vector2(0, 4), point + Vector2(0, 0.5), color, 2.0)
	draw_circle(point + Vector2(0, 3.2), 1.2, color)


func _draw_aim() -> void:
	var center: Vector2 = get_cell_center(Vector2(get_cell(get_global_mouse_position())))
	var reach: float = (aiming.radius + 0.5) * CELL_SIZE
	draw_circle(center, reach, Color(aiming.color, 0.22))
	draw_arc(center, reach, 0.0, TAU, 64, aiming.color, 2.0)


## A ring of posts around a carved pillar.
func _draw_shrine(rect: Rect2, color: Color) -> void:
	var center: Vector2 = rect.get_center()
	for index: int in 8:
		var post: Vector2 = center + Vector2.from_angle(TAU * index / 8.0) * 18.0
		draw_circle(post, 3.0, WOOD.darkened(0.2))
	draw_circle(center + Vector2(2, 3), 7.0, SHADOW)
	draw_circle(center, 7.0, color)
	draw_circle(center, 3.0, WOOD)


func _draw_grave(grave: Grave) -> void:
	var center: Vector2 = get_cell_center(Vector2(grave.cell))
	draw_rect(Rect2(center - Vector2(4, 2), Vector2(8, 9)), SOIL)
	draw_rect(Rect2(center - Vector2(4, 7), Vector2(8, 8)), STONE)


func _draw_loose_items() -> void:
	var stored: Dictionary[Item.Kind, int] = {}
	var piles: Dictionary[Vector2i, int] = {}
	var store: Rect2 = Rect2(_sim.storehouse.get_rect())
	var yard: Vector2 = store.end * CELL_SIZE + Vector2(14, -6)
	for item: Item in _sim.items:
		if item.place == Item.Place.STORED:
			var place: int = stored.get(item.kind, 0)
			stored[item.kind] = place + 1
			_draw_stored_item(item, place, yard)
		elif item.place == Item.Place.GROUND:
			var index: int = piles.get(item.cell, 0)
			piles[item.cell] = index + 1
			_draw_item(item, get_cell_center(Vector2(item.cell)) + Vector2(0, index * 5 - 5))
	var food: Vector2 = Vector2(store.position.x, store.end.y) * CELL_SIZE + Vector2(-6, -5)
	for index: int in mini(_sim.larder.size(), 120):
		_draw_item(_sim.larder[index], food + Vector2(-(index / 9) * 5, -(index % 9) * 5))


## The stock is stacked in the yard: logs, then stone, ore and tools in columns.
func _draw_stored_item(item: Item, place: int, yard: Vector2) -> void:
	var columns: Dictionary[Item.Kind, float] = {
		Item.Kind.LOG: 0.0, Item.Kind.STONE: 17.0, Item.Kind.ORE: 25.0, Item.Kind.TOOL: 34.0,
	}
	if place < 9:
		_draw_item(item, yard + Vector2(columns[item.kind], -place * 5))


func _draw_item(item: Item, center: Vector2) -> void:
	match item.kind:
		Item.Kind.LOG:
			_draw_log(center)
		Item.Kind.BERRIES:
			draw_circle(center, 2.4, RIPE_BERRY)
		Item.Kind.GRAIN:
			draw_circle(center, 2.4, RIPE_GRAIN)
		Item.Kind.STONE:
			draw_rect(Rect2(center - Vector2(3, 2.5), Vector2(6, 5)), STONE.darkened(0.15))
		Item.Kind.ORE:
			draw_circle(center, 3.0, ORE)
		Item.Kind.TOOL:
			draw_line(center - Vector2(3, 0), center + Vector2(3, 0), WOOD, 1.5)
			draw_rect(Rect2(center + Vector2(1, -2.5), Vector2(3, 5)), IRON)


func _draw_log(center: Vector2) -> void:
	draw_line(center - Vector2(7, 0), center + Vector2(7, 0), WOOD, 4.0)
	draw_circle(center + Vector2(7, 0), 2.0, CUT_WOOD)


## Shows the finished stages: foundation, frame, walls and roof.
func _draw_building(building: Building) -> void:
	var rect: Rect2 = Rect2(building.get_rect())
	rect = Rect2(rect.position * CELL_SIZE, rect.size * CELL_SIZE).grow(-2.0)
	if building.is_complete():
		draw_rect(Rect2(rect.position + Vector2(5, 6), rect.size), SHADOW)
	draw_rect(rect, EARTH, building.stage >= 1, -1.0 if building.stage >= 1 else 2.0)
	if building.is_complete():
		if building.definition == VillageCouncil.SHRINE:
			_draw_shrine(rect, building.definition.roof_color)
			return
		_draw_roof(rect, building.definition.roof_color)
		_draw_holes(rect, building)
		_draw_smoke(rect, building)
		draw_rect(Rect2(rect.get_center().x - 1.0, rect.end.y - 3.0, 10.0, 5.0), WOOD.darkened(0.3))
		return
	if building.is_ruin:
		_draw_rubble(rect, building.id)
		return
	if building.stage >= 3:
		draw_rect(rect.grow(-3.0), WALL, false, 6.0)
	if building.stage >= 2:
		for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
			var post: Vector2 = rect.position + rect.size * corner
			draw_rect(Rect2(post - Vector2(4, 4), Vector2(8, 8)), WOOD)
		draw_rect(rect, WOOD, false, 3.0)
	var delivered: Dictionary[Item.Kind, int] = {}
	for item: Item in building.materials:
		var place: int = delivered.get(item.kind, 0)
		delivered[item.kind] = place + 1
		# What the finished stages used up is already part of the building.
		var waiting: int = place - building.definition.get_needed_through_stage(
				item.kind, building.stage - 1)
		if waiting >= 0:
			var side: float = 14.0 if item.kind == Item.Kind.LOG else 34.0
			_draw_item(item, rect.position + Vector2(side, 10 + waiting * 6))
	var bar: Rect2 = Rect2(rect.position - Vector2(0, 9), Vector2(rect.size.x, 4))
	draw_rect(bar, SHADOW)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * building.get_stage_progress(), 4)), HIGHLIGHT)


func _draw_roof(rect: Rect2, color: Color) -> void:
	var middle: float = rect.get_center().y
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, rect.size.y / 2.0)), color.lightened(0.1))
	draw_rect(Rect2(rect.position.x, middle, rect.size.x, rect.size.y / 2.0), color.darkened(0.12))
	draw_line(Vector2(rect.position.x, middle), Vector2(rect.end.x, middle), color.darkened(0.35), 2.0)


## Dark holes spread over the roof as a building falls apart.
func _draw_holes(rect: Rect2, building: Building) -> void:
	var holes: int = floori((Building.WORN - building.condition) * 10.0) + 1
	for index: int in clampi(holes, 0, 8):
		var spot: Vector2 = Vector2(
				float(hash(building.id * 31 + index) % 80 + 10) / 100.0,
				float(hash(building.id * 57 + index) % 70 + 10) / 100.0)
		draw_rect(Rect2(rect.position + rect.size * spot, Vector2(6, 5)), SOIL.darkened(0.55))


## Smoke rises from a smithy while someone is forging.
func _draw_smoke(rect: Rect2, building: Building) -> void:
	if building.definition != VillageCouncil.SMITHY or building.workbench.is_free():
		return
	for index: int in 4:
		var rise: float = fmod((_sim.tick + _tick_fraction) / 14.0 + index / 4.0, 1.0)
		var puff: Vector2 = rect.position + Vector2(10.0 + sin(rise * 5.0) * 3.0, 6.0 - rise * 26.0)
		draw_circle(puff, 3.0 + rise * 4.0, Color(0.85, 0.85, 0.85, 0.6 * (1.0 - rise)))


func _draw_rubble(rect: Rect2, seed_number: int) -> void:
	for index: int in 9:
		var spot: Vector2 = Vector2(
				float(hash(seed_number * 13 + index) % 80 + 10) / 100.0,
				float(hash(seed_number * 29 + index) % 80 + 10) / 100.0)
		var beam: Vector2 = Vector2.from_angle(float(hash(seed_number + index) % 628) / 100.0) * 7.0
		var middle: Vector2 = rect.position + rect.size * spot
		draw_line(middle - beam, middle + beam, WOOD.darkened(0.25), 3.0)


## Travellers carry their belongings on their back.
func _draw_bundle(traveller: Villager) -> void:
	var point: Vector2 = _get_villager_point(traveller) - Vector2(6, 1)
	draw_circle(point, 5.0, EARTH)
	draw_circle(point - Vector2(1, 1), 3.0, CUT_WOOD)


func _draw_villager(villager: Villager) -> void:
	var point: Vector2 = _get_villager_point(villager)
	# Children grow into their adult size.
	var years: float = float(_sim.tick - villager.birth_tick) / Calendar.TICKS_PER_YEAR
	var size: float = lerpf(0.5, 1.0, clampf(years / Villager.ADULT_AGE, 0.0, 1.0))
	draw_circle(point + Vector2(1.5, 3) * size, 6.0 * size, SHADOW)
	draw_circle(point, 6.0 * size, JOB_COLORS[villager.job])
	# The face turns grey as their health fails.
	draw_circle(point - Vector2(0, 4) * size, 3.8 * size, Color.DIM_GRAY.lerp(SKIN, villager.health))
	if villager.is_sick():
		draw_circle(point + Vector2(6, -8) * size, 2.6, SICK)
		draw_circle(point - Vector2(0, 4) * size, 3.8 * size, Color(SICK, 0.45))
	if villager.is_starving():
		draw_arc(point, 9.0 * size, 0.0, TAU, 20, Color.CRIMSON, 1.5)
	for index: int in villager.carried.size():
		var is_heavy: bool = not villager.carried[index].is_food()
		var place: Vector2 = Vector2(0, 2 + index * 4) if is_heavy else (
				Vector2(index % 3 * 4 - 4, 2 + index / 3 * 4))
		_draw_item(villager.carried[index], point + place)
	if not villager.is_moving() and villager.task != null and villager.task.is_working():
		_draw_tool(point, villager.tool_life > 0.0)


## A tool that swings with simulation time, so it freezes when the game is paused.
func _draw_tool(point: Vector2, has_tool: bool) -> void:
	var angle: float = sin((_sim.tick + _tick_fraction) * 0.9) * 0.8 - 0.6
	var tip: Vector2 = point + Vector2.from_angle(angle) * 13.0
	draw_line(point + Vector2(3, 0), tip, WOOD.darkened(0.3), 2.0)
	draw_circle(tip, 3.5 if has_tool else 2.0, IRON if has_tool else STONE)


func _draw_selection() -> void:
	if selected is Villager:
		var villager: Villager = selected
		draw_arc(_get_villager_point(villager), 11.0, 0.0, TAU, 32, HIGHLIGHT, 2.0)
	elif selected is Building:
		var building: Building = selected
		var rect: Rect2 = Rect2(building.get_rect())
		draw_rect(Rect2(rect.position * CELL_SIZE, rect.size * CELL_SIZE).grow(3.0), HIGHLIGHT, false, 2.0)
	elif selected is Field:
		var field: Field = selected
		var land: Rect2 = Rect2(field.get_rect())
		draw_rect(Rect2(land.position * CELL_SIZE, land.size * CELL_SIZE).grow(2.0), HIGHLIGHT, false, 2.0)
	elif selected is Wolf:
		var wolf: Wolf = selected
		draw_arc(get_cell_center(wolf.get_position(_tick_fraction)), 14.0, 0.0, TAU, 32, HIGHLIGHT, 2.0)
	elif selected is GroundSpot:
		var spot: GroundSpot = selected
		draw_rect(Rect2(Vector2(spot.cell) * CELL_SIZE, Vector2(CELL_SIZE, CELL_SIZE)), HIGHLIGHT, false, 2.0)
	elif selected is ForestTree or selected is BerryBush or selected is Rock or selected is Grave:
		var cell: Vector2i = selected.get(&"cell")
		draw_arc(get_cell_center(Vector2(cell)), 14.0, 0.0, TAU, 32, HIGHLIGHT, 2.0)


func _get_villager_point(villager: Villager) -> Vector2:
	return get_cell_center(villager.get_position(_tick_fraction))
