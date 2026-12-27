extends CanvasLayer
## Façade commune au menu et à l'affichage en cours de partie.
## La simulation et le client réseau gardent le contrôle des transitions.

const Menu = preload("res://ui/menu.gd")
const HUD = preload("res://ui/hud.gd")
signal command(what: String, data: Dictionary)

var menu := Menu.new()
var hud := HUD.new()


func _ready() -> void:
	layer = 10
	add_child(hud)
	add_child(menu)
	menu.command.connect(func(action, data): command.emit(action,data))
	hud.hide()


func show_menu(message: String = "") -> void:
	hud.reveal.clear()
	hud.weapon_panel_open = false
	hud.hide()
	menu.show_menu(message)

func set_controls(controls) -> void:
	menu.bind_controls(controls)
	hud.controls = controls
	hud.reveal.controls = controls


func handle_back() -> bool:
	return menu.handle_back()


func show_connecting(ip: String) -> void:
	hud.hide()
	menu.show_connecting(ip)


func show_lobby(roster: Dictionary, local_id: int, ip: String) -> void:
	hud.hide()
	menu.show_lobby(roster,local_id,ip)


func show_game() -> void:
	menu.new_record = false
	menu.switch("")
	hud.reset()


func set_paused(value: bool, online: bool) -> void:
	if menu.mode == "over":
		return
	menu.is_network = online
	menu.switch("pause" if value else "")
	hud.weapon_panel_open = false
	hud.show_reticle = not value


func render(state: Dictionary, local_id: int, dt: float, online: bool) -> void:
	if state.is_empty():
		return
	menu.record_completed(state.wave-1)
	if state.phase == "over":
		if menu.mode != "over":
			hud.reveal.clear()
			hud.hide()
			menu.show_end(state,local_id,online)
		else:
			menu.results = state
		return
	hud.render(state,local_id,dt)


func fx(events: Array) -> void:
	if hud.visible:
		hud.fx(events)
