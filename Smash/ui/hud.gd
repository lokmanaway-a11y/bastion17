extends "res://ui/ink.gd"

const Catalog = preload("res://game/catalog.gd")
const Arena = preload("res://game/arena.gd")
const Loot = preload("res://game/loot.gd")
const Sim = preload("res://game/simulation.gd")
const Reveal = preload("res://ui/reveal.gd")
const Controls = preload("res://ui/controls.gd")
var reveal := Reveal.new()
var controls := Controls.new()
var sight
const PADDING := 22.0
const MAP_SCALE := 2.0
const HIT_FLASH_SECONDS := 0.13
const KILL_FLASH_SECONDS := 0.20
const COMBO_SECONDS := 1.15
const WEAPON_BOX := Vector2(278,100)

var show_reticle := true
var weapon_panel_open := false
var pad_reticle := Vector2.ZERO
var _state := {}
var _local_id := 1
var _note := ""
var _tint := MINT
var _notice_time := 0.0
var _hit_time := 0.0
var _kill_time := 0.0
var _combo_count := 0
var _combo_time := 0.0
var _earn := 0
var _last_cash := 0
var _earn_time := 0.0


func _ready() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(reveal)


func reset() -> void:
	reveal.clear()
	_state = {}
	_earn = 0
	_last_cash = 0
	_hit_time = 0.0
	_kill_time = 0.0
	_combo_count = 0
	_combo_time = 0.0
	_notice_time = 0.0
	_earn_time = 0.0
	show_reticle = true
	weapon_panel_open = false
	show()
	queue_redraw()


func render(state: Dictionary, local_id: int, dt: float) -> void:
	reveal.advance(dt)
	_state = state
	_local_id = local_id
	_hit_time = maxf(0.0,_hit_time-dt)
	_kill_time = maxf(0.0,_kill_time-dt)
	_combo_time = maxf(0.0,_combo_time-dt)
	if _combo_time == 0.0:
		_combo_count = 0
	_notice_time = maxf(0.0,_notice_time-dt)
	_earn_time = maxf(0.0,_earn_time-dt)
	if local_id in state.players:
		var cash: int = state.players[local_id].cash
		if cash > _last_cash:
			_earn = cash - _last_cash + (_earn if _earn_time > 0 else 0)
			_earn_time = 1.0
		_last_cash = cash
	queue_redraw()


func _say(note: String, tint: Color = MINT) -> void:
	_note = note
	_tint = tint
	_notice_time = 2.0


func fx(events: Array) -> void:
	for event in events:
		var who: int = event.get("id",0)
		var mine := who == _local_id
		match event.type:
			"loot":
				if mine or _local_id in event.get("recipients",[]):
					reveal.push(event)
				elif _state.players.has(who):
					if event.rarity == "cosmic":
						var award: Dictionary = event.duplicate()
						award.recipient_name = _state.players[who].name
						reveal.push(award)
					else:
						var reward: String = Loot.REWARDS.get(event.reward,{}).get("name","Récompense")
						_say(_state.players[who].name + "  /  " + reward,Loot.RARITIES[event.rarity].color)
			"death","respawn":
				if _state.players.has(who):
					_say(_state.players[who].name + (" revient en jeu" if event.type == "respawn" else " est tombé"),MINT if event.type == "respawn" else RED)
				if mine and event.type == "death":
					reveal.clear()
			"notice":
				if mine or who == 0:
					_say(event.text, AMBER)
			"door":
				var gate: Dictionary = Arena.DOORS[event.door-1]
				_say(gate.name + " · " + gate.perk + " · Nouveau palier d’arme")
				_notice_time = 3.2
			"weapon_purchase":
				if mine and _state.players.has(who):
					var spec := Catalog.weapon_spec(_state.players[who].cls,event.stage)
					_say("%s · Palier %d/%d" % [spec.weapon,event.stage,Catalog.FINAL_WEAPON_STAGE])
			"upgrade":
				if mine:
					_say(Catalog.UPGRADES[event.index] + "  " + Catalog.UPGRADE_EFFECTS[event.index])
			"decoy_start":
				_say("GROS BÉBÉ  /  LEURRE ACTIF · 10 s",AMBER)
			"knife":
				if mine:
					_say("COUP DE BOWIE" if event.get("bowie",false) else "COUP DE COUTEAU",MINT)
			"explosion":
				if mine and event.get("kind","") == "grenade":
					_say("GRENADE EXPLOSIVE",AMBER)
			"pickup":
				if mine or event.kind == "freeze":
					var bonus: Dictionary = Catalog.BONUSES[event.kind]
					_say(bonus.name,bonus.color)
			"hit":
				if mine and not event.get("bleeding",false):
					_hit_time = HIT_FLASH_SECONDS
			"kill":
				if mine:
					_kill_time = KILL_FLASH_SECONDS
					_combo_count = mini(_combo_count+1,100)
					_combo_time = COMBO_SECONDS
			"revive", "down":
				if not _state.is_empty() and _state.players.has(who):
					var up: bool = event.type == "revive"
					var label: String = _state.players[who].name
					_say(label + (" est de retour" if up else " est à terre"),MINT if up else RED)


func _draw() -> void:
	if _state.is_empty() or not _state.players.has(_local_id):
		return
	var p: Dictionary = _state.players[_local_id]
	var unit: Dictionary = Catalog.CLASSES[p.cls]
	var hurt := clampf(p.hurt/0.3,0.0,1.0)
	var health: float = float(p.hp)/float(p.get("max_hp",unit.hp))
	var critical := 1.0-clampf(health/0.40,0.0,1.0)
	var pulse := 0.90+0.10*sin(_state.time*6.7)
	var red := maxf(0.78*hurt,(0.28+0.54*critical)*critical*pulse)
	if p.hp <= 0:
		red = 0.75
	if red > 0.02:
		_vignette(red)
	_wave()
	if p.minimap and not _state.get("wendigo_active",false):
		_radar(p)
	else:
		var area: Dictionary = Arena.ROOMS[Arena.room_at(p.pos)]
		cut(Rect2(size.x-PADDING-200,PADDING,200,35),DARK,7)
		txt(size.x-PADDING-14,PADDING+24,area.name.to_upper(),bold,18,area.tint,1,178)
	_health(p,unit)
	_player_status(p)
	_proximity_alert(p)
	var over_upgrade := _shop(p)
	_context(p)
	if show_reticle and p.hp > 0:
		_aim(p,unit,over_upgrade)
		if _combo_count >= 2:
			_combo()


func _vignette(alpha: float) -> void:
	var red := Color(0.94,0.022,0.045,alpha)
	var clear := Color(red,0)
	var h := size.y*0.23
	var w := size.x*0.16
	gradient(Rect2(0,0,size.x,h),red,clear,true)
	gradient(Rect2(0,size.y-h,size.x,h),clear,red,true)
	gradient(Rect2(0,0,w,size.y),red,clear)
	gradient(Rect2(size.x-w,0,w,size.y),clear,red)


func _proximity_alert(p: Dictionary) -> void:
	var direction: Vector2 = p.get("proximity_direction",Vector2.ZERO)
	if p.hp <= 0 or direction.is_zero_approx():
		return
	direction = Vector2(direction.x,direction.y*.836).normalized()
	var side := direction.orthogonal()
	var point := size*.5 + direction*minf(108.0,size.y*.16)
	var tint := Color(RED,.78+.22*sin(_state.time*9.0))
	for offset in [0.0,9.0]:
		var base := point + direction*offset
		var shape := PackedVector2Array([base-side*8,base+direction*7,base+side*8])
		draw_polyline(shape,INK,5.0,true)
		draw_polyline(shape,tint,2.4,true)


func _raclure_arm(enemy: Dictionary, cx: float, y: float) -> void:
	var arm: int = enemy.capture_arm
	var hp: int = enemy.arm_hp[arm]
	var fraction := clampf(float(hp)/enemy.arm_max_hp[arm],0.0,1.0)
	var victim: Dictionary = _state.players.get(enemy.capture_target,{})
	var caption := "BRAS ATTAQUANT"
	if not victim.is_empty():
		caption += " · %s IMMOBILISÉ" % victim.name
	cut(Rect2(cx-200,y,400,48),DARK,9,AMBER)
	txt(cx-183,y+20,caption,bold,17,AMBER,0,288)
	txt(cx+182,y+20,"%d PV" % hp,mono,14,AMBER,1)
	slab(cx-183,y+30,366,7,HAIR)
	slab(cx-183,y+30,366*fraction,7,AMBER)


func _boss_name(kind: String) -> String:
	match kind:
		"wendigo": return "WENDIGO"
		"symbiote": return "SYMBIOTE"
		"raclure": return "LA LONGUE RACLURE"
		"elite": return "UNITÉ D’ÉLITE"
	return "COLOSSE"


func _wave() -> void:
	var x := PADDING
	var y := PADDING
	var cx := size.x*0.5
	var title := "MANCHE"
	var accent := MINT
	if _state.dogs:
		title = "MEUTE"
		accent = AMBER
	if _state.boss:
		title = _boss_name(_state.get("boss_kind",""))
		accent = RED
	if _state.elite:
		title = "ÉLITE" if not _state.dogs else "ÉLITE + MEUTE"
	cut(Rect2(x,y,180,76),DARK,11)
	slab(x,y,4,76,accent)
	txt(x+14,y+58,"%02d" % _state.wave,display,48,WHITE,0,54)
	txt(x+80,y+31,title,bold,22,accent,0,93)
	skull(x+88,y+51,FADED,0.86)
	txt(x+104,y+56,"%d" % _state.left,mono,17)
	if _state.phase == "break":
		var label := "MANCHE %02d" % _state.wave
		if _state.dogs:
			label = "CHIENS ZOMBIES"
		if _state.boss:
			label = _boss_name(_state.get("boss_kind","")) + (" + MEUTE" if _state.dogs else "")
		if _state.elite:
			label = "UNITÉ D’ÉLITE" + (" + MEUTE" if _state.dogs else "")
		var w := maxf(300.0,span(bold,32,label)+110)
		cut(Rect2(cx-w/2,y,w,56),DARK,9)
		stripes(cx-w/2+13,y+20,3,accent,15)
		txt(cx-w/2+50,y+39,label,bold,32)
		txt(cx+w/2-24,y+39,str(ceili(_state.timer)),bold,32,accent,1)
		slab(cx-w/2,y+56,w*minf(1.0,_state.timer/(Sim.FIRST_BREAK if _state.wave == 1 else Sim.ROUND_BREAK)),3,accent)
		if _state.wave > 1:
			var reward := 150 if 3 in _state.opened else 75
			txt(cx,y+83,"+%d crédits    /    +25 PV    /    Chargeur plein" % reward,body,16,WHITE,0.5,INF,true)
		return
	if _state.boss:
		for enemy in _state.enemies.values():
			if enemy.kind not in ["boss","wendigo","symbiote","raclure"]:
				continue
			if enemy.get("hidden",false) or not _visible_in_blackout(enemy.pos):
				continue
			var hp := clampf(float(enemy.hp)/enemy.max_hp,0,1)
			cut(Rect2(cx-200,y,400,54),DARK,10)
			skull(cx-175,y+20,RED)
			txt(cx-155,y+27,_boss_name(enemy.kind),bold,21,WHITE)
			if enemy.kind == "symbiote" and enemy.get("absorbed",0) > 0:
				txt(cx-45,y+25,"ABSORBÉS  %d" % enemy.absorbed,mono,13,AMBER)
			txt(cx+182,y+26,"%d PV" % enemy.hp,mono,14,RED,1)
			slab(cx-183,y+36,366,7,HAIR)
			slab(cx-183,y+36,366*hp,7,RED)
			if enemy.kind == "raclure" and enemy.get("capture_arm",-1) >= 0:
				_raclure_arm(enemy,cx,y+61)
			return
	if _state.elite:
		var count := 0
		for e in _state.enemies.values():
			if e.kind == "elite": count += 1
		if count > 0:
			cut(Rect2(cx-138,y,276,40),DARK,8)
			txt(cx,y+27,"UNITÉ D’ÉLITE   /   %02d" % count,bold,22,RED,.5)


func _radar(p: Dictionary) -> void:
	var x := size.x-PADDING-168
	var y := PADDING
	var origin := Vector2(x+84,y+73)
	cut(Rect2(x,y,168,166),Color("04131bdd"),11)
	for i in Arena.ROOMS.size():
		var accessible: bool = i == 0 or i in _state.opened
		var color := Color("244751") if accessible else Color("132833")
		for rect: Rect2 in Arena.ROOMS[i].cells:
			draw_rect(Rect2(origin + rect.position*MAP_SCALE,rect.size*MAP_SCALE),color)
	for prop in Arena.PROPS:
		draw_rect(Rect2(origin + prop.rect.position*MAP_SCALE,prop.rect.size*MAP_SCALE),INK)
	for wall in Arena.WALLS:
		draw_rect(Rect2(origin + wall.position*MAP_SCALE,wall.size*MAP_SCALE),Color("547784"))
	for door in Arena.DOORS:
		if door.id not in _state.opened:
			var r := Rect2(origin + door.rect.position*MAP_SCALE,door.rect.size*MAP_SCALE)
			draw_rect(r.grow(0.8),AMBER)
	for link in Arena.LINKS:
		if not Arena.link_is_open(link,_state.opened):
			var r := Rect2(origin + link.rect.position*MAP_SCALE,link.rect.size*MAP_SCALE)
			draw_rect(r.grow(0.8),AMBER)
	for item in _state.drops.values():
		if not sight.visible_at(item.pos): continue
		var at: Vector2 = origin + item.pos*MAP_SCALE
		cross(at.x,at.y,Loot.CHEST_COLOR if item.kind == "chest" else Catalog.BONUSES[item.kind].color,3.8)
	for foe in _state.enemies.values():
		if foe.get("hidden",false) or not sight.visible_at(foe.pos): continue
		var marker_size := 4.7 if foe.kind in ["boss","wendigo","symbiote","raclure"] else 2.25
		draw_circle(origin + foe.pos*MAP_SCALE,marker_size,RED,true,-1,true)
	var ids: Array = _state.players.keys()
	ids.erase(_local_id)
	ids.append(_local_id)
	for id in ids:
		var mate: Dictionary = _state.players[id]
		var at: Vector2 = origin + mate.pos*MAP_SCALE
		if mate.hp <= 0:
			cross(at.x,at.y,RED,5)
		elif id == _local_id:
			var aim: Vector2 = mate.aim if mate.aim != Vector2.ZERO else Vector2.UP
			var side := aim.orthogonal()
			draw_circle(at,5.6,INK,true,-1,true)
			draw_colored_polygon(PackedVector2Array([at+aim*7,at-aim*4+side*4,at-aim*2,at-aim*4-side*4]),WHITE)
		else:
			draw_circle(at,3.8,MINT,true,-1,true)
	var room_name: String = Arena.ROOMS[Arena.room_at(p.pos)].name
	txt(x+84,y+157,room_name.to_upper(),mono,13,MINT,0.5,160)


func _reload_fraction(p: Dictionary, unit: Dictionary) -> float:
	var duration: float = maxf(p.get("reload_time",unit.reload),0.01)
	return clampf(1.0-p.reload/duration,0,1)


func _health(p: Dictionary, unit: Dictionary) -> void:
	var x := PADDING
	var y := size.y-PADDING-WEAPON_BOX.y
	var tint: Color = Loot.CHEST_COLOR if _has_gold_weapon(p) else (RED if p.cosmic else unit.color)
	var max_hp: int = p.get("max_hp",unit.hp)
	var hp := clampf(float(p.hp)/max_hp,0,1)
	var health_color := RED if hp < 0.3 else MINT
	cut(Rect2(Vector2(x,y),WEAPON_BOX),DARK,11)
	cross(x+20,y+23,health_color,7)
	txt(x+36,y+31,str(p.hp),bold,27)
	txt(x+83,y+29,"/ %d" % max_hp,mono,14,FADED)
	slab(x+139,y+18,124,10,HAIR)
	slab(x+139,y+18,124*hp,10,health_color)
	line(x+14,y+43,x+263,y+43,HAIR)
	firearm(p.cls,Vector2(x+47,y+72),72,tint,DARK,p.get("weapon_stage",Catalog.FINAL_WEAPON_STAGE))
	txt(x+88,y+77,p.get("weapon_name",unit.weapon),bold,21,tint,0,77)
	if p.fury > 0:
		txt(x+263,y+77,"ILLIMITÉ",mono,14,AMBER,1)
	elif p.reload > 0:
		txt(x+263,y+67,"RECHARGE",mono,14,AMBER,1)
		slab(x+169,y+76,94,5,HAIR)
		slab(x+169,y+76,94*_reload_fraction(p,unit),5,AMBER)
	else:
		var low: bool = p.mag < p.mag_size*0.21
		txt(x+212,y+82,str(p.mag),bold,36,AMBER if low else WHITE,1)
		txt(x+264,y+79,"/ %d" % p.mag_size,mono,14,FADED,1)

func _visible_in_blackout(pos: Vector2) -> bool:
	return not _state.get("wendigo_active",false) or sight.visible_at(pos)


func _teammates(top: float) -> void:
	var x := PADDING
	var ty := top
	for id in _state.players:
		if id == _local_id:
			continue
		var mate: Dictionary = _state.players[id]
		if not _visible_in_blackout(mate.pos):
			continue
		var spec: Dictionary = Catalog.CLASSES[mate.cls]
		ty -= 28
		slab(x,ty,244,26,DARK)
		person(x+16,ty+13,spec.color,0.72)
		txt(x+32,ty+18,mate.name,body,15,WHITE,0,127)
		if mate.get("grabbed_by",0) != 0:
			txt(x+232,ty+18,"IMMOBILISÉ",mono,12,AMBER,1)
		elif mate.hp > 0:
			slab(x+167,ty+10,65,6,HAIR)
			slab(x+167,ty+10,65*clampf(float(mate.hp)/mate.get("max_hp",spec.hp),0.0,1.0),6,MINT)
		else:
			txt(x+232,ty+18,"MORT" if mate.life == "dead" else "%02d s" % ceili(mate.bleedout),mono,13,RED,1)


func _player_status(p: Dictionary) -> void:
	var x := PADDING
	var y := size.y-PADDING-WEAPON_BOX.y-51
	cut(Rect2(x,y,WEAPON_BOX.x,44),DARK,8)
	credits(x+18,y+22)
	txt(x+35,y+30,str(p.cash),bold,27,Loot.CHEST_COLOR,0,85)
	if _earn_time > 0:
		var cash_width := minf(85,span(bold,27,str(p.cash)))
		txt(x+43+cash_width,y+29,"+%d" % _earn,mono,14,Color(MINT,minf(1.0,_earn_time*4)),0,65)
	skull(x+221,y+22,FADED,0.88)
	txt(x+264,y+29,str(p.kills),bold,19,WHITE,1,31)
	y = _throwables(p,x,y-6)
	y = _equipped_perk(p,x,y)
	y = _bonuses(p,x,y)
	_teammates(y)


func _shop(p: Dictionary) -> bool:
	if p.hp <= 0 or p.get("grabbed_by",0) != 0:
		return false
	var boxes := _upgrade_boxes(p)
	var over_upgrade := false
	var cursor := get_local_mouse_position()
	for index in boxes:
		var box: Rect2 = boxes[index]
		var hovered := not controls.gamepad and box.has_point(cursor)
		_upgrade_card(p,index,box,hovered)
		over_upgrade = over_upgrade or hovered
	var first := PADDING+WEAPON_BOX.x+18.0
	var y := size.y-PADDING-WEAPON_BOX.y
	if boxes.has(Catalog.ARMORY_HELMET):
		var armor_box: Rect2 = boxes[Catalog.ARMORY_HELMET]
		var label := "ATELIER · À PORTÉE"
		cut(Rect2(first,armor_box.position.y-27,span(mono,13,label)+24,22),AMBER,5)
		txt(first+12,armor_box.position.y-11,label,mono,13,INK)
	elif _visible_in_blackout(_state.armory_pos):
		_armory_indicator(p)
	if not weapon_panel_open and not boxes.is_empty():
		var hint := controls.prompt("weapon_panel") + " · AMÉLIORATIONS D’ARME"
		var hint_y := y+87.0
		cut(Rect2(first,hint_y,span(mono,12,hint)+18.0,19),DARK,5)
		txt(first+9,hint_y+13,hint,mono,12,FADED)
	return over_upgrade


func _upgrade_boxes(p: Dictionary) -> Dictionary:
	var boxes := {}
	var first := PADDING+WEAPON_BOX.x+18.0
	var width := minf(730.0,size.x-PADDING-first)
	var y := size.y-PADDING-WEAPON_BOX.y
	var weapon_count := Catalog.ARMORY_HELMET
	if _near_armory(p):
		if weapon_panel_open:
			var weapon_pitch := width/weapon_count
			for i in weapon_count:
				boxes[i] = Rect2(first+weapon_pitch*i,y,weapon_pitch-6,100)
		var armor_count := Catalog.UPGRADES.size()-weapon_count
		var armor_y := y-109.0 if weapon_panel_open else y
		var pitch := width/armor_count
		for i in armor_count:
			boxes[weapon_count+i] = Rect2(first+pitch*i,armor_y,pitch-6,74)
	return boxes


func upgrade_at(pos: Vector2) -> int:
	if not visible or _state.is_empty() or not _state.players.has(_local_id):
		return -1
	var p: Dictionary = _state.players[_local_id]
	if p.hp <= 0:
		return -1
	var boxes := _upgrade_boxes(p)
	for index in boxes:
		if boxes[index].has_point(pos):
			return index
	return -1


func _throwables(p: Dictionary, x: float, top: float) -> float:
	var tools := [["knife","BOWIE" if p.get("bowie",false) else "COUTEAU",MINT],
		["grenade","EXPLOSIVE ×%d" % p.get("grenades",0),AMBER if p.get("grenades",0) > 0 else FADED]]
	if p.get("decoy_unlocked",false):
		tools.append(["decoy","GROS BÉBÉ ×%d" % p.get("decoys",0),AMBER if p.get("decoys",0) > 0 else FADED])
	var pitch := WEAPON_BOX.x/2
	for i in tools.size():
		var left := x+pitch*(i%2)
		var y := top-29.0*(1+floori(i/2.0))
		var prompt := controls.prompt(tools[i][0])
		var key_width := maxf(23.0,span(mono,12,prompt)+8.0)
		var tint: Color = tools[i][2]
		cut(Rect2(left,y,pitch-3,26),DARK,5)
		keycap(left+5,y+4,prompt,tint,key_width,18)
		txt(left+key_width+11,y+17,tools[i][1],mono,12,tint,0,pitch-key_width-17)
	top -= 29.0*ceili(tools.size()/2.0)
	if p.get("decoy_unlocked",false):
		for throwable in _state.get("throwables",{}).values():
			if throwable.kind == "decoy" and throwable.get("armed",false) and _visible_in_blackout(throwable.pos):
				top -= 28
				cut(Rect2(x,top,WEAPON_BOX.x,25),DARK,5)
				txt(x+10,top+17,"GROS BÉBÉ ACTIF",mono,12,AMBER)
				txt(x+WEAPON_BOX.x-10,top+18,"%02d s" % ceili(throwable.ttl),mono,13,WHITE,1)
				break
	return top


func _equipped_perk(p: Dictionary, x: float, top: float) -> float:
	var equipped: String = p.get("active_perk","")
	if equipped.is_empty() and p.get("roll_unlocked",false):
		equipped = "roll"
	var perk: Dictionary = Loot.REWARDS.get(equipped,{})
	if not perk.get("active",false):
		return top
	var remaining: float = p.get("roll_cooldown",0.0) if equipped == "roll" else p.get("active_cd",0.0)
	var tint: Color = (MINT if equipped == "roll" else Loot.RARITIES.cosmic.color) if remaining <= 0.0 else FADED
	var prompt := controls.prompt("roll")
	var key_width := maxf(24.0,span(mono,12,prompt)+8.0)
	var choices := int(p.get("roll_unlocked",false))
	for id in p.get("perks",{}):
		if Loot.REWARDS.get(id,{}).get("active",false):
			choices += 1
	var switch_prompt := "C" if choices > 1 else ""
	var status := "%.1f s" % remaining if remaining > 0.0 else "PRÊT"
	var status_right := x+WEAPON_BOX.x-(34.0 if not switch_prompt.is_empty() else 9.0)
	top -= 30.0
	cut(Rect2(x,top,WEAPON_BOX.x,26),DARK,5)
	keycap(x+5,top+4,prompt,tint,key_width,18)
	var name_x := x+key_width+11.0
	txt(name_x,top+18,perk.name.to_upper(),bold,16,tint,0,status_right-span(mono,12,status)-name_x-8.0)
	txt(status_right,top+17,status,mono,12,tint,1)
	if not switch_prompt.is_empty():
		keycap(x+WEAPON_BOX.x-27,top+4,switch_prompt,MINT,20,18)
	return top


func _armory_indicator(p: Dictionary) -> void:
	var armory: Vector2 = _state.armory_pos
	var bearing: Vector2 = armory-p.pos
	var center := Vector2(PADDING+15,PADDING+100)
	var arrow_dir := bearing.normalized()
	var side := arrow_dir.orthogonal()
	cut(Rect2(PADDING,PADDING+87,180,27),DARK,5,AMBER)
	draw_colored_polygon(PackedVector2Array([center+arrow_dir*7,center-arrow_dir*4+side*4,center-arrow_dir*4-side*4]),AMBER)
	txt(PADDING+29,PADDING+105,"ATELIER",mono,13,AMBER)
	txt(PADDING+171,PADDING+105,"%d m" % ceili(bearing.length()),mono,13,WHITE,1)


func _near_armory(p: Dictionary) -> bool:
	var armory: Vector2 = _state.armory_pos
	return p.hp > 0 and p.get("grabbed_by",0) == 0 and Arena.in_armory_range(p.pos,armory,_state.opened)


func _upgrade_card(p: Dictionary, index: int, box: Rect2, hovered: bool) -> void:
	var x := box.position.x
	var y := box.position.y
	var w := box.size.x
	var h := box.size.y
	var level: int = p.up[index] if index < p.up.size() else 0
	var cost := Catalog.cost(index,level)
	var ready: bool = p.hp > 0 and p.cash >= cost and cost > 0
	var accent := MINT if ready or cost < 0 else FADED
	var fill := Color("103332f5") if ready else DARK
	cut(box,fill.lightened(.13) if hovered else fill,9,WHITE if hovered else (MINT if ready else HAIR))
	if ready:
		slab(x,y,w,2,Color(MINT,.83+.17*sin(_state.time*5.2)))
	var prompt := controls.purchase_prompt(index)
	var key_width := 42.0 if prompt.length() > 2 else 26.0
	keycap(x+7,y+8,prompt,accent,key_width,21)
	txt(x+key_width+13,y+25,Catalog.UPGRADES[index].to_upper(),bold,18,WHITE,0,w-key_width-20)
	var max_level := Catalog.LEGS_MAX_LEVEL if index == Catalog.ARMORY_LEGS else Catalog.MAX_LEVEL
	var tier_step := minf(13.0,(w-18.0)/max_level)
	for j in max_level:
		slab(x+9+j*tier_step,y+47,tier_step-2,4,MINT if level>j else HAIR)
	var fit := 14 if h >= 90 else 13
	var label: String = Catalog.UPGRADE_EFFECTS[index]
	txt(x+9,y+40,label,mono,fit,accent,0,w-18)
	var bottom := y+h-9
	var level_label := "PALIER %d/%d" % [level,max_level]
	if cost < 0:
		level_label = "MAXIMUM"
	var price := str(cost)
	var price_space := span(bold,18,price)+31.0 if cost > 0 else 0.0
	txt(x+9,bottom,level_label,mono,11,accent,0,w-price_space-9.0)
	if cost > 0:
		txt(x+w-24,bottom+1,price,bold,18,Loot.CHEST_COLOR if ready else FADED,1)
		credits(x+w-13,bottom-5,Loot.CHEST_COLOR if ready else FADED,.64)


func _bonuses(p: Dictionary, x: float, y: float) -> float:
	var active := []
	if _has_gold_weapon(p): active.append(["ARME EN OR",Loot.CHEST_COLOR])
	if p.cosmic: active.append(["SAIGNEMENT COSMIQUE",Loot.RARITIES.cosmic.color])
	if p.double_shot: active.append(["TIR DOUBLE · NIV. %d" % p.get("double_level",1),Loot.RARITIES.legendary.color])
	if p.rear_shot: active.append(["TIR ARRIÈRE · NIV. %d" % p.get("rear_level",1),MINT])
	if p.get("fast_revive",false): active.append(["RÉA · 5 S",MINT])
	if p.get("regenerating",false): active.append(["RÉGÉNÉRATION · 50 %",MINT])
	var damage := roundi(p.damage_up*Loot.DAMAGE_PER_LEVEL*100)
	if damage > 0: active.append(["DÉGÂTS +%d %%" % damage,Loot.CHEST_COLOR])
	var reload_level: int = p.get("reload_level",0)
	if reload_level > 0: active.append(["RECHARGE −%d %%" % roundi(reload_level*Loot.RELOAD_PER_LEVEL*100),MINT])
	var bonuses := {"shield":p.shield,"fury":p.fury,"freeze":_state.freeze,"cash":p.cash_buff}
	for kind in bonuses:
		var remaining: float = bonuses[kind]
		if remaining <= 0.0:
			continue
		var bonus: Dictionary = Catalog.BONUSES[kind]
		var label: String = "FRÉNÉSIE 360°" if kind == "fury" else bonus.name.to_upper()
		active.append(["%s · %d s" % [label,ceili(remaining)],bonus.color,remaining/bonus.duration])
	var pitch := WEAPON_BOX.x/2
	for i in active.size():
		var left := x+pitch*(i%2)
		var by := y-23.0*(1+floori(i/2.0))
		var badge: Array = active[i]
		cut(Rect2(left,by,pitch-3,20),DARK,5)
		txt(left+6,by+14,badge[0],mono,12,badge[1],0,pitch-15)
		if badge.size() > 2:
			slab(left,by+18,(pitch-3)*clampf(badge[2],0,1),2,badge[1])
	return y-23.0*ceili(active.size()/2.0)


func _has_gold_weapon(p: Dictionary) -> bool:
	return p.get("gold",false) and p.get("weapon_stage",0) == Catalog.FINAL_WEAPON_STAGE


func _context(p: Dictionary) -> void:
	var cx := size.x*0.5
	var by := size.y-PADDING-113.0
	if _near_armory(p):
		by -= 145.0 if weapon_panel_open else 19.0
	if _notice_time > 0.0:
		var w := minf(470,span(body,17,_note)+50)
		cut(Rect2(cx-w/2,by-116,w,34),DARK,6)
		slab(cx-w/2,by-116,3,34,_tint)
		txt(cx,by-93,_note,body,17,_tint,0.5,w-18)
	if p.life == "dead":
		_revive(cx,by,"Retour à la prochaine manche · bonus perdus",0.0,RED)
		return
	if p.life == "down":
		var caption := "À terre  /  %d s pour être secouru" % ceili(p.bleedout)
		if p.reviver:
			caption = "Réanimation en cours  /  %.1f s" % ((1-p.revive)*_revive_time(p.reviver))
		_revive(cx,by,caption,p.revive,MINT if p.reviver else RED)
		return
	if p.get("grabbed_by",0) != 0:
		_revive(cx,by,"Immobilisé par La Longue Raclure",0.0,RED)
		return
	for mate in _state.players.values():
		if mate.life == "down" and p.pos.distance_to(mate.pos) <= Sim.REVIVE_RANGE and sight.visible_at(mate.pos):
			var hold := "Maintenir "+controls.prompt("action")
			var label := "%s  /  %s  ·  %d s" % [hold,mate.name,p.get("revive_seconds",Sim.REVIVE_SECONDS)]
			if mate.reviver:
				label = (hold if mate.reviver == _local_id else "Secours en cours")+"  /  %.1f s" % ((1-mate.revive)*_revive_time(mate.reviver))
			_revive(cx,by,label,mate.revive,MINT)
			return
	if Arena.near_weapon_site(p.pos,_state.opened):
		_weapon_vendor(p,cx,by)
		return
	for item in _state.drops.values():
		if item.kind == "chest" and p.pos.distance_to(item.pos) <= Loot.CHEST_RANGE+1.6 and sight.visible_at(item.pos):
			cut(Rect2(cx-183,by-44,366,44),DARK,8,Loot.CHEST_COLOR)
			var scope := "COLLECTIF" if item.get("scope","personal") == "team" else "PERSONNEL"
			txt(cx,by-15,"COFFRE %s · AU CONTACT" % scope,bold,20,Loot.CHEST_COLOR,0.5)
			return
	for door in Arena.DOORS:
		if door.id in _state.opened:
			continue
		var near: Vector2 = p.pos.clamp(door.rect.position,door.rect.end)
		if p.pos.distance_to(near) <= 2.5:
			var tint := AMBER if p.cash >= door.price else RED
			cut(Rect2(cx-180,by-72,360,68),DARK,7)
			keycap(cx-164,by-62,controls.prompt("action"),WHITE,30)
			txt(cx-130,by-45,"Ouvrir · " + door.name,body,17,WHITE,0,222)
			txt(cx+139,by-45,str(door.price),mono,16,tint,1)
			credits(cx+157,by-51,tint,0.84)
			txt(cx,by-19,door.perk + "  /  Nouveau palier d’arme",body,16,MINT,0.5,334)
			return
	if _state.time < 11.0:
		var hint := "%s   Bouger     •     %s   Viser     •     %s   Tirer     •     %s   Aide" % [controls.prompt("move"),controls.prompt("aim"),controls.prompt("fire"),controls.prompt("pause")]
		var w := span(body,16,hint)+38
		cut(Rect2(cx-w/2,by-40,w,40),DARK,7)
		txt(cx,by-14,hint,body,16,WHITE,0.5)
	elif _state.phase == "break":
		cut(Rect2(cx-210,by-41,420,41),DARK,7)
		txt(cx,by-14,"%s   Ouvrir une porte ou acheter une arme" % controls.prompt("action"),body,16,WHITE,0.5)


func _weapon_vendor(p: Dictionary, cx: float, by: float) -> void:
	var stage: int = p.weapon_stage + 1
	if stage > Catalog.FINAL_WEAPON_STAGE:
		cut(Rect2(cx-174,by-45,348,42),DARK,7,AMBER)
		txt(cx,by-19,"VENTE D’ARMES · DERNIER PALIER ACQUIS",bold,17,AMBER,0.5,326)
		return
	if stage > _state.opened.size():
		cut(Rect2(cx-174,by-45,348,42),DARK,7,AMBER)
		txt(cx,by-19,"Ouvrez une porte pour débloquer le palier %d" % stage,body,17,AMBER,0.5,326)
		return
	var price := Catalog.weapon_cost(stage)
	var tint := AMBER if p.cash >= price else RED
	cut(Rect2(cx-174,by-61,348,58),DARK,7,AMBER)
	keycap(cx-162,by-50,controls.prompt("action"),WHITE,30)
	txt(cx-122,by-35,"Acheter · " + Catalog.weapon_spec(p.cls,stage).weapon,body,17,WHITE,0,211)
	txt(cx-122,by-14,"PALIER %d/%d" % [stage,Catalog.FINAL_WEAPON_STAGE],mono,13,AMBER)
	txt(cx+138,by-35,str(price),mono,16,tint,1)
	credits(cx+152,by-40,tint,.82)


func _revive_time(reviver: int) -> float:
	var player: Dictionary = _state.players.get(reviver,{})
	return player.get("revive_seconds",Sim.REVIVE_SECONDS)


func _revive(cx: float, by: float, caption: String, amount: float, color: Color) -> void:
	cut(Rect2(cx-190,by-53,380,53),DARK,8)
	txt(cx,by-26,caption,body,18,color,0.5,356)
	slab(cx-175,by-16,350,5,HAIR)
	slab(cx-175,by-16,350*amount,5,color)


func _aim(p: Dictionary, unit: Dictionary, over_upgrade: bool = false) -> void:
	var c := pad_reticle if controls.gamepad else get_local_mouse_position()
	if not Rect2(Vector2.ZERO,size).has_point(c):
		return
	if over_upgrade:
		draw_circle(c,4.0,INK,true,-1,true)
		draw_circle(c,2.4,WHITE,true,-1,true)
		return
	var tint := AMBER if p.reload > 0 else WHITE
	for axis in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		draw_line(c+axis*4,c+axis*15,INK,4,true)
		draw_line(c+axis*5,c+axis*14,tint,2,true)
	draw_circle(c,2,INK,true,-1,true)
	draw_circle(c,1.3,WHITE,true,-1,true)
	if p.reload > 0:
		draw_arc(c,19,-PI/2,-PI/2+TAU*_reload_fraction(p,unit),40,AMBER,2.5,true)
	if _hit_time > 0.0 or _kill_time > 0.0:
		var lethal := _kill_time > 0.0
		var pulse := _kill_time/KILL_FLASH_SECONDS if lethal else _hit_time/HIT_FLASH_SECONDS
		var inside := 6.0+(1.0-pulse)*3.0
		var outside := inside+4.0+pulse*(5.0 if lethal else 2.0)
		var color := Color(RED if lethal else AMBER,minf(1.0,pulse*2.7))
		for diagonal in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			draw_line(c+diagonal*inside,c+diagonal*outside,color,2.5 if lethal else 1.8,true)


func _combo() -> void:
	var intensity := clampf((_combo_count-2)/4.0,0.0,1.0)
	var alpha := minf(1.0,_combo_time*5.0)
	var pop := _kill_time/KILL_FLASH_SECONDS
	var count := "99+" if _combo_count == 100 else str(_combo_count)
	var label := "SÉRIE ×"+count
	var font_size := roundi(19+6.0*intensity+3.0*pop)
	var width := span(bold,font_size,label)+34.0
	var box := Rect2((size.x-width)*.5,PADDING+98.0,width,34.0)
	var tint := Color(MINT.lerp(AMBER,intensity),alpha)
	cut(box,Color(DARK,alpha*.91),6)
	txt(size.x*.5,box.position.y+25.0,label,bold,font_size,tint,.5)
	slab(box.position.x+7.0,box.end.y-3.0,(width-14.0)*_combo_time/COMBO_SECONDS,2.0+intensity,tint)
