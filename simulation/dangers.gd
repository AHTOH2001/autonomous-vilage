class_name Dangers
extends RefCounted
## Runs everything that can go badly wrong. Each danger lives in its own class and
## grows out of the state of the world: weather, forest, crowding and hunger.

## Something new went wrong. The view uses it to warn the player.
signal struck(text: String, cell: Vector2i)

const INTERVAL: int = 10
const ALARM_INTERVAL: int = 40

## Tests turn this off to watch one rule at a time.
var is_enabled: bool = true
var fire: FireDanger = FireDanger.new()
var flood: FloodDanger = FloodDanger.new()
var storm: StormDanger = StormDanger.new()
var sickness: SicknessDanger = SicknessDanger.new()
var wolves: WolfDanger = WolfDanger.new()
## How often each danger struck.
var counts: Dictionary[String, int] = {}


func start_season(sim: Simulation) -> void:
	if not is_enabled:
		return
	storm.start_season(sim)
	flood.start_season(sim)
	fire.start_season(sim)
	wolves.start_season(sim)


func step(sim: Simulation) -> void:
	if not is_enabled:
		return
	wolves.move(sim)
	if sim.tick % INTERVAL != 0:
		return
	storm.update(sim)
	flood.update(sim)
	fire.update(sim)
	sickness.update(sim)
	wolves.update(sim)
	if sim.tick % ALARM_INTERVAL == 0:
		fire.raise_alarm(sim)
		wolves.raise_alarm(sim)


func report(sim: Simulation, kind: String, text: String, cell: Vector2i) -> void:
	counts[kind] = counts.get(kind, 0) + 1
	sim.log_event(text)
	struck.emit(text, cell)


## Short names of what is going on right now.
func get_current(sim: Simulation) -> Array[String]:
	var current: Array[String] = []
	if not fire.flames.is_empty():
		current.append("Fire")
	if flood.is_flooding():
		current.append("Flood")
	if storm.is_blowing(sim.tick):
		current.append("Storm")
	var sick: int = sickness.count_sick(sim)
	if sick > 0:
		current.append("%d sick" % sick)
	if not wolves.pack.is_empty():
		current.append("Wolves")
	return current


## Calls the nearest adults away from ordinary work. They then decide for themselves.
static func call_for_help(sim: Simulation, cell: Vector2i, amount: int, reach: float) -> void:
	var near: Array[Villager] = sim.villagers.filter(func(villager: Villager) -> bool:
			return (villager.is_adult(sim.tick) and not villager.is_sick()
					and Vector2(villager.cell).distance_to(Vector2(cell)) <= reach))
	near.sort_custom(func(a: Villager, b: Villager) -> bool:
			var distance_a: float = Vector2(a.cell).distance_squared_to(Vector2(cell))
			var distance_b: float = Vector2(b.cell).distance_squared_to(Vector2(cell))
			return distance_a < distance_b or (distance_a == distance_b and a.id < b.id))
	for villager: Villager in near.slice(0, amount):
		if villager.task != null and not villager.task.is_urgent():
			VillagerBody.abandon(villager)
