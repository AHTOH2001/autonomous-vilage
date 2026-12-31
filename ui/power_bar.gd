class_name PowerBar
extends PanelContainer
## Shows the spirit's strength and one button for each power.

signal power_chosen(power: PowerDefinition)

const FIRST_KEYS: Array[String] = ["Z", "X", "C", "V", "B"]

var _buttons: Dictionary[PowerDefinition, Button] = {}

@onready var _strength_label: Label = %StrengthLabel
@onready var _strength: ProgressBar = %Strength
@onready var _button_list: VBoxContainer = %Buttons
@onready var _belief: Label = %Belief
@onready var _slow_down: CheckBox = %SlowDown


func _ready() -> void:
	for index: int in Spirit.POWERS.size():
		var power: PowerDefinition = Spirit.POWERS[index]
		var button: Button = Button.new()
		button.text = "%s  %s  (%d)" % [FIRST_KEYS[index], power.display_name, roundi(power.cost)]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_color_override(&"font_color", power.color)
		button.pressed.connect(power_chosen.emit.bind(power))
		_button_list.add_child(button)
		_buttons[power] = button


func wants_slow_danger() -> bool:
	return _slow_down.button_pressed


func update_from(sim: Simulation, aiming: PowerDefinition) -> void:
	_strength_label.text = "Your strength %d" % floori(sim.spirit.strength)
	_strength.value = sim.spirit.strength
	_belief.text = InspectorText.describe_belief(sim)
	for power: PowerDefinition in _buttons:
		var obstacle: String = sim.spirit.get_obstacle(power, sim.tick)
		var button: Button = _buttons[power]
		button.disabled = not obstacle.is_empty()
		button.set_pressed_no_signal(power == aiming)
		var tip: String = power.description if obstacle.is_empty() else (
				"%s\n%s" % [power.description, obstacle])
		# Setting the same tip again would hide the one that is showing.
		if button.tooltip_text != tip:
			button.tooltip_text = tip
