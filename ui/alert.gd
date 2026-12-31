class_name Alert
extends VBoxContainer
## Warns about danger. Pressing the warning shows where it is.

signal look_requested(cell: Vector2i)

const SHOWN_SECONDS: float = 12.0

var _cell: Vector2i
var _seconds_left: float = 0.0

@onready var _current: Label = %Current
@onready var _news: Button = %News


func _ready() -> void:
	_news.pressed.connect(func() -> void: look_requested.emit(_cell))
	_news.hide()


func _process(delta: float) -> void:
	_seconds_left -= delta
	if _seconds_left <= 0.0:
		_news.hide()


func announce(text: String, cell: Vector2i) -> void:
	_cell = cell
	_news.text = "%s  Show me" % text
	_news.show()
	_seconds_left = SHOWN_SECONDS


func clear() -> void:
	_seconds_left = 0.0


func update_from(sim: Simulation) -> void:
	_current.text = "   ".join(sim.dangers.get_current(sim))
