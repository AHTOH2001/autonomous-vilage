class_name Villager
extends RefCounted
## One person: their body, family, work and what they are doing now.

enum Job { CHILD, FORAGER, FARMER, WOODCUTTER, BUILDER, MINER, SMITH }
enum Sex { FEMALE, MALE }

const JOB_NAMES: Dictionary[Job, String] = {
	Job.CHILD: "Child",
	Job.FORAGER: "Forager",
	Job.FARMER: "Farmer",
	Job.WOODCUTTER: "Woodcutter",
	Job.BUILDER: "Builder",
	Job.MINER: "Miner",
	Job.SMITH: "Smith",
}
## From this age they look for berries when they are hungry.
const SELF_RELIANT_AGE: int = 4
const HELPER_AGE: int = 7
const ADULT_AGE: int = 14
## How fast people work in a trade that is not theirs, and when they are new to their own.
const UNTRAINED: float = 0.4
const NEWCOMER: float = 0.6
const TAUGHT_BY_PARENT: float = 0.8
const YEARS_TO_MASTER: float = 3.0
## A tool speeds up its owner's own trade until it is worn out.
const TOOL_BONUS: float = 1.4
const TOOL_LIFE: float = 3000.0
const HEAVY_LIMIT: int = 2
const FOOD_LIMIT: int = 6
const TICKS_PER_CELL: float = 4.0
const LOADED_SLOWDOWN: float = 1.25
const WADING_SLOWDOWN: float = 2.0
const CHILD_SLOWDOWN: float = 1.4

## Hunger rises from 0 to 1 in this many ticks. At 1 their health starts to fail.
const TICKS_TO_STARVING: float = 600.0
const HUNGER_PER_MEAL: float = 0.5
const HUNGRY: float = 0.5
const CHILD_APPETITE: float = 0.6
## People without a home burn more energy to stay warm in winter.
const COLD_APPETITE: float = 1.5
const TICKS_TO_DEATH: float = 1200.0
const TICKS_TO_RECOVER: float = 1800.0

var id: int
var name: String
var sex: Sex
var job: Job = Job.CHILD
var birth_tick: int
var parents: Array[Villager] = []
var partner: Villager
var home: Building
var last_birth_tick: int = -Calendar.TICKS_PER_YEAR
var hunger: float = 0.0
var health: float = 1.0
## How well their body copes with hunger. 1 is average.
var toughness: float = 1.0
## How willing they are to do work that is not their own trade.
var helpfulness: float = 0.3
var job_start_tick: int = 0
## Why they have this job, and the parent they learned it from, if any.
var job_reason: String = ""
var follows: Villager
var workplace: Building
## Ticks of work left in their tool.
var tool_life: float = 0.0
## How long they went without food as a child. It shapes who they become.
var starving_ticks_as_child: int = 0
## How readily they see a will behind strange events.
var superstition: float = 0.5
## From 0 to 1, how sure they are that a spirit is at work.
var awe: float = 0.0
## From -1 for fear to 1 for trust.
var opinion: float = 0.0
## Ticks until a sickness is over. 0 means healthy.
var sick_ticks: int = 0
var immune_until: int = -1
## Claimed by whoever is nursing them.
var care: Claimable = Claimable.new()
## What last hurt them, which is what they die of if it comes to that.
var last_harm: String = "hunger"
var is_wading: bool = false
var memories: Array[String] = []
var last_prayer_tick: int = -Calendar.TICKS_PER_YEAR
## When they last saw the spirit act, and what they felt.
var noticed_tick: int = -Calendar.TICKS_PER_YEAR
var noticed_feeling: float = 0.0

var cell: Vector2i
var path: Array[Vector2i] = []
var destination: Vector2i
## From 0 to 1, how far they are towards the first cell of the path.
var move_progress: float = 0.0
var carried: Array[Item] = []
var task: VillagerTask
## Everything they considered at the last decision, best first.
var options: Array[VillagerTask] = []


func _init(
		villager_id: int, villager_name: String, villager_sex: Sex,
		born: int, at_cell: Vector2i) -> void:
	id = villager_id
	name = villager_name
	sex = villager_sex
	birth_tick = born
	cell = at_cell
	destination = at_cell


func get_age(tick: int) -> int:
	return floori(float(tick - birth_tick) / Calendar.TICKS_PER_YEAR)


func is_adult(tick: int) -> bool:
	return get_age(tick) >= ADULT_AGE


func get_job_name() -> String:
	return JOB_NAMES[job]


func take_job(new_job: Job, tick: int) -> void:
	job = new_job
	job_start_tick = tick


## Speed of work, from slow for someone untrained to 1 for a master.
func get_efficiency(trade: Job, tick: int) -> float:
	if trade == Job.CHILD:
		return 1.0
	if trade != job:
		return UNTRAINED
	return get_skill(tick) * (TOOL_BONUS if tool_life > 0.0 else 1.0)


## From NEWCOMER to 1 for a master. People taught by a parent start higher.
func get_skill(tick: int) -> float:
	var years: float = float(tick - job_start_tick) / Calendar.TICKS_PER_YEAR
	var start: float = NEWCOMER if follows == null else TAUGHT_BY_PARENT
	return lerpf(start, 1.0, clampf(years / YEARS_TO_MASTER, 0.0, 1.0))


func is_hungry() -> bool:
	return hunger >= HUNGRY


## True if they can walk this many cells before hunger makes them suffer.
func can_travel(cells: float) -> bool:
	return hunger + cells * TICKS_PER_CELL * LOADED_SLOWDOWN / TICKS_TO_STARVING < 0.9


func is_starving() -> bool:
	return hunger >= 1.0


func is_sick() -> bool:
	return sick_ticks > 0


func hurt(amount: float, cause: String) -> void:
	health -= amount
	last_harm = cause


func is_moving() -> bool:
	return not path.is_empty()


func eat_meal() -> void:
	hunger = maxf(hunger - HUNGER_PER_MEAL, 0.0)


## One tick of living: getting hungry, weakening or recovering.
func live(tick: int) -> void:
	var appetite: float = 1.0 if is_adult(tick) else CHILD_APPETITE
	if home == null and Calendar.get_season(tick) == Calendar.Season.WINTER:
		appetite *= COLD_APPETITE
	hunger = minf(hunger + appetite / TICKS_TO_STARVING, 1.0)
	if is_starving():
		if job == Job.CHILD:
			starving_ticks_as_child += 1
		hurt(1.0 / (TICKS_TO_DEATH * toughness), "hunger")
	elif not is_sick():
		health = minf(health + 1.0 / TICKS_TO_RECOVER, 1.0)


func is_family_of(other: Villager) -> bool:
	if parents.has(other) or other.parents.has(self):
		return true
	for parent: Villager in parents:
		if other.parents.has(parent):
			return true
	return false


## Progress gained each tick towards the next cell.
func get_move_rate() -> float:
	if path.is_empty():
		return 0.0
	var ticks: float = TICKS_PER_CELL * Vector2(cell).distance_to(Vector2(path[0]))
	if not carried.is_empty():
		ticks *= LOADED_SLOWDOWN
	if is_wading:
		ticks *= WADING_SLOWDOWN
	if job == Job.CHILD:
		ticks *= CHILD_SLOWDOWN
	return 1.0 / ticks


## Position in cells. tick_fraction smooths movement between two ticks.
func get_position(tick_fraction: float = 0.0) -> Vector2:
	if path.is_empty():
		return Vector2(cell)
	var progress: float = minf(move_progress + get_move_rate() * tick_fraction, 1.0)
	return Vector2(cell).lerp(Vector2(path[0]), progress)
