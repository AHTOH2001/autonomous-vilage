extends Node
## Runs the clock and connects the simulation, the view and the panels.

const POWER_ACTIONS: Array[StringName] = [
	&"power_1", &"power_2", &"power_3", &"power_4", &"power_5",
]
## The right button also drags the camera, so a small slip still counts as a click.
const CLICK_SLIP: float = 6.0
const SPEEDS: Array[float] = [0.0, 1.0, 3.0, 10.0, 30.0]
## Caps the work in one frame, so a slow computer slows down instead of freezing.
const MAX_TICKS_PER_FRAME: int = 20

var _sim: Simulation
var _speed_index: int = 1
var _speed_before_pause: int = 1
var _pending_ticks: float = 0.0
var _right_press_position: Vector2
var _last_saved_year: int = 1

@onready var _world_view: WorldView = %WorldView
@onready var _camera: CameraRig = %CameraRig
@onready var _hud: Hud = %Hud
@onready var _menu: GameMenu = %GameMenu


func _ready() -> void:
	_hud.speed_chosen.connect(_set_speed)
	_hud.look_requested.connect(_look_at)
	_hud.power_chosen.connect(_aim)
	_hud.menu_requested.connect(_open_menu)
	_menu.new_run_requested.connect(_on_new_run_requested)
	_menu.save_requested.connect(_on_save_requested)
	_menu.load_requested.connect(_on_load_requested)
	_set_speed(1)
	_start_run(_get_random_seed())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _sim != null:
		_save_automatically()


func _process(delta: float) -> void:
	_pending_ticks += delta * Simulation.TICKS_PER_SECOND * SPEEDS[_speed_index]
	_pending_ticks = minf(_pending_ticks, MAX_TICKS_PER_FRAME)
	while _pending_ticks >= 1.0:
		_sim.step()
		_pending_ticks = maxf(_pending_ticks - 1.0, 0.0)
	if Calendar.get_year(_sim.tick) > _last_saved_year:
		_save_automatically()
	_world_view.refresh(_pending_ticks)
	_hud.update_from(_sim, _world_view.selected, _world_view.aiming)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		_set_speed(_speed_before_pause if _speed_index == 0 else 0)
	elif event.is_action_pressed(&"speed_normal"):
		_set_speed(1)
	elif event.is_action_pressed(&"speed_fast"):
		_set_speed(2)
	elif event.is_action_pressed(&"speed_fastest"):
		_set_speed(3)
	elif event.is_action_pressed(&"speed_lightning"):
		_set_speed(4)
	elif event.is_action_pressed(&"select"):
		_act_at(_get_world_point(event))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_handle_right_button(event)
	elif event.is_action_pressed(&"cancel"):
		if _world_view.aiming != null:
			_world_view.aiming = null
		else:
			_open_menu()
	else:
		for index: int in POWER_ACTIONS.size():
			if event.is_action_pressed(POWER_ACTIONS[index]):
				_aim(Spirit.POWERS[index])


## Choosing the same power again puts it away.
func _aim(power: PowerDefinition) -> void:
	var is_usable: bool = _sim.spirit.get_obstacle(power, _sim.tick).is_empty()
	_world_view.aiming = power if is_usable and _world_view.aiming != power else null


## Uses the chosen power, or selects what was clicked if there is none.
func _act_at(point: Vector2) -> void:
	if _world_view.aiming == null:
		_world_view.selected = _world_view.find_at(point)
	elif _sim.spirit.use_power(_sim, _world_view.aiming, WorldView.get_cell(point)):
		_world_view.aiming = null


## A right click puts the chosen power away. Dragging the camera does not.
func _handle_right_button(event: InputEventMouseButton) -> void:
	if event.pressed:
		_right_press_position = event.position
	elif event.position.distance_to(_right_press_position) <= CLICK_SLIP:
		_world_view.aiming = null


## The place in the world under a click.
func _get_world_point(event: InputEvent) -> Vector2:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null:
		return _world_view.get_global_mouse_position()
	return _world_view.get_canvas_transform().affine_inverse() * click.position


func _start_run(run_seed: int) -> void:
	_show_run(Simulation.new(run_seed))


## Puts a new or a loaded world on the screen.
func _show_run(sim: Simulation) -> void:
	_sim = sim
	_sim.dangers.struck.connect(_on_something_happened)
	_sim.newcomers.noticed.connect(_on_something_happened)
	_last_saved_year = Calendar.get_year(_sim.tick)
	_pending_ticks = 0.0
	_world_view.show_simulation(_sim)
	_camera.set_bounds(_world_view.get_world_rect())
	_camera.position = WorldView.get_cell_center(Vector2(_sim.storehouse.get_door_cell()))
	_hud.clear_alert()


func _look_at(cell: Vector2i) -> void:
	_camera.position = WorldView.get_cell_center(Vector2(cell))


## At high speed a fire would be over before anyone saw it.
func _on_something_happened(text: String, cell: Vector2i) -> void:
	_hud.announce_danger(text, cell)
	if _speed_index > 1 and _hud.wants_slow_danger():
		_set_speed(1)
		_pending_ticks = 0.0


func _set_speed(index: int) -> void:
	if index == 0 and _speed_index != 0:
		_speed_before_pause = _speed_index
	_speed_index = index
	_hud.show_speed(index)


## The game stands still while the menu is open.
func _open_menu() -> void:
	_menu.open(_sim)


## A run that has barely begun is not worth replacing an older save.
func _save_automatically() -> void:
	_last_saved_year = Calendar.get_year(_sim.tick)
	if _last_saved_year == 1:
		return
	var problem: String = SaveStore.save_game(_sim, true)
	if not problem.is_empty():
		push_warning(problem)


func _on_save_requested() -> void:
	var problem: String = SaveStore.save_game(_sim)
	_menu.show_message("Saved." if problem.is_empty() else problem)


func _on_load_requested(path: String) -> void:
	var loaded: Simulation = SaveStore.load_game(path)
	if loaded == null:
		_menu.show_message("This save cannot be read.")
		return
	_save_automatically()
	_show_run(loaded)
	_menu.close()


func _on_new_run_requested(seed_text: String) -> void:
	_save_automatically()
	_menu.close()
	if seed_text.is_empty():
		_start_run(_get_random_seed())
	else:
		# Words work as seeds too.
		_start_run(seed_text.to_int() if seed_text.is_valid_int() else seed_text.hash())


func _get_random_seed() -> int:
	return randi_range(1, 999_999)
