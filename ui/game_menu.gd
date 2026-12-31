class_name GameMenu
extends CanvasLayer
## Saved games, new runs and the written history. The game is paused while it is open.

signal save_requested
signal load_requested(path: String)
signal new_run_requested(seed_text: String)

const HISTORY_HEADING_COLOR: String = "e8c878"

var _sim: Simulation
var _saves: Array[SaveInfo] = []
var _is_sure_to_delete: bool = false

@onready var _save_list: ItemList = %SaveList
@onready var _save_button: Button = %SaveButton
@onready var _load_button: Button = %LoadButton
@onready var _delete_button: Button = %DeleteButton
@onready var _seed_edit: LineEdit = %SeedEdit
@onready var _replay_button: Button = %ReplayButton
@onready var _random_button: Button = %RandomButton
@onready var _message: Label = %Message
@onready var _history: RichTextLabel = %History
@onready var _close_button: Button = %CloseButton


func _ready() -> void:
	hide()
	_save_button.pressed.connect(save_requested.emit)
	_load_button.pressed.connect(_load_selected)
	_save_list.item_activated.connect(func(_index: int) -> void: _load_selected())
	_save_list.item_selected.connect(func(_index: int) -> void: _update_buttons())
	_delete_button.pressed.connect(_delete_selected)
	_replay_button.pressed.connect(_request_typed_seed)
	_seed_edit.text_submitted.connect(func(_text: String) -> void: _request_typed_seed())
	_random_button.pressed.connect(func() -> void: new_run_requested.emit(""))
	_close_button.pressed.connect(close)


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"cancel"):
		close()
		get_viewport().set_input_as_handled()


func open(sim: Simulation) -> void:
	_sim = sim
	_seed_edit.text = str(sim.run_seed)
	_history.text = _write_history(sim)
	_message.text = ""
	_refresh_saves()
	show()
	get_tree().paused = true


func close() -> void:
	hide()
	get_tree().paused = false


func show_message(text: String) -> void:
	_message.text = text
	_refresh_saves()


func _refresh_saves() -> void:
	_saves = SaveStore.list_saves()
	_save_list.clear()
	for info: SaveInfo in _saves:
		_save_list.add_item(info.describe())
	_update_buttons()


func _update_buttons() -> void:
	_is_sure_to_delete = false
	_delete_button.text = "Delete"
	_load_button.disabled = _get_selected() == null
	_delete_button.disabled = _load_button.disabled


func _get_selected() -> SaveInfo:
	var selected: PackedInt32Array = _save_list.get_selected_items()
	return _saves[selected[0]] if not selected.is_empty() else null


func _load_selected() -> void:
	if _get_selected() != null:
		load_requested.emit(_get_selected().path)


## A deleted save cannot come back, so it takes a second click.
func _delete_selected() -> void:
	if not _is_sure_to_delete:
		_is_sure_to_delete = true
		_delete_button.text = "Really delete?"
		return
	SaveStore.delete_save(_get_selected().path)
	show_message("Deleted.")


func _request_typed_seed() -> void:
	new_run_requested.emit(_seed_edit.text)


static func _write_history(sim: Simulation) -> String:
	var lines: Array[String] = []
	for index: int in sim.chapters.size():
		var chapter: Chapter = sim.chapters[index]
		var is_last: bool = index == sim.chapters.size() - 1
		var end: int = sim.history.size() if is_last else sim.chapters[index + 1].first_event
		lines.append("[color=#%s][b]%s[/b][/color]\n" % [HISTORY_HEADING_COLOR, chapter.describe()])
		lines.append_array(sim.history.slice(chapter.first_event, end))
		lines.append("")
	return "\n".join(lines)
