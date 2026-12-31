class_name CameraRig
extends Camera2D
## Moves with the keyboard or by dragging, and zooms towards the pointer.

const MOVE_SPEED: float = 700.0
const ZOOM_STEP: float = 1.15
const MIN_ZOOM: float = 0.4
const MAX_ZOOM: float = 4.0

var _bounds: Rect2


func set_bounds(bounds: Rect2) -> void:
	_bounds = bounds


func _process(delta: float) -> void:
	var direction: Vector2 = Input.get_vector(
			&"camera_left", &"camera_right", &"camera_up", &"camera_down")
	_move_by(direction * MOVE_SPEED * delta / zoom.x)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event
		if motion.button_mask & (MOUSE_BUTTON_MASK_MIDDLE | MOUSE_BUTTON_MASK_RIGHT):
			_move_by(-motion.relative / zoom.x)
	elif event.is_action_pressed(&"zoom_in"):
		_zoom_by(ZOOM_STEP)
	elif event.is_action_pressed(&"zoom_out"):
		_zoom_by(1.0 / ZOOM_STEP)


func _move_by(offset_change: Vector2) -> void:
	position = (position + offset_change).clamp(_bounds.position, _bounds.end)


func _zoom_by(factor: float) -> void:
	var pointer: Vector2 = get_viewport().get_mouse_position() - get_viewport_rect().size / 2.0
	var old_zoom: float = zoom.x
	var new_zoom: float = clampf(old_zoom * factor, MIN_ZOOM, MAX_ZOOM)
	zoom = Vector2(new_zoom, new_zoom)
	_move_by(pointer / old_zoom - pointer / new_zoom)
