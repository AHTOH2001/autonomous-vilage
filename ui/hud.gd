class_name Hud
extends CanvasLayer
## Panels and buttons. It reports what was pressed and lets main.gd act on it.

signal speed_chosen(index: int)
signal new_run_requested(seed_text: String)

const HISTORY_LINES: int = 6

@onready var _status: Label = %Status
@onready var _seed_edit: LineEdit = %SeedEdit
@onready var _replay_button: Button = %ReplayButton
@onready var _random_button: Button = %RandomButton
@onready var _inspector: RichTextLabel = %Inspector
@onready var _history: Label = %History
@onready var _speed_buttons: Array[Button] = [%Pause, %Normal, %Fast, %Fastest]


func _ready() -> void:
	for index: int in _speed_buttons.size():
		_speed_buttons[index].pressed.connect(speed_chosen.emit.bind(index))
	_replay_button.pressed.connect(_request_typed_seed)
	_seed_edit.text_submitted.connect(func(_text: String) -> void: _request_typed_seed())
	_random_button.pressed.connect(func() -> void: new_run_requested.emit(""))


func show_speed(index: int) -> void:
	_speed_buttons[index].button_pressed = true


func show_seed(run_seed: int) -> void:
	_seed_edit.text = str(run_seed)


func update_from(sim: Simulation, selected: RefCounted) -> void:
	_status.text = "Day %d    People %d    Stored logs %d    Houses %d" % [
		sim.get_day(),
		sim.villagers.size(),
		sim.count_logs(TimberLog.Place.STORED),
		sim.count_buildings(&"house"),
	]
	var description: String = InspectorText.describe(sim, selected)
	if _inspector.text != description:
		_inspector.text = description
	_history.text = "\n".join(sim.history.slice(-HISTORY_LINES))


func _request_typed_seed() -> void:
	_seed_edit.release_focus()
	new_run_requested.emit(_seed_edit.text)
