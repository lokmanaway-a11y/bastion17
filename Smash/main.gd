extends Node
## Central flow. Session runs on both peers. Only the host advances Simulation.
const Simulation = preload("res://game/simulation.gd")
const Catalog = preload("res://game/catalog.gd")
const Controls = preload("res://ui/controls.gd")
enum Screen { MENU, CONNECTING, LOBBY, MATCH }
@onready var net = $Session
@onready var world = $Port
@onready var ui = $Interface
@onready var sound = $Sound
var sim := Simulation.new()
var controls := Controls.new()
var screen := Screen.MENU
var state := {}
var _paused := false
var _selected := 0
var _skin := 0
var _tick := 0
var _purchases: Array[int] = []
var _interact := false
var _reload := false
var _awaiting_frame := []
var _awaiting_send := []
var _ended := false
var _intro: Control
var _pressed := false
var _held := false
var _roll := false
var _cycle_perk := false
var _grenade := false
var _decoy := false
var _knife := false
var _pad_pressed := false
var _sent_fire := false

func _ready() -> void:
	ui.command.connect(_command)
	net.room_changed.connect(_lobby)
	net.failed.connect(_menu)
	net.started.connect(_start)
	net.received.connect(_on_snapshot)
	net.departed.connect(_on_departure)
	net.awards.connect(func(events): _awaiting_frame.append_array(events))
	Input.joy_connection_changed.connect(_joy_connection)
	ui.set_controls(controls)
	_selected = ui.menu.selected
	_skin = ui.menu.skin
	sound.set_muted(ui.menu.muted)
	controls.gamepad = not Input.get_connected_joypads().is_empty()
	_menu("",false)
	_intro = preload("res://art/intro.gd").new()
	_intro.finished.connect(_after_intro)
	if _intro.has_signal("started"):
		_intro.connect("started",sound.intro)
	ui.add_child(_intro)
	if not _intro.has_signal("started"):
		sound.intro()

func _after_intro() -> void:
	_intro = null
	ui.show_menu()
	sound.menu()

func _command(what: String, data: Dictionary) -> void:
	if what == "mute":
		sound.set_muted(data.muted)
		if data.muted:
			ui.hud.reveal.stop_sound()
		return
	sound.click()
	match what:
		"quit":
			net.close()
			get_tree().quit()
		"leave", "cancel":
			_menu()
		"resume":
			_pause(false)
		"fullscreen":
			_fullscreen()
		"select":
			if data.cls not in Catalog.SELECTABLE_CLASSES:
				return
			_selected = data.cls
			_skin = Catalog.skin_id(_selected,data.get("skin",0))
			if screen == Screen.LOBBY:
				net.select(_selected,_skin)
			else:
				world.show_menu(_selected,_skin)
		"solo":
			net.solo(data.name,data.cls,data.get("skin",0))
			_launch()
		"host":
			net.create(data.name,data.cls,data.get("skin",0))
		"tunnel":
			net.tunnel(data.name,data.cls,"",data.get("skin",0))
		"join":
			screen = Screen.CONNECTING
			ui.show_connecting(data.ip)
			net.join(data.name,data.cls,data.ip,data.get("skin",0))
		"start", "restart":
			if net.host and (screen == Screen.LOBBY or _ended):
				_launch()

func _menu(message: String = "", start_music: bool = true) -> void:
	screen = Screen.MENU
	net.close()
	_paused = false
	_ended = false
	state = {}
	_awaiting_frame.clear()
	_awaiting_send.clear()
	_reset_controls()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	world.show_menu(_selected,_skin)
	ui.show_menu(message)
	if start_music:
		sound.menu()

func _lobby() -> void:
	screen = Screen.LOBBY
	_selected = net.roster[net.local_id].cls
	_skin = net.roster[net.local_id].skin
	var squad: Array[Dictionary] = []
	var ids: Array = net.roster.keys()
	ids.sort()
	for id in ids:
		if id != net.local_id:
			squad.append(net.roster[id])
	world.show_menu(_selected,_skin,squad)
	ui.show_lobby(net.roster,net.local_id,net.address)

func _launch() -> void:
	sim.start(net.roster)
	net.launch(sim.state)

func _start(snapshot: Dictionary) -> void:
	state = snapshot
	screen = Screen.MATCH
	_ended = false
	_paused = false
	_awaiting_frame.clear()
	_awaiting_send.clear()
	_tick = 0
	_sent_fire = false
	_reset_controls()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	world.show_game()
	ui.show_game()
	sound.start()
	_render(0.0)

func _pause(value: bool) -> void:
	if screen != Screen.MATCH or _ended:
		return
	_paused = value
	_reset_controls()
	ui.set_paused(value,net.online)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_HIDDEN

func _reset_controls() -> void:
	_pressed = false
	_held = false
	_roll = false
	_cycle_perk = false
	_pad_pressed = false
	_interact = false
	_reload = false
	_grenade = false
	_decoy = false
	_knife = false
	_purchases.clear()
	controls.reset()

func _joy_connection(device: int, connected: bool) -> void:
	if not connected:
		controls.disconnect_joy(device)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and screen == Screen.MATCH:
		_reset_controls()
		if not net.online:
			_pause(true)

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion or event is InputEventJoypadButton:
		_joy_input(event)
		return
	if is_instance_valid(_intro):
		return
	if event is InputEventMouseMotion and event.relative.length_squared() >= 9.0:
		controls.use_keyboard()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if screen == Screen.MATCH and not _paused and not _ended and event.pressed:
			controls.use_keyboard()
			_knife = true
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		controls.use_keyboard()
		if screen == Screen.MATCH and not _paused and not _ended:
			if not event.pressed:
				_held = false
			else:
				var card: int = ui.hud.upgrade_at(event.position)
				if card >= 0:
					_buy(card)
					get_viewport().set_input_as_handled()
				else:
					_held = true
					_pressed = true
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	controls.use_keyboard()
	if event.keycode == KEY_F11:
		_fullscreen()
		get_viewport().set_input_as_handled()
		return
	if event.keycode == KEY_ESCAPE:
		_back(false)
		get_viewport().set_input_as_handled()
		return
	if screen != Screen.MATCH or _paused or _ended:
		return
	# Physical keys also map the French top row (&, é, ") without Shift.
	var physical: int = event.physical_keycode if event.physical_keycode else event.keycode
	if physical == KEY_TAB:
		ui.hud.weapon_panel_open = not ui.hud.weapon_panel_open
		get_viewport().set_input_as_handled()
		return
	var index := Controls.purchase_key(physical)
	if index >= 0:
		_buy(index)
	match physical:
		KEY_E: _interact = true
		KEY_R: _reload = true
		KEY_SHIFT: _roll = true
		KEY_C: _cycle_perk = true
		KEY_G: _grenade = true
		KEY_H: _decoy = true
		KEY_V: _knife = true

func _joy_input(event: InputEvent) -> void:
	var was_firing := controls.fire()
	if not controls.handle_joy(event):
		return
	if event is InputEventJoypadButton and event.pressed:
		if is_instance_valid(_intro):
			if event.button_index in [JOY_BUTTON_A,JOY_BUTTON_B,JOY_BUTTON_START]:
				_intro.skip()
				get_viewport().set_input_as_handled()
			return
		if event.button_index == JOY_BUTTON_RIGHT_STICK:
			_fullscreen()
			get_viewport().set_input_as_handled()
			return
		if event.button_index == JOY_BUTTON_START:
			_back(true)
			get_viewport().set_input_as_handled()
			return
		if screen != Screen.MATCH or _paused or _ended:
			if event.button_index == JOY_BUTTON_B:
				_back(false)
			else:
				ui.menu.pad_button(event.button_index)
		else:
			_joy_action(event.button_index)
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadMotion and controls.gamepad and not is_instance_valid(_intro):
		if screen != Screen.MATCH or _paused or _ended:
			if event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
				ui.menu.navigate(controls.menu_axis())
		else:
			_pad_pressed = _pad_pressed or (not was_firing and controls.fire())
		get_viewport().set_input_as_handled()

func _joy_action(button: int) -> void:
	if button == Controls.WEAPON_PANEL_BUTTON:
		ui.hud.weapon_panel_open = not ui.hud.weapon_panel_open
		return
	_buy(controls.purchase_button(button))
	match button:
		JOY_BUTTON_LEFT_SHOULDER: _interact = true
		JOY_BUTTON_RIGHT_SHOULDER: _grenade = true
		JOY_BUTTON_Y: _decoy = true
		JOY_BUTTON_X: _reload = true
		JOY_BUTTON_B: _roll = true

func _buy(index: int) -> void:
	if index >= 0 and index < Catalog.UPGRADES.size() and _purchases.size() < 12:
		if index >= Catalog.ARMORY_HELMET or ui.hud.weapon_panel_open:
			_purchases.append(index)

func _back(start_button: bool) -> void:
	if ui.handle_back():
		return
	match screen:
		Screen.MATCH:
			if _ended:
				if not start_button:
					_menu()
				else:
					ui.menu.pad_button(JOY_BUTTON_A)
			else:
				_pause(not _paused)
		Screen.LOBBY, Screen.CONNECTING:
			if not start_button:
				_menu()

func _fullscreen() -> void:
	var mode := DisplayServer.window_get_mode()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if mode == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)

func _movement() -> Vector2:
	if controls.gamepad:
		return controls.movement()
	var left := Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_Q)
	var up := Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_Z)
	var right := Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	var down := Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	return Vector2(int(right)-int(left),int(down)-int(up)).normalized()

func _aim_direction() -> Vector2:
	if not controls.gamepad:
		return world.aim_direction(get_viewport().get_mouse_position(),net.local_id)
	if not controls.aim.is_zero_approx():
		return controls.aim
	return state.players[net.local_id].aim

func _physics_process(dt: float) -> void:
	if screen != Screen.MATCH or _ended or (_paused and not net.online):
		return
	_tick += 1
	var move := Vector2.ZERO
	var aim := Vector2.ZERO
	var action := false
	var upgrade: int = -1 if _purchases.is_empty() else _purchases.pop_front()
	if not _paused:
		move = _movement()
		aim = _aim_direction()
		action = controls.button(JOY_BUTTON_LEFT_SHOULDER) if controls.gamepad else Input.is_physical_key_pressed(KEY_E)
	var player: Dictionary = state.players[net.local_id]
	var can_fire: bool = player.hp > 0 or player.get("down_sidearm",false)
	if not can_fire:
		_held = false
		_pressed = false
	var fire: bool = not _paused and can_fire and (_pressed or _held or _pad_pressed or controls.fire())
	if net.host:
		net.inputs[1] = {"move":move, "aim":aim, "action":action or _interact, "upgrade":upgrade, "reload":_reload, "fire":fire,
			"roll":_roll,"cycle_perk":_cycle_perk,"grenade":_grenade,"decoy":_decoy,"knife":_knife}
		net.prepare_inputs()
		sim.step(dt,net.inputs)
		_awaiting_frame.append_array(sim.events)
		if net.online:
			_awaiting_send.append_array(sim.events)
			if _tick % 3 == 0 or state.phase == "over":
				net.broadcast(state,_awaiting_send)
				_awaiting_send.clear()
		sim.events.clear()
		if state.phase == "over":
			_game_over()
	else:
		if _tick % 2 == 0 or upgrade >= 0 or _reload or _interact or _roll or _cycle_perk or _grenade or _decoy or _knife or fire != _sent_fire:
			net.send_input(move,aim,action,upgrade,_reload,_interact,fire,_roll,_grenade,_decoy,_knife,_cycle_perk)
			_sent_fire = fire
	_pressed = false
	_pad_pressed = false
	_roll = false
	_cycle_perk = false
	_interact = false
	_reload = false
	_grenade = false
	_decoy = false
	_knife = false

func _on_departure(id: int) -> void:
	if screen == Screen.MATCH:
		var nickname: String = state.players[id].name
		sim.remove_player(id)
		sim.events.append({"type":"notice","id":0,"text":nickname + " a quitté l’escouade."})

func _on_snapshot(snapshot: Dictionary, events: Array) -> void:
	if screen != Screen.MATCH or _ended or net.local_id not in snapshot.players:
		return
	state = snapshot
	_awaiting_frame.append_array(events)
	if state.phase == "over":
		_game_over()

func _game_over() -> void:
	_ended = true
	_paused = false
	ui.hud.weapon_panel_open = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(dt: float) -> void:
	if ui.menu.visible and not is_instance_valid(_intro):
		ui.menu.navigate(controls.repeat_menu(dt))
	if screen == Screen.MATCH:
		_render(0.0 if _paused and not net.online else dt)

func _render(dt: float) -> void:
	# Apply the current aim after network polling, even on frames without a physics tick.
	if not net.host and not _paused and not _ended:
		var player: Dictionary = state.players[net.local_id]
		if player.hp > 0 or player.get("down_sidearm",false):
			var aim := _aim_direction()
			if not aim.is_zero_approx():
				player.aim = aim
	world.render(state,net.local_id,dt,not net.host)
	ui.hud.sight = world.sight
	if controls.gamepad:
		if world.has_method("aim_position"):
			ui.hud.pad_reticle = world.aim_position(_aim_direction(),net.local_id)
		else:
			ui.hud.pad_reticle = get_viewport().get_visible_rect().get_center() + 85.0*_aim_direction()
	ui.render(state,net.local_id,dt,net.online)
	sound.render(state,net.local_id,dt)
	if not _awaiting_frame.is_empty():
		world.fx(_awaiting_frame)
		ui.fx(_awaiting_frame)
		sound.fx(_awaiting_frame)
		_awaiting_frame.clear()
