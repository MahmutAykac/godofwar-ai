extends Node
## InputManager: klavye + fare + gamepad (Xbox / PS düzeni) girdi yönetimi.
## Tüm eylemler kodla InputMap'e eklenir. Tek seferlik basışlar kısa bir süre
## tamponlanır (input buffer); böylece hit-stop ya da animasyon sırasında yapılan
## basışlar kaybolmaz ve kombolar akıcı hissettirir.

const BUFFERED := ["jump", "attack_light", "attack_heavy", "slam", "roll", "rage",
	"interact", "lock_on", "pause", "confirm", "block", "switch_weapon", "use_heal", "use_rage"]
const BUFFER_MS := 230

var sensitivity := 0.0024
var stick_sensitivity := 2.8
var invert_y := false

var _buffer: Dictionary = {}
var _last_press: Dictionary = {}
var _mouse_delta := Vector2.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_actions()


# --- Eylem tanımları -------------------------------------------------------
func _setup_actions() -> void:
	_add("move_forward", [_key(KEY_W), _key(KEY_UP), _axis(JOY_AXIS_LEFT_Y, -1.0)])
	_add("move_back", [_key(KEY_S), _key(KEY_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0)])
	_add("move_left", [_key(KEY_A), _key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_add("move_right", [_key(KEY_D), _key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_add("sprint", [_key(KEY_SHIFT), _joy(JOY_BUTTON_LEFT_STICK)])
	_add("jump", [_key(KEY_SPACE), _joy(JOY_BUTTON_A)])
	_add("attack_light", [_mouse(MOUSE_BUTTON_LEFT), _joy(JOY_BUTTON_X)])
	_add("attack_heavy", [_mouse(MOUSE_BUTTON_RIGHT), _joy(JOY_BUTTON_Y)])
	_add("slam", [_key(KEY_CTRL), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)])
	_add("roll", [_key(KEY_Q), _joy(JOY_BUTTON_B)])
	_add("block", [_key(KEY_E), _joy(JOY_BUTTON_LEFT_SHOULDER)])
	_add("rage", [_key(KEY_R), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	_add("interact", [_key(KEY_F), _joy(JOY_BUTTON_RIGHT_SHOULDER)])
	_add("lock_on", [_key(KEY_TAB), _mouse(MOUSE_BUTTON_MIDDLE), _joy(JOY_BUTTON_RIGHT_STICK)])
	_add("pause", [_key(KEY_ESCAPE), _joy(JOY_BUTTON_START)])
	_add("switch_weapon", [_key(KEY_V), _joy(JOY_BUTTON_DPAD_UP)])
	_add("use_heal", [_key(KEY_H), _joy(JOY_BUTTON_DPAD_DOWN)])
	_add("use_rage", [_key(KEY_G), _joy(JOY_BUTTON_DPAD_LEFT)])
	_add("confirm", [_key(KEY_ENTER), _key(KEY_KP_ENTER), _joy(JOY_BUTTON_A)])


func _add(action: String, events: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.3)
	for ev in events:
		InputMap.action_add_event(action, ev)


func _key(k: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = k
	return e


func _mouse(b: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = b
	return e


func _joy(b: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	return e


func _axis(a: JoyAxis, v: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	return e


# --- Girdi toplama -----------------------------------------------------------
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_delta += (event as InputEventMouseMotion).relative


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	for a in BUFFERED:
		if Input.is_action_just_pressed(a):
			_buffer[a] = now
			_last_press[a] = now


## Tampondaki basışı tüketir (varsa true döner).
func consume(action: String, window_ms: int = BUFFER_MS) -> bool:
	if _buffer.has(action) and Time.get_ticks_msec() - int(_buffer[action]) <= window_ms:
		_buffer.erase(action)
		return true
	return false


## Bir eyleme en son ne zaman basıldı (ms). Mükemmel savuşturma penceresi için.
func ms_since_press(action: String) -> int:
	if not _last_press.has(action):
		return 999999
	return Time.get_ticks_msec() - int(_last_press[action])


func clear_buffer() -> void:
	_buffer.clear()


func held(action: String) -> bool:
	return Input.is_action_pressed(action)


## Hareket vektörü: x = sağ, y = ileri
func get_move() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_back", "move_forward")


## Kamera bakış delta'sı (radyan): fare + sağ çubuk
func get_look(dt: float) -> Vector2:
	var d := _mouse_delta * sensitivity
	_mouse_delta = Vector2.ZERO
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() > 0.18:
		d += stick * stick_sensitivity * dt
	if invert_y:
		d.y = -d.y
	return d
