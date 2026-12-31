class_name Hud
extends CanvasLayer
## Panels and buttons. It reports what was pressed and lets main.gd act on it.

signal speed_chosen(index: int)
signal new_run_requested(seed_text: String)
signal look_requested(cell: Vector2i)
signal power_chosen(power: PowerDefinition)

const HISTORY_LINES: int = 7
const WEATHER_HINTS: Dictionary[String, String] = {
	"Dry": "A dry year. Harvests are poor and fires spread easily. Rain helps.",
	"Ordinary": "An ordinary year with an average harvest. A little rain helps.",
	"Mild": "A mild year, the best weather for grain. More rain would only do harm.",
	"Wet and cold": "A wet and cold year. Harvests are smaller, and storms and floods are likely. Rain does harm, and a drought can even help.",
}
const SUPPLIES_HINT: String = "Meals: food in the storehouse. Each person eats several every season.\nLogs: for buildings, repairs and tools.\nStone: for smithies and granaries.\nTools: spare ones, waiting for someone to fetch them."

@onready var _status: Label = %Status
@onready var _seed_edit: LineEdit = %SeedEdit
@onready var _replay_button: Button = %ReplayButton
@onready var _random_button: Button = %RandomButton
@onready var _inspector: RichTextLabel = %Inspector
@onready var _history: Label = %History
@onready var _alert: Alert = %Alert
@onready var _power_bar: PowerBar = %PowerBar
@onready var _speed_buttons: Array[Button] = [%Pause, %Normal, %Fast, %Fastest, %Lightning]


func _ready() -> void:
	for index: int in _speed_buttons.size():
		_speed_buttons[index].pressed.connect(speed_chosen.emit.bind(index))
	_alert.look_requested.connect(look_requested.emit)
	_power_bar.power_chosen.connect(power_chosen.emit)
	_replay_button.pressed.connect(_request_typed_seed)
	_seed_edit.text_submitted.connect(func(_text: String) -> void: _request_typed_seed())
	_random_button.pressed.connect(func() -> void: new_run_requested.emit(""))


func show_speed(index: int) -> void:
	_speed_buttons[index].button_pressed = true


func announce_danger(text: String, cell: Vector2i) -> void:
	_alert.announce(text, cell)


func wants_slow_danger() -> bool:
	return _power_bar.wants_slow_danger()


func show_seed(run_seed: int) -> void:
	_alert.clear()
	_seed_edit.text = str(run_seed)


func update_from(sim: Simulation, selected: RefCounted, aiming: PowerDefinition) -> void:
	_power_bar.update_from(sim, aiming)
	_alert.update_from(sim)
	_status.text = "%s (%s)    People %d    Meals %d    Logs %d    Stone %d    Tools %d" % [
		Calendar.describe(sim.tick),
		sim.weather.to_lower(),
		sim.villagers.size(),
		sim.larder.size(),
		sim.count_placed(Item.Kind.LOG, Item.Place.STORED),
		sim.count_placed(Item.Kind.STONE, Item.Place.STORED),
		sim.count_placed(Item.Kind.TOOL, Item.Place.STORED),
	]
	var hint: String = "%s\n\n%s" % [WEATHER_HINTS.get(sim.weather, ""), SUPPLIES_HINT]
	# Setting the same hint again would hide the one that is showing.
	if _status.tooltip_text != hint:
		_status.tooltip_text = hint
	var description: String = InspectorText.describe(sim, selected)
	if _inspector.text != description:
		_inspector.text = description
	_history.text = "\n".join(sim.history.slice(-HISTORY_LINES))


func _request_typed_seed() -> void:
	_seed_edit.release_focus()
	new_run_requested.emit(_seed_edit.text)
