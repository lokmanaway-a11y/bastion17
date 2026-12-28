extends SceneTree

# Integration with the actual scene, including the input edge buffers and HUD.
const DT := 1.0/60.0
const Catalog = preload("res://game/catalog.gd")
const Arena = preload("res://game/arena.gd")
var game
var checks := 0
var failures := 0

func _initialize():
	run.call_deferred()

func expect(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func click(pressed: bool, pos := Vector2.ZERO, button := MOUSE_BUTTON_LEFT):
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = pos
	game._input(ev)

func key(code: Key, pressed := true):
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	game._input(ev)

func step(n := 1):
	for i in n:
		game._physics_process(DT)
		game._process(DT)

func _check_squad_hangar() -> void:
	game.net.solo("Recrue",0)
	for id in range(2,5):
		game.net.roster[id] = {"name":"Allié %d" % id,"cls":Catalog.SELECTABLE_CLASSES[id-1],"skin":id%4}
	game._lobby()
	var hangar = game.world.hangar
	var camera: Camera3D = game.world.camera
	var foreground := camera.unproject_position(hangar.body.position)
	var width := root.get_visible_rect().size.x
	var panel_edge := 496.0 + (width-1280.0)*.10
	var projected: Array[Vector2] = []
	for i in hangar.squad_models.size():
		var model: Node3D = hangar.squad_models[i]
		var peer: Dictionary = game.net.roster[i+2]
		expect(model.get_child(3).mesh == hangar._meshes(peer.cls,peer.skin)[3]
			and model.get_child(3).mesh != hangar._meshes(peer.cls,(peer.skin+1)%4)[3],
			"Le hangar applique le coloris de chaque coéquipier")
		var point := camera.unproject_position(model.global_position)
		expect(model.visible and model.position.z < hangar.body.position.z and point.x > panel_edge and point.x < width,
			"Chaque coéquipier est derrière le soldat local et dans la zone visible du hangar")
		expect(absf(point.x-foreground.x) > 85.0 and projected.all(func(other): return absf(point.x-other.x) > 85.0),
			"Chaque soldat occupe une position distincte à l’écran")
		projected.append(point)
	game.net.roster.erase(4)
	game._lobby()
	expect(not hangar.squad_models[2].visible,"La place d’un coéquipier sortant s’efface du hangar")
	game._menu()

func _check_skin_picker() -> void:
	var menu = game.ui.menu
	menu._act("pick1")
	menu._act("skin2")
	var mint_helmet: Mesh = game.world.hangar.hat.mesh
	menu._act("skin3")
	expect(menu.selected == 1 and menu.skin == 3 and mint_helmet != game.world.hangar.hat.mesh,
		"Changer le coloris actualise l’aperçu du soldat")
	menu._act("next")
	expect(menu.selected == 3,"Le sélecteur ignore la classe retirée")
	menu._act("prev")
	expect(menu.selected == 1 and menu.skin == 3,"Le menu retient le coloris de chaque classe")

func _check_armory_site(s: Dictionary, p: Dictionary, site: Vector2) -> void:
	s.armory_pos = site
	game.sim._rebuild_geometry()
	game._render(0.0)
	var armory: Node3D = game.world.quay.armory
	var location := Vector3(site.x,Arena.ground_height(site),site.y)
	expect(armory.visible and armory.position == location and armory.get_child_count() == 3,
		"Comptoir, repère lumineux et hauteur alignés sur %s" % site)
	var footprint := Rect2(site+Arena.ARMORY_FOOTPRINT.position,Arena.ARMORY_FOOTPRINT.size)
	expect(footprint in game.sim._solids and footprint in game.world.sight.solids,
		"Collision et visibilité alignées à %s" % site)
	var grid: AStarGrid2D = game.sim._grid
	var cell := Vector2i((site/game.sim.CELL).round())
	expect(not grid.get_id_path(Vector2i.ZERO,cell).is_empty(),"Site accessible avec tous les sas fermés")
	var start: Vector2 = p.pos
	p.cash = 1800
	var inactive_site: Vector2 = Arena.ARMORY_SITES[1] if site == Arena.ARMORY_SITES[0] else Arena.ARMORY_SITES[0]
	var inactive_footprint := Rect2(inactive_site+Arena.ARMORY_FOOTPRINT.position,Arena.ARMORY_FOOTPRINT.size)
	p.pos = inactive_site
	game._render(0.0)
	game.sim._try_upgrade(1,Catalog.ARMORY_HELMET)
	expect(p.up[Catalog.ARMORY_HELMET] == 0 and not game.ui.hud._near_armory(p)
		and inactive_footprint not in game.sim._solids and inactive_footprint not in game.world.sight.solids,
		"Aucun achat, affichage ou obstacle à l’ancien emplacement")
	if Arena.ground_height(site) > 0.0:
		p.pos = site+Vector2(3,0)
		game._render(0.0)
		game.sim._try_upgrade(1,Catalog.ARMORY_HELMET)
		expect(p.up[Catalog.ARMORY_HELMET] == 0 and not game.ui.hud._near_armory(p),"Le dénivelé empêche l’achat au pied du plateau")
	if site == Arena.ARMORY_SITES[0]:
		for offset in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
			p.pos = site + offset*1.25
			game._render(0.0)
			expect(game.ui.hud._upgrade_boxes(p).has(Catalog.ARMORY_HELMET),
				"Cartes d’atelier disponibles depuis le côté %s" % offset)
		p.pos = site + Vector2.DOWN*1.25
		game.sim._try_upgrade(1,Catalog.ARMORY_HELMET)
		expect(p.up[Catalog.ARMORY_HELMET] == 1,"Achat autorisé derrière le comptoir")
		p.up[Catalog.ARMORY_HELMET] = 0
		p.vision = Catalog.BASE_VISION
	p.pos = start
	p.cash = 0
	game.sim.events.clear()
	game._render(0.0)

func _check_combat_feedback(s: Dictionary, p: Dictionary) -> void:
	var hud = game.ui.hud
	game.sim._spawn("zombie",[p])
	var enemy: int = game.sim._serial
	game.sim._damage_enemy(2,enemy,1)
	game._awaiting_frame.append_array(game.sim.events)
	game.sim.events.clear()
	game._render(0.0)
	expect(hud._hit_time == 0.0,"L’impact d’un allié n’anime pas le réticule local")
	game.sim._damage_enemy(1,enemy,1)
	game._awaiting_frame.append_array(game.sim.events)
	game.sim.events.clear()
	game._render(0.0)
	expect(hud._hit_time > 0.0 and hud._combo_count == 0,"Un impact local pulse sans compter d’élimination")
	for i in 2:
		game.sim._damage_enemy(1,enemy,s.enemies[enemy].hp)
		if i == 0:
			game.sim._spawn("zombie",[p])
			enemy = game.sim._serial
	game._awaiting_frame.append_array(game.sim.events)
	game.sim.events.clear()
	game._render(0.0)
	expect(hud._kill_time > hud._hit_time and hud._combo_count == 2,"Une double élimination déclenche le flash et la série")
	game._render(hud.COMBO_SECONDS+.01)
	expect(hud._hit_time == 0.0 and hud._kill_time == 0.0 and hud._combo_count == 0,"Les effets s’effacent à la fin de la série")

func _check_cosmic_reveal() -> void:
	var reveal = game.ui.hud.reveal
	reveal.clear()
	reveal.push({"rarity":"common","reward":"damage"})
	reveal.advance(reveal.COSMIC_REVEAL_AT-.01)
	var opening_color: Color = reveal._color()
	reveal.clear()
	reveal.push({"rarity":"cosmic","reward":"cosmic_weapon"})
	reveal.advance(reveal.COSMIC_REVEAL_AT-.01)
	expect(reveal._color() == opening_color and reveal._reveal_glow() == 0.0,
		"Aucun flash ou indice de couleur avant la révélation cosmique")
	reveal.advance(.02)
	expect(reveal._color() != opening_color and reveal._reveal_glow() > .9,
		"Le flash coïncide avec l’apparition du titre de rareté")
	reveal.advance(reveal.COSMIC_FLASH_DURATION)
	expect(reveal._reveal_glow() == 0.0 and reveal.visible,"Le flash disparaît avant la carte")
	reveal.advance(reveal.COSMIC_DURATION)
	expect(not reveal.visible,"Fin de la révélation cosmique")

func _check_sidearm(p: Dictionary) -> void:
	game.sim._apply_chest_reward(p,"epic","down_sidearm")
	game.sim._apply_chest_reward(p,"legendary","second_chance")
	p.shield = 0.0
	p.hurt = 0.0
	game.sim._hurt(p,p.max_hp*2)
	step()
	var before: int = p.sidearm_mag
	click(true)
	click(false)
	step()
	expect(p.down_sidearm and p.sidearm_mag == before-1,
		"Un clic bref tire avec l’arme de secours pendant la chute")
	key(KEY_R)
	step()
	expect(p.sidearm_reload > 0.0,"Le rechargement est transmis à l’arme de secours")


func _check_depot_remote_motion() -> void:
	game.sim.start({1: {"name":"Hôte","cls":0}, 2: {"name":"Client","cls":1}})
	var initial: Dictionary = game.sim.state.duplicate(true)
	initial.opened = [4]
	var start := Vector2(-30.8, .45)
	initial.players[2].pos = start
	game.net.host = false
	game.net.online = true
	game.net.local_id = 2
	game._start(initial)
	var aim_point: Vector2 = game.world.aim_position(Vector2.RIGHT,2)
	var snapshot := initial.duplicate(true)
	snapshot.time += 3.0 * DT
	var destination := start + Vector2(.42,.12)
	snapshot.players[2].pos = destination
	game._on_snapshot(snapshot,[])
	for frame in range(1,4):
		game._render(DT)
		var rendered: Vector2 = game.world.heroes[2].root_pos
		expect(rendered.is_equal_approx(start.lerp(destination, frame / 3.0)) and
			is_equal_approx(game.world.camera.position.x,rendered.x),
			"Le joueur et la caméra avancent entre les snapshots au Dépôt")
		expect(game.world.aim_direction(aim_point,2).is_equal_approx(Vector2.RIGHT),
			"Le déplacement du client conserve la direction du tir sous le viseur")
	expect(game.state.players[2].pos == destination,"Le lissage reste visuel")
	var missed_frame := snapshot.duplicate(true)
	missed_frame.time += 6.0 * DT
	var next := destination + Vector2(.6,0)
	missed_frame.players[2].pos = next
	game._on_snapshot(missed_frame,[])
	for frame in range(1,7):
		game._render(DT)
		expect(game.world.heroes[2].root_pos.is_equal_approx(destination.lerp(next, frame / 6.0)),
			"Une réception manquante conserve un mouvement progressif")
	var jump := missed_frame.duplicate(true)
	jump.time += 3.0 * DT
	jump.players[2].pos = Vector2.ZERO
	game._on_snapshot(jump,[])
	game._render(DT)
	expect(game.world.heroes[2].root_pos == Vector2.ZERO,"La caméra rejoint immédiatement une téléportation")
	game._menu()


func run():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	expect(game._intro.visible,"Intro au démarrage")
	game._intro.skip()
	expect(game.ui.menu.visible,"Menu après intro")
	_check_squad_hangar()
	_check_skin_picker()
	for cls in Catalog.SELECTABLE_CLASSES:
		game._command("select",{"cls":cls,"skin":2})
		game._command("solo",{"name":"Recrue","cls":cls,"skin":2})
		var s: Dictionary = game.state
		var p: Dictionary = s.players[1]
		expect(p.cls == cls and p.skin == 2 and game.world.heroes[1].skin == 2,
			"Le soldat en jeu conserve le coloris choisi")
		expect(is_equal_approx(game.world.sight._radius,game.world.sight.BASE_RADIUS*.8),"Rayon initial réduit de 20 %")
		expect(s.armory_pos in Arena.ARMORY_SITES,"L’hôte choisit un emplacement prévu")
		var site_index := Catalog.SELECTABLE_CLASSES.find(cls)
		if site_index < Arena.ARMORY_SITES.size():
			_check_armory_site(s,p,Arena.ARMORY_SITES[site_index])
		var total: int = p.mag
		s.freeze = 99
		step(ceili(float(s.timer)/DT)+1)
		expect(s.phase == "fight" and p.mag == total,"Pas de tir après le clic du menu")
		click(true)
		click(false)
		step()
		expect(p.mag == total-1,"Clic bref, classe %d" % cls)
		step(65)
		expect(p.mag == total-1,"Arrêt après relâchement")
		click(true)
		step(62)
		expect(p.mag <= total-3,"Tir continu, classe %d" % cls)
		key(KEY_ESCAPE)
		var before: float = s.time
		step(20)
		expect(s.time == before,"Pause solo")
		key(KEY_ESCAPE)
		var left: int = p.mag
		step(65)
		expect(left == p.mag,"Pas de tir résiduel à la reprise")
		key(KEY_R)
		step()
		expect(p.reload > 0,"Rechargement")
		p.cash = 1800
		expect(not game.ui.hud.weapon_panel_open,"Panneau d’arme fermé au lancement")
		key(KEY_1)
		step()
		expect(p.up[0] == 0,"Raccourci d’arme inactif quand le panneau est fermé")
		key(KEY_TAB)
		before = s.time
		expect(game.ui.hud.weapon_panel_open and not game._paused,"Tab ouvre le panneau sans pause")
		key(KEY_1)
		step()
		expect(p.up[0] == 0 and not game.ui.hud._upgrade_boxes(p).has(0),
			"Les boosts d’arme exigent la proximité de l’armurerie")
		key(KEY_TAB)
		expect(not game.ui.hud.weapon_panel_open,"Tab referme le panneau")
		p.pos = s.armory_pos
		game._render(0.0)
		expect(game.ui.hud.weapon_panel_open and game.ui.hud._upgrade_boxes(p).size() == 7,
			"Les sept cartes s’ouvrent à portée sans Tab")
		if cls == 0:
			p.reload = 0.0
			var ammo: int = p.mag
			var cards: Dictionary = game.ui.hud._upgrade_boxes(p)
			for index in 4:
				click(true,cards[index].get_center())
				step(21)
				click(false,Vector2.ZERO)
			expect(p.mag == ammo,"Un clic maintenu sur chaque carte d’arme ne tire pas")
		else:
			for k in [KEY_1,KEY_2,KEY_3,KEY_4]:
				key(k)
			step(4)
		expect(p.up == [1,1,1,1,0,0,0],"Quatre achats successifs")
		expect(s.time > before,"La partie avance pendant l’ouverture du panneau")
		key(KEY_TAB)
		expect(not game.ui.hud.weapon_panel_open,"Tab referme le panneau")
		expect(game.ui.hud._upgrade_boxes(p).size() == 3,"Tab laisse les protections accessibles")
		key(KEY_TAB)
		key(KEY_ESCAPE)
		expect(not game.ui.hud.weapon_panel_open,"La pause ferme le panneau")
		key(KEY_ESCAPE)
		game._render(0.0)
		expect(game.ui.hud.weapon_panel_open,"Reprendre près du comptoir rouvre le panneau")
		p.pos = Vector2.ZERO
		game._render(0.0)
		expect(not game.ui.hud.weapon_panel_open and game.ui.hud._upgrade_boxes(p).is_empty(),
			"Sortir de portée ferme l’armurerie")
		key(KEY_5)
		step()
		expect(p.up[Catalog.ARMORY_HELMET] == 0,"Portée de l’armurerie")
		p.pos = s.armory_pos
		p.cash = 1800
		if cls == 0:
			game._render(0.0)
			var ammo: int = p.mag
			var cards: Dictionary = game.ui.hud._upgrade_boxes(p)
			expect(cards.size() == 7,"Les sept cartes se rouvrent en revenant au comptoir")
			for index in range(Catalog.ARMORY_HELMET,Catalog.UPGRADES.size()):
				click(true,cards[index].get_center())
				step(21)
				click(false,Vector2.ZERO)
			expect(p.mag == ammo,"Un clic maintenu sur chaque carte d’atelier ne tire pas")
		else:
			for k in [KEY_5,KEY_6,KEY_7]:
				key(k)
			step(3)
		expect(p.up == [1,1,1,1,1,1,1],"Achat des trois armures")
		expect(game.ui.hud._near_armory(p),"Le HUD affiche l’armurerie sur le site actif")
		expect(p.max_hp > Catalog.CLASSES[cls].hp and is_equal_approx(p.vision,.8*1.15) and p.resistance > 0.0,"Effets armure")
		p.pos = Vector2.ZERO
		p.cash = 1800
		step()
		expect(not game.world.sight.visible_at(Vector2(-9,-9)),"Obstacle opaque")
		expect(not game.world.sight.visible_at(Vector2(19,0)),"Sas opaque")
		expect(game.world.sight.visible_at(Vector2(4,0)),"Ligne libre")
		p.pos = Vector2(14,0)
		key(KEY_E)
		step(3)
		expect(s.opened.has(2) and game.world.sight.visible_at(Vector2(19,0)),"Ouverture du sas")
		expect(p.weapon_stage == 0 and game.ui.hud._weapon_change == 0.0,
			"L’ouverture rend l’arme achetable sans lancer de changement d’arme")
		var before_purchase: int = p.cash
		p.pos = Arena.WEAPON_SITES[2]
		key(KEY_E)
		step(3)
		expect(p.weapon_stage == 1 and p.cash == before_purchase-Catalog.weapon_cost(1),
			"Le coffre du Hangar vend le prochain palier")
		expect(game.ui.hud._weapon_change > 0.0 and game.ui.hud._old_weapon == Catalog.weapon_spec(cls,0).weapon,
			"Un achat local anime le passage de l’ancienne arme à la nouvelle")
		expect(game.world.quay.weapon_vendors.size() == Arena.DOORS.size() + 1
			and game.world.quay.weapon_vendors[2].visible and p.weapon_annexes.has(2),
			"Chaque annexe a un coffre d’armes et celui du Hangar est visible")
		p.pos = Vector2(14,0)
		var chest_pos: Vector2 = p.pos+Vector2(0,2.1)
		s.drops[800] = {"pos":chest_pos,"kind":"chest","ttl":32.0,"scope":"personal","owner":0,"rarity":"common"}
		step()
		expect(game.world.drops.has(800),"Coffre 3D")
		p.pos = chest_pos
		step()
		expect(not s.drops.has(800) and game.ui.hud.reveal.visible,"Ouverture sans menu")
		var t: float = s.time
		step(100)
		expect(s.time > t+1.6 and game.ui.hud.reveal.visible,"La simulation continue")
		game.sim._apply_chest_reward(p,"cosmic","cosmic_weapon")
		game.sim._apply_chest_reward(p,"cosmic","roll")
		p.mag = p.mag_size
		key(KEY_SPACE)
		step()
		expect(p.roll_time == 0.0,"Espace libre")
		key(KEY_SHIFT)
		click(true)
		step(10)
		expect(p.roll_time>0 and p.mag==p.mag_size and p.cosmic and not p.gold,"Roulade sans tir et saignement cosmique")
		click(false)
		step(16)
		expect(p.roll_time==0.0 and p.roll_cooldown>0,"Récupération")
		p.pos = Vector2.ZERO
		var explosive: int = p.grenades
		expect(not p.decoy_unlocked and p.decoys == 0,"Gros Bébé verrouillé au départ")
		key(KEY_H)
		key(KEY_H,false)
		step()
		expect(p.decoys == 0 and not p.decoy_unlocked,"H respecte le verrouillage du leurre")
		step()
		game.sim._apply_chest_reward(p,"cosmic","decoy")
		var decoy: int = p.decoys
		key(KEY_G)
		key(KEY_G,false)
		key(KEY_H)
		key(KEY_H,false)
		step()
		expect(s.phase == "fight" and p.grenades == explosive-1,"Un appui bref sur G consomme une grenade en combat")
		expect(p.decoys == decoy-1,"Un appui bref sur H consomme un Gros Bébé débloqué")
		click(true,Vector2.ZERO,MOUSE_BUTTON_RIGHT)
		click(false,Vector2.ZERO,MOUSE_BUTTON_RIGHT)
		step()
		expect(game.ui.hud._note == "COUP DE COUTEAU","Un clic droit bref déclenche le retour visuel du couteau")
		if cls == 0:
			_check_cosmic_reveal()
			_check_combat_feedback(s,p)
			_check_sidearm(p)
		game._menu()
		await process_frame
		expect(game.ui.menu.visible and not game.world.sight.veil.visible,"Retour au menu")
	_check_depot_remote_motion()
	game.queue_free()
	await process_frame
	print("Scene / %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
