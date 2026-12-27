extends RefCounted
## Contrôles locaux. Les sticks utilisent une zone morte radiale réglable.

const MIN_DEADZONE := 0.10
const MAX_DEADZONE := 0.50
const DEFAULT_DEADZONE := 0.22
const TRIGGER_ON := 0.45
const TRIGGER_OFF := 0.30
const PURCHASE_KEYS := [KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7]
const PURCHASE_NUMPAD := [KEY_KP_1,KEY_KP_2,KEY_KP_3,KEY_KP_4,KEY_KP_5,KEY_KP_6,KEY_KP_7]
const PURCHASE_BUTTONS := [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT]
const WEAPON_PANEL_BUTTON := JOY_BUTTON_LEFT_STICK
const PAD_DIRECTIONS := [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]
const ARROWS := ["↑","→","↓","←"]

var gamepad := false
var deadzone := DEFAULT_DEADZONE
var device := -1
var aim := Vector2.ZERO
var _axes := {}
var _buttons := {}
var _trigger := false
var _shift := false
var _menu_held := Vector2.ZERO
var _menu_repeat := 0.0


func handle_joy(event: InputEvent) -> bool:
	if not (event is InputEventJoypadMotion or event is InputEventJoypadButton):
		return false
	var deliberate: bool = event.pressed if event is InputEventJoypadButton else absf(event.axis_value) > maxf(0.36,deadzone+0.07)
	if event.device != device:
		if not deliberate or (device != -1 and gamepad):
			return false
		device = event.device
		reset()
	if deliberate:
		gamepad = true
	if event is InputEventJoypadButton:
		_buttons[event.button_index] = event.pressed
	else:
		_axes[event.axis] = event.axis_value
		if event.axis == JOY_AXIS_TRIGGER_RIGHT:
			_trigger = _pressed_trigger(_trigger,event.axis_value)
		elif event.axis == JOY_AXIS_TRIGGER_LEFT:
			_shift = _pressed_trigger(_shift,event.axis_value)
		elif event.axis in [JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y]:
			var right := stick(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)
			if not right.is_zero_approx():
				aim = right.normalized()
	return true


func _pressed_trigger(was_pressed: bool, value: float) -> bool:
	return value >= (TRIGGER_OFF if was_pressed else TRIGGER_ON)


func disconnect_joy(which: int) -> void:
	if which != device:
		return
	device = -1
	gamepad = false
	reset()


func reset() -> void:
	_axes.clear()
	_buttons.clear()
	_trigger = false
	_shift = false
	_menu_held = Vector2.ZERO
	_menu_repeat = 0.0
	aim = Vector2.ZERO


func use_keyboard() -> void:
	gamepad = false
	_menu_held = Vector2.ZERO
	_menu_repeat = 0.0


func button(index: int) -> bool:
	return gamepad and _buttons.get(index,false)


func fire() -> bool:
	return gamepad and _trigger


func armor() -> bool:
	return gamepad and _shift


func stick(x: int, y: int) -> Vector2:
	var raw := Vector2(_axes.get(x,0.0),_axes.get(y,0.0))
	var magnitude := raw.length()
	if magnitude <= deadzone:
		return Vector2.ZERO
	var strength := inverse_lerp(deadzone,1.0,minf(magnitude,1.0))
	return raw.normalized() * strength


func movement() -> Vector2:
	return stick(JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y)


func menu_axis() -> Vector2:
	var stick_value := movement()
	var threshold := 0.5 if _menu_held == Vector2.ZERO else 0.28
	if stick_value.length() < threshold:
		_menu_held = Vector2.ZERO
		return Vector2.ZERO
	var direction := Vector2(signf(stick_value.x),0.0) if absf(stick_value.x) > absf(stick_value.y) else Vector2(0.0,signf(stick_value.y))
	if direction == _menu_held:
		return Vector2.ZERO
	_menu_held = direction
	_menu_repeat = 0.36
	return direction


func repeat_menu(dt: float) -> Vector2:
	if not gamepad or _menu_held == Vector2.ZERO:
		return Vector2.ZERO
	_menu_repeat -= dt
	if _menu_repeat > 0.0:
		return Vector2.ZERO
	_menu_repeat = 0.12
	return _menu_held


func purchase_button(index: int) -> int:
	var direction := PURCHASE_BUTTONS.find(index)
	return direction if direction < 0 or not armor() else direction + 4


static func purchase_key(index: int) -> int:
	var purchase := PURCHASE_KEYS.find(index)
	return purchase if purchase >= 0 else PURCHASE_NUMPAD.find(index)


func prompt(action: String) -> String:
	match action:
		"move": return "STICK G" if gamepad else "ZQSD / WASD / FLÈCHES"
		"aim": return "STICK D" if gamepad else "SOURIS"
		"fire": return "RT" if gamepad else "CLIC G."
		"reload": return "X" if gamepad else "R"
		"action": return "LB" if gamepad else "E"
		"roll": return "B" if gamepad else "MAJ"
		"grenade": return "RB" if gamepad else "G"
		"decoy": return "Y" if gamepad else "H"
		"knife": return "CLIC D."
		"weapon_panel": return "CLIC STICK G" if gamepad else "TAB"
		"pause": return "MENU" if gamepad else "ÉCHAP"
		"fullscreen": return "CLIC STICK D" if gamepad else "F11"
	return ""


func purchase_prompt(index: int) -> String:
	if not gamepad:
		return str(index+1)
	var arrow: String = ARROWS[index % ARROWS.size()]
	return "LT+" + arrow if index >= ARROWS.size() else arrow
