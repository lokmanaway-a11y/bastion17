extends "res://ui/ink.gd"
## Non-modal presentation. The host already granted the reward at the moment of opening.
const Loot = preload("res://game/loot.gd")
const Chest = preload("res://art/chest.gd")
const Controls = preload("res://ui/controls.gd")
const REVEAL_AT := 1.4
const DURATION := 3.9
const COSMIC_REVEAL_AT := 0.78
const COSMIC_DURATION := 2.45
const COSMIC_FLASH_DURATION := 0.16
const OPENING_COLOR := Color("58f2dd")
const COSMIC_FLASH_COLOR := Color("ffe6ff")
const EXPLAIN := {
	"damage":"Dégâts de base +15 %",
	"supplies":"+35 PV",
	"shield":"Invulnérable pendant 8 s",
	"rear_shot":"Tir arrière · 50 % des dégâts",
	"heavy_damage":"Jusqu’à +30 % de dégâts",
	"double_shot":"Seconde salve · dégâts cumulables",
	"reload_up":"Temps de rechargement −8 %",
	"bowie":"Un couteau de combat plus puissant",
	"minimap":"Plan, alliés et cibles visibles",
	"fast_revive":"Réanime les alliés en 5 s",
	"gold_weapon":"Amélioration de l’arme de classe",
	"cosmic_weapon":"Les balles font saigner la cible",
	"roll":"Roulade invulnérable",
	"grenade":"Explosion sur une zone",
	"decoy":"Leurre déverrouillé · attire 10 s",
	"extended_mag":"Capacité du chargeur +10 %",
	"military_boots":"Vitesse de déplacement +4 %",
	"reinforced_vest":"+10 PV maximum",
	"stabilized_barrel":"Dispersion −12 %",
	"hazard_pay":"Argent par élimination +5 %",
	"individual_kit":"+15 PV au début d’une manche",
	"armor_piercing":"10 % de chances de traverser une cible",
	"last_round":"Dernière balle · dégâts +50 %",
	"hardened":"Dégâts reçus −5 %",
	"ricochet":"20 % de rebondir · 50 % des dégâts",
	"incendiary":"15 % de brûler la cible pendant 3 s",
	"cold_blood":"Cadence +15 % sous 35 % des PV",
	"down_sidearm":"Arme de secours disponible à terre",
	"combat_medic":"Réanime les alliés en 5,5 s",
	"cryo":"15 % de ralentir de 25 % pendant 2 s",
	"survival_instinct":"Après un coup : vitesse +20 % · 1,5 s",
	"side_shot":"Tous les 5 tirs · côtés à 50 %",
	"predator":"Dégâts +15 % sur une cible sous 30 %",
	"ammo_economy":"15 % de tirer sans consommer",
	"adrenaline":"10 morts en 5 s · vitesse +12 % (4 s)",
	"proximity_detector":"Indique les menaces proches masquées",
	"explosive_charge":"Tous les 12 tirs · explosion à 40 %",
	"sentinel_drone":"Tir de soutien toutes les 0,8 s",
	"second_chance":"Après 5 s à terre · 30 % des PV (×1)",
	"fan_shot":"Deux tirs à ±20° · 30 % chacun",
	"magnetic_field":"Attire les bonus ordinaires à 5 m",
	"vampirism":"+1 PV tous les 3 morts · 10 PV/10 s",
	"electric_discharge":"4 ennemis étourdis 0,7 s · toutes les 15 s",
	"ghost_shooter":"Traverse +1 ennemi · dégâts −30 %",
	"reactive_armor":"Bloque et repousse · toutes les 25 s",
	"last_stand":"Allié à terre · cadence +25 % · vitesse +15 %",
	"tactical_reload":"+40 % du chargeur tous les 20 morts",
	"gravity_pulse":"Repousse à 4 m · recharge 25 s",
	"holographic_decoy":"Copie le soldat 4 s · recharge 35 s",
	"spectral_phase":"Traverse les zombies 2 s sans tir · 30 s",
	"rescue_beacon":"Alliés proches : +5 PV/s pendant 6 s · 60 s",
	"cosmic_overcharge":"Cadence +30 % et tirs gratuits · 5 s / 45 s",
	"temporal_wave":"Ralentit de 50 % à 5 m · 4 s / 40 s"
}
var scene := SubViewport.new()
var chest := Chest.new()
var lamp := OmniLight3D.new()
var sound := AudioStreamPlayer.new()
var current := {}
var waiting := []
var t := 0.0
var controls := Controls.new()

func _ready() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	scene.own_world_3d = true
	scene.transparent_bg = true
	scene.size = Vector2i(336,300)
	scene.msaa_3d = Viewport.MSAA_2X
	add_child(scene)
	scene.add_child(chest)
	var camera := Camera3D.new()
	scene.add_child(camera)
	camera.position = Vector3(1.48,2.1,4.1)
	camera.fov = 27.0
	camera.look_at(Vector3(0,.66,0))
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b0dcff")
	env.ambient_light_energy = .56
	camera.environment = env
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42,-30,0)
	key.light_energy = 1.15
	scene.add_child(key)
	scene.add_child(lamp)
	lamp.position = Vector3(0,1.3,1.15)
	lamp.omni_range = 2.6
	add_child(sound)
	sound.stream = preload("res://audio/cache.wav")
	sound.volume_db = -15.0
	clear()

func _exit_tree() -> void:
	sound.stop()

func stop_sound() -> void:
	sound.stop()

func clear() -> void:
	waiting.clear()
	current = {}
	scene.render_target_update_mode = SubViewport.UPDATE_DISABLED
	sound.stop()
	hide()

func push(event: Dictionary) -> void:
	waiting.append(event)
	if current.is_empty():
		_next()

func _next() -> void:
	if waiting.is_empty():
		clear()
		return
	current = waiting.pop_front()
	t = 0.0
	modulate.a = 1.0
	show()
	scene.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	chest.open_amount(0.0)
	chest.rotation.y = -.42
	chest.position.y = 0.0
	lamp.light_color = OPENING_COLOR
	lamp.light_energy = 0.0
	if not AudioServer.is_bus_mute(0):
		sound.play()
	queue_redraw()

func advance(dt: float) -> void:
	if current.is_empty(): return
	sound.stream_paused = dt <= 0.0
	t += dt
	# Keep the reticle readable when tracking a target near the right edge.
	var box := Rect2(size.x-300,size.y*.46-143,300,286)
	var aim_over_card := not controls.gamepad and box.has_point(get_local_mouse_position())
	modulate.a = move_toward(modulate.a,.18 if aim_over_card else 1.0,dt*8.0)
	if t >= _duration():
		_next()
		return
	var f := smoothstep(.18,.58,t)
	chest.open_amount(f)
	chest.rotation.y = -.42*(1.0-smoothstep(0,.48,t))+.08*sin(t*3)
	chest.position.y = -.04*sin(PI*f)
	lamp.light_color = _color()
	lamp.light_energy = f*(1.1 + 4.0*_reveal_glow())
	queue_redraw()

func _reveal_at() -> float:
	return COSMIC_REVEAL_AT if current.rarity == "cosmic" else REVEAL_AT

func _duration() -> float:
	return COSMIC_DURATION if current.rarity == "cosmic" else DURATION

func _reveal_glow() -> float:
	var elapsed := t - _reveal_at()
	if elapsed < 0.0:
		return 0.0
	if current.rarity == "cosmic":
		return 1.0 - smoothstep(0.0,COSMIC_FLASH_DURATION,elapsed)
	return exp(-elapsed*9.0)

func _color() -> Color:
	if t >= _reveal_at():
		return Loot.RARITIES[current.rarity].color
	var color := OPENING_COLOR.lerp(Color("49b7ff"),smoothstep(.2,.8,t))
	return color.lerp(Color("cf7bff"),smoothstep(.82,1.24,t))

func _draw() -> void:
	if current.is_empty(): return
	var shade := _color()
	var rarity: Dictionary = Loot.RARITIES[current.rarity]
	var entry := smoothstep(0,.24,t)
	var exit := smoothstep(_duration()-.3,_duration(),t)
	var open := smoothstep(.18,.62,t)
	var pop := _reveal_glow()
	var pos := Vector2(size.x-156+280.0*(1-entry+exit),size.y*.46)
	draw_set_transform(pos)
	cut(Rect2(-134,-126,268,252),Color("06131ef3"),13,Color(shade,.68))
	gradient(Rect2(-133,-124,266,138),Color(shade,.025),Color(shade,.15),true)
	for i in 7:
		var j := float(i-3)
		var center := Vector2(0,24)
		var tip := Vector2(j*34.0+sin(i*4.5+t*4)*6,-119+absf(j)*11)
		var edge := Vector2(9.0+(i%3)*3,0)
		var c := Color(shade,(.66+.22*sin(i+t*6))*open)
		draw_polygon(PackedVector2Array([center-Vector2(7,0),tip-edge,tip+edge,center+Vector2(7,0)]),
			PackedColorArray([c,Color(shade,.05*open),Color(shade,.05*open),c]))
	var s := .72 + .28*entry + (.04 if current.rarity == "cosmic" else .12)*pop
	draw_texture_rect(scene.get_texture(),Rect2(Vector2(0,12)-Vector2(89,79)*s,Vector2(178,158)*s),false)
	# Bright core rises from the cavity, in front of the open lid.
	if open > .005:
		var col := Color(shade,open*.78)
		draw_polygon(PackedVector2Array([Vector2(-45,20),Vector2(-53,-88),Vector2(49,-88),Vector2(42,27)]),
			PackedColorArray([col,Color(shade,.0),Color(shade,.0),col]))
		for i in 5:
			var x := float(i-2)*13.0
			var h := 77+15*sin(t*7+i)
			gradient(Rect2(x-2,20-h,4,h),Color(WHITE,0),Color(WHITE,.74*open),true)
	for i in 30:
		var f := fposmod(t*1.1+i*.387,1.0)
		var p := Vector2(sin(i*53.41)*(22+f*72),-f*(100+(i%4)*6))
		draw_line(p,p+Vector2(0.0,3+(i%5)),Color(shade,open*sin(f*PI)),1.6,true)
	for j in 4:
		draw_circle(Vector2(0,9),9+6.0*j+pop*13.0,Color(shade,open*(.06+.08*pop)))
	if pop > .01:
		if current.rarity == "cosmic":
			draw_circle(Vector2(0,8),49,Color(COSMIC_FLASH_COLOR,.18*pop),true,-1,true)
			draw_line(Vector2(-64,8),Vector2(64,8),Color(COSMIC_FLASH_COLOR,pop),1.5+pop*2.0,true)
		else:
			draw_line(Vector2(-125,8),Vector2(125,8),Color(WHITE,pop),1.5+pop*4.0,true)
	slab(-133,-126,267,3,shade)
	var revealed_at := _reveal_at()
	if t < revealed_at:
		var scope := "COLLECTIF" if current.get("scope","personal") == "team" else "PERSONNEL"
		var recipient: String = current.get("recipient_name","")
		txt(0,-95,"COFFRE   /   "+scope if recipient.is_empty() else "BUTIN   /   "+recipient,mono,14,WHITE,.5,245)
		txt(0,96,"DÉVERROUILLAGE",mono,15,shade,.5)
	else:
		txt(0,-91,rarity.name.to_upper(),bold,26,shade,.5,250,true)
		var rise := smoothstep(revealed_at,revealed_at+.35,t)
		var h := 9.0-57.0*rise+sin(t*5.0)*3.0
		var point := Vector2(0,h)
		draw_circle(point,28,Color(shade,.23))
		draw_circle(point,22,INK)
		draw_arc(point,22,-PI/2,-PI/2+TAU,8,shade,2.4,true)
		match current.reward:
			"minimap":
				draw_circle(point,12,shade,false,1.4,true)
				draw_line(point,point+Vector2(9,-9),shade,2,true)
				draw_circle(point+Vector2(-5,5),2,WHITE)
			"gold_weapon","cosmic_weapon":
				var star := PackedVector2Array()
				for i in 8:
					star.append(point+Vector2.from_angle(PI*i*.25)*(16.0 if i%2==0 else 6.0))
				draw_colored_polygon(star,Loot.CHEST_COLOR if current.reward == "gold_weapon" else shade)
				draw_circle(point,3,WHITE)
			"supplies": cross(0,h,shade,10)
			"shield": draw_arc(point,12,0,TAU,6,shade,3,true)
			"rear_shot":
				arrow(-6,h,shade,-1,8,3)
				arrow(6,h,shade,1,8,3)
			_: chevrons(0,h-2,shade,1.25)
		var title: String = Loot.REWARDS.get(current.reward,{}).get("name","Récompense")
		if current.reward == "gold_weapon":
			title = current.get("weapon","ARME")+" EN OR"
		txt(0,82,title.to_upper(),bold,22,WHITE,.5,245)
		var explanation: String = EXPLAIN.get(current.reward,"")
		match current.reward:
			"bowie": explanation = controls.prompt("knife")+" · "+explanation
			"grenade": explanation = controls.prompt("grenade")+" · "+explanation
			"decoy": explanation = controls.prompt("decoy")+" · "+explanation
		if Loot.REWARDS.get(current.reward,{}).get("active",false):
			explanation = controls.prompt("roll")+" · "+explanation
		var lines := _description_lines(explanation)
		for index in lines.size():
			txt(0,107+index*15-(lines.size()-1)*6,lines[index],body,15,shade,.5,244)
	draw_set_transform(Vector2.ZERO)

func _description_lines(description: String) -> Array[String]:
	var lines: Array[String] = []
	var current_line := ""
	for word in description.split(" ",false):
		var next := word if current_line.is_empty() else current_line+" "+word
		if not current_line.is_empty() and span(body,15,next) > 242.0:
			lines.append(current_line)
			current_line = word
		else:
			current_line = next
	if not current_line.is_empty():
		lines.append(current_line)
	return lines
