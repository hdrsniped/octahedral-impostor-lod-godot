extends Camera3D

# --- Free flight ---
const SPEED := 9.0
const BOOST := 4.0
const LOOK_SPEED := 0.003
const MIN_SPEED := 0.5
const MAX_SPEED := 90.0
const FLOOR_HEIGHT := 0.4

var _speed := SPEED
var _yaw := 0.0
var _pitch := 0.0
var _looking := false


func _ready() -> void:
	_pitch = rotation.x
	_yaw = rotation.y


func _exit_tree() -> void:
	_looking = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_looking = event.pressed
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _looking else Input.MOUSE_MODE_VISIBLE
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_speed = minf(_speed * 1.25, MAX_SPEED)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_speed = maxf(_speed / 1.25, MIN_SPEED)
	elif event is InputEventMouseMotion and _looking:
		_yaw -= event.relative.x * LOOK_SPEED
		_pitch = clampf(_pitch - event.relative.y * LOOK_SPEED, -1.5, 1.5)
		rotation = Vector3(_pitch, _yaw, 0.0)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_looking = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	var move := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		move.z -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		move.z += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		move.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		move.x += 1.0
	if Input.is_physical_key_pressed(KEY_Q):
		move.y -= 1.0
	if Input.is_physical_key_pressed(KEY_E):
		move.y += 1.0
	if move == Vector3.ZERO:
		return
	var boost := BOOST if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0
	global_position += global_transform.basis * move.normalized() * _speed * boost * delta
	global_position.y = maxf(global_position.y, FLOOR_HEIGHT)
