extends "res://ui/ink.gd"
## World-anchored labels and transient effects, below the fixed interface.
const Sight = preload("res://art/sight.gd")
const Catalog = preload("res://game/catalog.gd")
const Arena = preload("res://game/arena.gd")
const Loot = preload("res://game/loot.gd")
var sight
var camera:Camera3D
var heroes:Dictionary
var mobs:Dictionary
var state := {}
var owner_id := 0
var sparks := []
var shots := []
var labels := []
var shock := []
var smoke := []
var tendrils := []
var swipes := []
const HEAVIES := ["raclure", "wendigo", "symbiote"]

func _ready():
	super._ready()
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func clear_all():
	state = {}
	sparks.clear()
	shots.clear()
	labels.clear()
	shock.clear()
	smoke.clear()
	tendrils.clear()
	swipes.clear()

func _at(p:Vector2,h:float) -> Vector2:
	return camera.unproject_position(Vector3(p.x,Arena.ground_height(p)+h,p.y))

func update_markers(snapshot:Dictionary,id:int,dt:float):
	state = snapshot
	owner_id = id
	for collection in [shots,sparks,labels,shock,smoke,tendrils,swipes]:
		for j in range(collection.size()-1,-1,-1):
			var item:Dictionary = collection[j]
			item.age += dt
			if item.age > item.life:
				collection.remove_at(j)
	queue_redraw()

func _burst(p:Vector2,amount:int,col:Color,force:float,blood := false):
	for j in amount:
		if sparks.size() > 350:
			break
		sparks.append({"pos":p,"age":0.0,"life":randf_range(.15,.487),
			"vel":Vector2.from_angle(randf()*TAU)*randf_range(.46,force),
			"z":randf_range(-.34,2.88),"color":col,"size":randf_range(1.45,3.54),"blood":blood})

func fx(events:Array):
	for e in events:
		if e.has("pos") and not sight.visible_at(e.pos, Sight.WENDIGO_VISIBLE_RANGE if e.type == "wendigo_dash" else 0.0):
			continue
		match e.type:
			"loot":
				var light: Color = Loot.RARITIES[e.rarity].color
				_burst(e.pos,28,light,4.0)
				shock.append({"pos":e.pos,"age":0.0,"life":.55,"color":light,"radius":2.25})
			"elite_shot":
				if mobs.has(e.id):
					mobs[e.id].kick = 1.0
				if not e.ends.is_empty():
					shots.append({"pos":e.pos,"ends":e.ends,"age":0.0,"life":.17,"dir":e.pos.direction_to(e.ends[0]),"color":RED})
			"shot":
				if not heroes.has(e.id):
					continue
				var actor = heroes[e.id]
				var forward := Vector2(sin(actor.rotation.y),cos(actor.rotation.y))
				var start:Vector2 = actor.muzzle_position()
				actor.kick = 1.0
				var hue := Color("ff6747") if e.get("cosmic",false) else Color("ffc44c")
				var front := []
				var rear := []
				for point in e.ends:
					if (point-e.pos).dot(forward) >= 0:
						front.append(point)
					else:
						rear.append(point)
				shots.append({"pos":start,"ends":front,"age":0.0,"life":.092,"dir":forward,"color":hue})
				if not rear.is_empty():
					shots.append({"pos":e.pos-forward*.45,"ends":rear,"age":0.0,"life":.092,"dir":-forward,"color":hue})
				if e.get("fury",false):
					shots.append({"pos":e.pos,"ends":e.get("radial_ends",[]),"age":0.0,"life":.13,
						"dir":Vector2.ZERO,"color":Color("e9a1f2"),"radial":true})
			"hit":
				var bleeding: bool = e.get("bleeding",false)
				_burst(e.pos,5 if bleeding else 9,Color("ba2854") if bleeding else Color("ed4e54"),3.65,true)
				if not bleeding:
					_burst(e.pos,3,Color("ffc08b"),2.6)
				labels.append({"pos":e.pos,"age":0.0,"life":.49 if bleeding else .57,"value":str(e.damage),
					"color":Color("fb7390") if bleeding else (WHITE if e.damage<98 else AMBER),"drift":randf_range(-17,17)})
			"knife":
				swipes.append({"pos":e.pos,"direction":e.direction,"age":0.0,"life":.23,"bowie":e.bowie})
			"kill":
				_burst(e.pos,26 if e.kind in HEAVIES else 13,Color("ba3550"),5.85,true)
			"raclure_grab":
				shock.append({"pos":e.pos,"age":0.0,"life":.64,"color":Color("f56665"),"radius":4.6})
			"raclure_arm_break":
				_burst(e.pos, 22, Color("ba3550"), 4.8, true)
				_burst(e.pos, 9, Color("ae6b63"), 3.7)
			"wendigo_dash":
				_burst(e.pos, 23, Color("a2b9c9"), 7.0)
			"smash":
				_burst(e.pos,16,Color("ff7043"),9.0)
				shock.append({"pos":e.pos,"age":0.0,"life":.37,"color":RED,"radius":e.get("radius",4.0)})
			"explosion":
				_burst(e.pos,37,Color("ff9351"),11.5)
				_burst(e.pos,20,Color("ffe2a1"),9.6)
				shock.append({"pos":e.pos,"age":0.0,"life":.68,"color":Color("ffca75"),"radius":e.radius})
				for j in 17:
					var direction := Vector2.from_angle(TAU*j/17.0)
					smoke.append({"pos":e.pos,"velocity":direction*randf_range(.92,3.58),"age":0.0,
						"life":randf_range(.37,.95),"size":randf_range(.19,.62),"heat":j%3!=0})
			"decoy_start", "decoy_end":
				shock.append({"pos":e.pos,"age":0.0,"life":.46,"color":Color("7bffe0"),"radius":2.22})
				_burst(e.pos,8,Color("6febcc"),2.0)
			"throw":
				if e.get("target",e.pos)!=e.pos:
					var tint := Color("8df2d5") if e.kind=="decoy" else Color("faca8c")
					shock.append({"pos":e.target,"age":0.0,"life":.34,"color":tint,"radius":.49})
			"absorb":
				_burst(e.pos,21,Color("ea5977"),4.3,true)
				if mobs.has(e.id):
					tendrils.append({"pos":e.pos,"id":e.id,"age":0.0,"life":.42})
			"pickup","revive","upgrade":
				if heroes.has(e.id):
					var c:Color = Catalog.BONUSES[e.kind].color if e.type=="pickup" else MINT
					var p:Vector2 = heroes[e.id].root_pos
					_burst(p,9,c,2.19)
					shock.append({"pos":p,"age":0.0,"life":.359,"color":c,"radius":1.92})

func _draw():
	if state.is_empty():
		return
	var screen := get_viewport_rect().size
	var ppm := screen.y/camera.size
	for info in state.get("throwables",{}).values():
		if not sight.visible_at(info.pos):
			continue
		if info.kind=="grenade" and info.flight>0.0:
			_grenade_trace(info,ppm)
		elif info.get("armed",false) and info.kind=="decoy":
			_decoy(info)
	for id in mobs:
		if not state.enemies.has(id) or not mobs[id].visible:
			continue
		var data:Dictionary = state.enemies[id]
		var at:Vector2 = mobs[id].root_pos
		if data.kind=="symbiote" and data.get("infested_radius",0.0)>0.0:
			_infestation(data)
		if data.kind == "elite" and data.windup > 0:
			var start := _at(at,1.35)
			var end := _at(at + data.aim*data.fire_reach,1.35)
			draw_line(start,end,Color("ff3d4244"),7.0,true)
			draw_line(start,end,Color("ffa7a2"),1.4,true)
			draw_circle(end,6,RED,false,2,true)
		elif data.kind == "wendigo" and (data.windup > 0.0 or data.get("dash_time", 0.0) > 0.0):
			var direction: Vector2 = data.aim
			var side := Vector2(-direction.y, direction.x) * 1.45
			var destination: Vector2 = data.windup_target
			for edge in [-1, 1]:
				draw_dashed_line(_at(at + side*edge, .11), _at(destination + side*edge, .11), Color("ff987e"), 2.4, 9.0, true, true)
			_ring(at, 1.45, Color("ff7a66"), 2.5)
			if data.get("dash_time", 0.0) > 0.0:
				for streak in range(-1, 2):
					var offset := side * float(streak) * .55
					draw_line(_at(at + offset, .61), _at(at + offset - direction * (2.7 + .25*streak), .38), Color("e8eefa66"), 3.0, true)
		elif data.windup > 0.0:
			var progress := 1.0-float(data.windup)/1.2
			var point: Vector2 = at
			var reach: float = 4.0+data.get("absorbed",0)*.30
			draw_set_transform(_at(point,.085),0,Vector2(1,.836))
			draw_circle(Vector2.ZERO,reach*ppm,Color("ff231729"))
			draw_set_transform(Vector2.ZERO)
			_ring(point,reach,Color("ff6759"),2.4)
			_ring(point,reach*clampf(progress,.025,1.0),Color("ff5f4599"),4.3)
		if data.kind == "raclure" and data.get("capture_target", 0) in heroes:
			var rig = mobs[id].bestiary
			var arm: int = data.capture_arm
			if arm >= 0 and rig.arm_hit_from.is_finite() and rig.arm_hit_to.is_finite():
				var from := camera.unproject_position(rig.arm_hit_from)
				var to := camera.unproject_position(rig.arm_hit_to)
				var direction := from.direction_to(to)
				var meter := from.lerp(to, .54) + direction.orthogonal() * 7.0
				var half := direction * minf(21.0, from.distance_to(to) * .24)
				var health: float = float(data.arm_hp[arm]) / data.arm_max_hp[arm]
				draw_line(meter - half, meter + half, INK, 5.0, true)
				draw_line(meter - half, (meter - half).lerp(meter + half, health), RED, 2.7, true)
		if data.hp<data.max_hp and data.kind not in HEAVIES:
			var p := _at(at,1.67 if data.kind=="dog" else 2.45)
			slab(p.x-13,p.y-2,26,4,INK)
			slab(p.x-12,p.y-1,24.0*data.hp/data.max_hp,2,RED)
		if state.freeze>0:
			var p := _at(at,1.348)
			draw_circle(p,ppm*.55,Color("69e7ff36"))
	for d in Arena.DOORS:
		if d.id in state.opened:
			continue
		var at:Vector2 = d.rect.get_center()
		var near: Vector2 = sight.eye.clamp(d.rect.position,d.rect.end)
		if not sight.visible_at(near.move_toward(sight.eye,0.04)):
			continue
		var p := _at(at,2.43)
		if p.x< -16 or p.x>screen.x+16 or p.y<12 or p.y>screen.y-48:
			continue
		p.x = clampf(p.x,56,screen.x-56)
		cut(Rect2(p.x-47,p.y-24,94,44),DARK,5)
		slab(p.x-47,p.y-24,3,44,AMBER)
		txt(p.x,p.y-6,Arena.ROOMS[d.id].short,bold,16,WHITE,.5,86)
		credits(p.x-19,p.y+8,AMBER,.72)
		txt(p.x+5,p.y+13,str(d.price),mono,14,AMBER,.5)
	for b in state.drops.values():
		if b.get("owner",0) not in [0,owner_id] or not sight.visible_at(b.pos):
			continue
		if b.kind == "chest":
			_glitter(b)
			continue
		var p := _at(b.pos,1.89+sin(state.time*4.6)*.103)
		var data:Dictionary = Catalog.BONUSES[b.kind]
		var label:String = data.name.to_upper()
		var width := span(bold,15,label)+16
		cut(Rect2(p.x-width*.5,p.y-16,width,21),DARK,4)
		txt(p.x,p.y,label,bold,15,data.color,.5)
	for id in heroes:
		if not state.players.has(id) or not heroes[id].visible:
			continue
		var data:Dictionary = state.players[id]
		var at:Vector2 = heroes[id].root_pos
		var col:Color = Catalog.CLASSES[data.cls].color
		var dead:bool = data.hp<=0
		if data.shield>0 and not dead:
			draw_circle(_at(at,1.1),ppm*1.04,Color("6de8ff32"))
			draw_circle(_at(at,1.1),ppm*1.04,Color("86faffb8"),false,1.69,true)
		var p := _at(at,2.62 if not dead else 1.81)
		if id!=owner_id or dead:
			var label:String = data.name
			if dead:
				label = "+  "+label+"  %d s" % ceili(data.bleedout)
				col = RED
			txt(p.x,p.y-7,label,body,15,col,.5,119,true)
			slab(p.x-22,p.y-2,44,5,INK)
			var progress:float = data.revive if dead else float(data.hp)/data.get("max_hp",Catalog.CLASSES[data.cls].hp)
			slab(p.x-21,p.y-1,42*progress,3,WHITE if dead else col)
	_draw_fx(ppm)

func _glitter(b: Dictionary) -> void:
	var center := _at(b.pos,1.25)
	var team: bool = b.get("scope","personal") == "team"
	var accent := Color("8efadf") if team else Loot.CHEST_COLOR
	for i in 12:
		var t := fposmod(state.time*(0.6+i%3*.15)+i*.517,1.0)
		var a: float = i*2.399+state.time*.25
		var loc := center + Vector2(cos(a)*31,sin(a)*18+18-60*t)
		var k := sin(PI*t)
		var s := (2.1 + (i%4)*1.45)*k*k
		draw_line(loc-Vector2.UP*s,loc+Vector2.UP*s,Color(accent.lightened(.38),k),1.7,true)
		draw_line(loc-Vector2.RIGHT*s*.7,loc+Vector2.RIGHT*s*.7,Color(accent,k),1.6,true)
	var at := center + Vector2(0,-38)
	var label := "ÉQUIPE" if team else "PERSONNEL"
	if b.get("expedition",false):
		label = "EXPÉDITION  /  "+label
	if b.ttl<180.0:
		label += "  /  %02d s" % ceili(b.ttl)
	var w := span(mono,13,label)+14
	cut(Rect2(at.x-w*.5,at.y-15,w,21),DARK,5)
	txt(at.x,at.y,label,mono,13,accent,.5)

func _ring(pos: Vector2, radius: float, tint: Color, width: float):
	var points := PackedVector2Array()
	for j in 45:
		points.append(_at(pos+Vector2.from_angle(TAU*j/44.0)*radius,.091))
	draw_polyline(points,tint,width,true)

func _decoy(info: Dictionary):
	var pos: Vector2 = info.pos
	for j in 3:
		var pulse := fposmod(state.time*1.76+j/3.0,1.0)
		_ring(pos,.32+3.45*pulse,Color(Color("6cf4d6"),(1.0-pulse)*.55),2.5-pulse)
	var at := _at(pos,1.72)
	var text := "GROS BÉBÉ  %02d s" % ceili(info.ttl)
	txt(at.x,at.y-6.0,text,mono,12,Color("9affea"),.5,145,true)

func _grenade_trace(info: Dictionary, ppm: float):
	var progress: float = 1.0-info.flight/info.flight_duration
	var origin: Vector2 = info.origin
	var target: Vector2 = info.target
	for i in range(1,6):
		var phase := progress-i*.051
		if phase <= 0.0:
			break
		var pos := origin.lerp(target,phase)
		if not sight.visible_at(pos):
			break
		var height := .22+sin(PI*phase)*1.44+(1.0-phase)*1.02
		draw_circle(_at(pos,height),maxf(1.0,ppm*(.052-i*.006)),
			Color("ffc168",.68-i*.104),true,-1.0,true)

func _knife_swipes():
	for slash in swipes:
		if not sight.visible_at(slash.pos):
			continue
		var age: float = slash.age/slash.life
		var aim: Vector2 = slash.direction
		var center: Vector2 = slash.pos
		var tint := Color("ffe6af") if slash.bowie else Color("c2f4ff")
		var head := lerpf(-1.04,1.04,smoothstep(0.0,.76,age))
		var tail := maxf(-1.04,head-.99)
		var arc := PackedVector2Array()
		for i in 12:
			var angle := lerpf(tail,head,i/11.0)
			var loc := center+aim.rotated(angle)*(1.56 if slash.bowie else 1.43)
			if not sight.visible_at(loc):
				break
			arc.append(_at(loc,1.27-angle*.17))
		if arc.size()>1:
			draw_polyline(arc,Color(tint,(1.0-age)*.53),7.0 if slash.bowie else 5.0,true)
			draw_polyline(arc,Color(WHITE,1.0-age),2.1,true)
		var axis := aim.rotated(head)
		var base := center+axis*.78
		var tip := center+axis*(1.46 if slash.bowie else 1.31)
		if age<.90 and sight.visible_at(tip):
			var at := _at(base,1.22)
			var end := _at(tip,1.30-head*.17)
			var edge := (end-at).normalized().orthogonal()
			draw_line(_at(center+axis*.56,1.20),at,Color("283542"),3.5,true)
			draw_colored_polygon(PackedVector2Array([at-edge*2.7,end,at+edge*2.7]),tint)

func _infestation(data: Dictionary):
	var origin: Vector2 = data.infested_pos
	var radius: float = data.infested_radius
	if not sight.visible_at(origin):
		return
	for j in 48:
		var a := origin+Vector2.from_angle(TAU*j/48.0)*radius
		var b := origin+Vector2.from_angle(TAU*(j+1)/48.0)*radius
		if Arena.room_at(a) == data.infested_room and Arena.room_at(b) == data.infested_room and sight.visible_at(a) and sight.visible_at(b):
			draw_line(_at(a,.084),_at(b,.084),Color("eb4e9489"),2.6,true)
	for k in 13:
		var phi := TAU*k/13.0
		var points := PackedVector2Array()
		for i in 7:
			var offset := Vector2.from_angle(phi+sin(i*1.31+k)*.15)*(radius*i/6.0)
			var world: Vector2 = origin+offset
			if Arena.room_at(world) != data.infested_room or not sight.visible_at(world):
				break
			points.append(_at(world,.078))
		if points.size()>1:
			draw_polyline(points,Color("bf3a7370"),2.6+.75*sin(k+state.time*3.7),true)

func _draw_fx(ppm:float):
	_knife_swipes()
	for s in shots:
		if not sight.visible_at(s.pos): continue
		var ratio:float = s.age/s.life
		var start := _at(s.pos,1.35)
		var warm: Color = s.color
		var axis := Vector2(s.dir.x,s.dir.y*.836).normalized()
		var normal := axis.orthogonal()
		for end in s.ends:
			var target := _at(end,1.35)
			var head := start.lerp(target,.57+.43*minf(1,ratio*3.0))
			var tail := start.lerp(target,maxf(0,ratio*1.14-.21))
			if head.distance_squared_to(tail) < .01:
				continue
			draw_line(tail,head,Color(warm,.63*(1-ratio)),1.28,true)
			var tip := Color("fbd6ff") if s.get("radial",false) else Color("ffebac")
			draw_line(tail.lerp(head,.66),head,Color(tip,1-ratio),2.02,true)
		var flash := pow(1-ratio,2)*ppm*.488
		# Subpixel diamonds can collapse into a line during triangulation.
		if flash < .6 or axis.is_zero_approx():
			continue
		# Triangulate in local coordinates to keep precision even off-screen.
		draw_set_transform(start)
		draw_circle(Vector2.ZERO,flash*.65,Color("ffb43344"))
		draw_colored_polygon(PackedVector2Array([-axis*flash*.16,normal*flash*.37,
			axis*flash*1.45,-normal*flash*.39]),warm)
		draw_circle(Vector2.ZERO,flash*.265,Color("ffffdf"))
		draw_set_transform(Vector2.ZERO)
	for s in sparks:
		var p := _at(s.pos+s.vel*s.age,maxf(.065,1.13+s.z*s.age-10.0*s.age*s.age))
		var a:float = 1-s.age/s.life
		if s.blood:
			draw_circle(p,maxf(.6,s.size*a),Color(s.color,a*.9),true,-1.0,true)
		else:
			draw_line(p,p+s.vel*a,Color(s.color,a),s.size,true)
	for cloud in smoke:
		var a: float = cloud.age/cloud.life
		var p := _at(cloud.pos+cloud.velocity*cloud.age,.22+a*1.37)
		var tint := Color("ff925c").lerp(Color("282c37"),clampf(a*1.66,0.0,1.0)) if cloud.heat else Color("3e3640")
		draw_circle(p,ppm*cloud.size*(.26+a),Color(tint,(1.0-a)*.53),true,-1.0,true)
	for feed in tendrils:
		if not mobs.has(feed.id):
			continue
		var from := _at(feed.pos,.91)
		var to := _at(mobs[feed.id].root_pos,2.05)
		var ratio: float = feed.age/feed.life
		var points := PackedVector2Array()
		for j in 10:
			var a := lerpf(ratio,1.0,j/9.0)
			points.append(from.lerp(to,a)+Vector2.UP*sin(a*PI)*sin(a*14.0+state.time*20.0)*18.0)
		draw_polyline(points,Color("ea538d",1.0-ratio),maxf(1.0,7.0*(1.0-ratio)),true)
	for s in labels:
		if not sight.visible_at(s.pos): continue
		var a:float = s.age/s.life
		var p := _at(s.pos,2.635+a*1.088)
		txt(p.x+a*s.drift,p.y-2.0,s.value,mono,15,Color(s.color,1-a*a),.5,85,true)
	for s in shock:
		var a:float = s.age/s.life
		_ring(s.pos,s.radius*(1-(1-a)*(1-a)),Color(s.color,1-a),4.0)
