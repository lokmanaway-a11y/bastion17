extends SceneTree
## Parcours de la scène réelle avec événements manette simulés et captures facultatives.

const DT := 1.0/60.0
const DEVICE := 7
const Catalog = preload("res://game/catalog.gd")
const Controls = preload("res://ui/controls.gd")
const Simulation = preload("res://game/simulation.gd")
var game
var failures := 0
var checks := 0
var capture_dir := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name() != "headless":
		capture_dir = args[0]
	run.call_deferred()


func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func button(index: int, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = DEVICE
	event.button_index = index
	event.pressed = pressed
	root.push_input(event,true)


func tap(index: int) -> void:
	button(index,true)
	button(index,false)


func axis(index: int, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = DEVICE
	event.axis = index
	event.axis_value = value
	root.push_input(event,true)


func mouse() -> void:
	var event := InputEventMouseMotion.new()
	event.position = Vector2(740,334)
	event.relative = Vector2(12,-5)
	root.push_input(event,true)


func advance(frames := 1) -> void:
	for i in frames:
		game._physics_process(DT)
	game._process(DT*frames)


func drawn() -> void:
	await process_frame
	await process_frame
	await process_frame


func capture(name: String) -> void:
	if capture_dir.is_empty():
		return
	await drawn()
	await RenderingServer.frame_post_draw
	var filename := capture_dir.path_join(name+".png")
	expect(root.get_texture().get_image().save_png(filename) == OK,"Capture "+name)


func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	var menu = game.ui.menu
	expect(is_instance_valid(game._intro),"Intro active au démarrage")
	tap(JOY_BUTTON_START)
	await drawn()
	expect(game._intro == null and menu.mode == "menu","Start passe l’intro")
	expect(game.controls.gamepad and menu._focus == "solo","Prompts et focus manette")
	tap(JOY_BUTTON_RIGHT_SHOULDER)
	expect(menu.selected == 1 and game._selected == 1,"RB choisit la classe")
	tap(JOY_BUTTON_LEFT_SHOULDER)
	expect(menu.selected == 0,"LB choisit la classe dans l’autre sens")
	await capture("manette-menu")

	tap(JOY_BUTTON_DPAD_DOWN)
	await drawn()
	expect(menu._focus in ["tunnel","host","ip"],"Croix descend aux actions multijoueur")
	if menu._focus == "host":
		tap(JOY_BUTTON_DPAD_RIGHT)
	tap(JOY_BUTTON_DPAD_RIGHT)
	await drawn()
	expect(menu._focus == "ip","Rejoindre est accessible à la manette")
	tap(JOY_BUTTON_A)
	await drawn()
	expect(menu.overlay == "ip" and menu._focus == "address","Panneau d’adresse accessible")
	tap(JOY_BUTTON_A)
	await drawn()
	expect(menu.overlay == "keyboard","Clavier virtuel")
	tap(JOY_BUTTON_A)
	tap(JOY_BUTTON_DPAD_RIGHT)
	tap(JOY_BUTTON_A)
	expect(menu._pad_text == "qw","Saisie par croix et A")
	tap(JOY_BUTTON_X)
	expect(menu._pad_text == "q","Effacer au clavier virtuel")
	tap(JOY_BUTTON_B)
	await drawn()
	expect(menu.overlay == "ip" and menu.remote.text.is_empty(),"Annulation du champ virtuel")
	tap(JOY_BUTTON_B)
	await drawn()

	tap(JOY_BUTTON_A)
	expect(game.screen == game.Screen.MATCH,"A lance une partie en solo")
	var state: Dictionary = game.state
	var player: Dictionary = state.players[1]
	state.freeze = 99
	advance(123)
	axis(JOY_AXIS_LEFT_X,0.12)
	var position: Vector2 = player.pos
	advance(8)
	expect(player.pos == position,"Dérive du stick neutralisée")
	axis(JOY_AXIS_LEFT_X,0.84)
	axis(JOY_AXIS_RIGHT_Y,-0.85)
	advance(10)
	expect(player.pos.x > position.x and player.aim.dot(Vector2.UP) > 0.95,"Déplacement et visée indépendants")
	axis(JOY_AXIS_LEFT_X,0)
	axis(JOY_AXIS_RIGHT_Y,0)
	advance(4)
	expect(player.aim.dot(Vector2.UP) > 0.95,"La visée reste au relâchement du stick")
	var mag: int = player.mag
	axis(JOY_AXIS_TRIGGER_RIGHT,0.8)
	advance(25)
	axis(JOY_AXIS_TRIGGER_RIGHT,0)
	expect(player.mag <= mag-2,"RT maintenu tire une rafale")
	mag = player.mag
	advance(25)
	expect(player.mag == mag,"Relâcher RT arrête le tir")
	axis(JOY_AXIS_TRIGGER_RIGHT,0.85)
	axis(JOY_AXIS_TRIGGER_RIGHT,0)
	advance()
	expect(player.mag == mag-1,"Appui bref RT conservé entre deux ticks")
	tap(JOY_BUTTON_X)
	advance()
	expect(player.reload > 0,"X recharge")
	player.cash = 3000
	tap(JOY_BUTTON_DPAD_UP)
	advance()
	expect(player.up[0] == 0,"La croix n’achète pas d’amélioration d’arme en dehors du panneau")
	tap(Controls.WEAPON_PANEL_BUTTON)
	expect(game.ui.hud.weapon_panel_open and not game._paused,"Le clic stick gauche ouvre le panneau sans pause")
	player.pos = state.armory_pos
	for shortcut in Controls.PURCHASE_BUTTONS:
		tap(shortcut)
	advance(4)
	expect(player.up.slice(0,4) == [1,1,1,1],"Les quatre achats à la croix")
	tap(Controls.WEAPON_PANEL_BUTTON)
	expect(not game.ui.hud.weapon_panel_open,"Le clic stick gauche referme le panneau")
	player.pos = Vector2.ZERO
	axis(JOY_AXIS_TRIGGER_LEFT,0.8)
	tap(JOY_BUTTON_DPAD_UP)
	axis(JOY_AXIS_TRIGGER_LEFT,0)
	advance()
	expect(player.up[Catalog.ARMORY_HELMET] == 0,"LT + croix refuse l’armure loin de l’armurerie")
	player.pos = state.armory_pos
	axis(JOY_AXIS_TRIGGER_LEFT,0.8)
	for shortcut in Controls.PURCHASE_BUTTONS.slice(0,3):
		tap(shortcut)
	axis(JOY_AXIS_TRIGGER_LEFT,0)
	advance(3)
	expect(player.up.slice(4,7) == [1,1,1],"LT + croix achète les trois pièces")
	game.sim._apply_chest_reward(player,"epic","roll")
	tap(JOY_BUTTON_B)
	advance()
	expect(player.roll_time > 0,"B déclenche la roulade")
	advance(30)
	player.pos = Vector2.ZERO
	tap(JOY_BUTTON_RIGHT_SHOULDER)
	tap(JOY_BUTTON_Y)
	advance()
	expect(player.grenades == 1 and player.decoys == 0,"RB et Y lancent les deux grenades")
	advance(35)
	var decoys: Array = state.throwables.values().filter(func(item): return item.kind == "decoy" and item.armed)
	expect(decoys.size() == 1 and decoys[0].ttl > 9.0,"Le Gros Bébé reste actif après lancement")
	player.pos = Vector2(14,0)
	tap(JOY_BUTTON_LEFT_SHOULDER)
	advance()
	expect(2 in state.opened,"LB ouvre le sas")
	player.pos = state.armory_pos
	player.hp = 27
	player.regen_delay = 3.0
	player.fury = 8.0
	advance()
	await capture("manette-hud")
	mouse()
	expect(not game.controls.gamepad and game.controls.prompt("roll") == "MAJ","Le HUD réagit au passage à la souris")
	player.pos = Vector2.ZERO
	advance()
	await capture("clavier-hud")

	tap(JOY_BUTTON_START)
	await drawn()
	expect(game._paused and menu.mode == "pause","Menu met en pause")
	await capture("manette-pause")
	var elapsed: float = state.time
	advance(5)
	expect(state.time == elapsed,"Pause solo fige le jeu")
	tap(JOY_BUTTON_DPAD_DOWN)
	await drawn()
	expect(menu._focus == "settings","Réglages accessibles pendant la pause")
	tap(JOY_BUTTON_A)
	await drawn()
	expect(menu.overlay == "settings" and menu._focus == "deadzone","Zone morte dans les réglages")
	var deadzone: float = game.controls.deadzone
	tap(JOY_BUTTON_DPAD_RIGHT)
	expect(is_equal_approx(game.controls.deadzone,deadzone+0.02),"Croix règle la zone morte")
	var profile := ConfigFile.new()
	expect(profile.load(menu.PROFILE) == OK and is_equal_approx(profile.get_value("input","deadzone"),game.controls.deadzone),"Zone morte enregistrée")
	game.controls.deadzone = deadzone
	menu._save_profile()
	tap(JOY_BUTTON_B)
	await drawn()
	tap(JOY_BUTTON_A)
	expect(not game._paused,"A reprend la partie")
	state.phase = "over"
	advance()
	await drawn()
	expect(menu.mode == "over","Fin de partie")
	tap(JOY_BUTTON_A)
	expect(game.state.phase != "over" and game.net.epoch == 2,"A relance la partie")

	tap(JOY_BUTTON_START)
	await drawn()
	tap(JOY_BUTTON_DPAD_DOWN)
	tap(JOY_BUTTON_DPAD_RIGHT)
	tap(JOY_BUTTON_A)
	await drawn()
	expect(game.screen == game.Screen.MENU,"Quitter la partie à la manette")
	tap(JOY_BUTTON_DPAD_DOWN)
	if menu._focus == "host":
		tap(JOY_BUTTON_DPAD_RIGHT)
	elif menu._focus == "ip":
		tap(JOY_BUTTON_DPAD_LEFT)
	expect(menu._focus == "tunnel","Hôte tunnel accessible à la manette")
	tap(JOY_BUTTON_A)
	await drawn()
	expect(menu.mode == "lobby" and game.net.online and game.net.host and game.net.address.begins_with("Tunnel"),"Salon local WebSocket depuis le menu")
	tap(JOY_BUTTON_RIGHT_SHOULDER)
	await drawn()
	expect(menu.selected == 1 and game.net.roster[1].cls == 1,"Choix de classe dans le salon")
	await capture("manette-salon-tunnel")
	tap(JOY_BUTTON_A)
	expect(game.screen == game.Screen.MATCH and game.state.players[1].cls == 1,"L’hôte lance le salon à la manette")
	tap(JOY_BUTTON_START)
	elapsed = game.state.time
	advance(5)
	expect(game.state.time > elapsed,"La partie en réseau continue pendant la pause locale")
	game.net.close()
	game.queue_free()
	await drawn()
	print("Manette / %d vérifications, %d échecs" % [checks,failures])
	quit(1 if failures else 0)
