extends RefCounted
## Short-lived, world-anchored presentation. These records never feed aim or simulation.

const Arena = preload("res://game/arena.gd")
const Catalog = preload("res://game/catalog.gd")
const Ink = preload("res://ui/ink.gd")
const Sight = preload("res://art/sight.gd")
const Actor = preload("res://art/actor.gd")
const SHOT_LIMIT := 36
const IMPACT_LIMIT := 44
const CUE_LIMIT := 12
const CHAIN_SECONDS := 1.15
const BLOOD := Color("ca4f69")
const CONTACT := Color("ffd1a0")
const NEUTRALIZED := Color("ffd78f")
const HEAVIES := ["boss", "raclure", "wendigo", "symbiote", "elite"]
const TRAIN_CUES := {
	"train_charged": ["TRAIN CHARGÉ", Ink.AMBER, 2.45],
	"train_gate_open": ["SAS OUVERT", Ink.MINT, 2.65],
	"train_departure": ["EXTRACTION RÉUSSIE", Ink.MINT, 2.75],
}

var _shots: Array[Dictionary] = []
var _impacts: Array[Dictionary] = []
var _cues: Array[Dictionary] = []
var _chain := 0
var _chain_left := 0.0
var _chain_cue := {}
var _canvas: Ink
var _camera: Camera3D
var _sight: Sight


func clear() -> void:
	_shots.clear()
	_impacts.clear()
	_cues.clear()
	_chain = 0
	_chain_left = 0.0
	_chain_cue = {}


func advance(dt: float) -> void:
	_chain_left = maxf(0.0, _chain_left - dt)
	for collection in [_shots, _impacts, _cues]:
		for i in range(collection.size() - 1, -1, -1):
			var item: Dictionary = collection[i]
			item.age += dt
			if item.age >= item.life:
				collection.remove_at(i)
	if not _chain_cue.is_empty():
		_chain_cue.age += dt
		if _chain_cue.age >= _chain_cue.life:
			_chain_cue = {}


func collect(events: Array, sight: Sight, owner: int, heroes: Dictionary, mobs: Dictionary) -> void:
	var kills := 0
	var chain_at := Vector2.INF
	for e: Dictionary in events:
		var own: bool = e.get("id", 0) == owner
		var pos: Vector2 = e.get("pos", Vector2.INF)
		var visible := pos.is_finite() and sight.visible_at(pos)
		match e.type:
			"shot", "elite_shot":
				if visible:
					var actors := heroes if e.type == "shot" else mobs
					_shot(e, actors.get(e.id), sight, own)
			"hit":
				if visible:
					_hit(e, own)
			"kill":
				if visible:
					_impact(pos, BLOOD, .36 if e.kind in HEAVIES else .30, 2.0 if e.kind in HEAVIES else 1.0, -1, own)
					if own:
						chain_at = pos
				if own:
					kills += 1
			"raclure_grab", "raclure_release", "down", "revive", "pickup", "upgrade":
				var actor: Actor = heroes.get(e.get("target", e.id))
				if actor != null and actor.visible:
					_player_cue(e, actor.root_pos, own or e.get("target", 0) == owner)
			"raclure_arm_break":
				if visible:
					_impact(pos, NEUTRALIZED, .48, 1.8, -1, true)
					_cue(pos, NEUTRALIZED, "BRAS BRISÉ", .92, 1.65, 1.7)
			"train_charged", "train_gate_open", "train_departure":
				var style: Array = TRAIN_CUES[e.type]
				if visible:
					_cue(pos, style[1], style[0], style[2], 2.75, 4.2)
				else:
					var local: Actor = heroes.get(owner)
					if local != null and local.visible:
						_cue(local.root_pos, style[1], style[0], style[2], 2.75, 0.0)
	if kills > 0:
		_chain = mini(99, kills + (_chain if _chain_left > 0.0 else 0))
		_chain_left = CHAIN_SECONDS
		if _chain >= 3:
			var local: Actor = heroes.get(owner)
			if not chain_at.is_finite() and local != null and local.visible:
				chain_at = local.root_pos
			if chain_at.is_finite():
				_chain_cue = _effect(chain_at, NEUTRALIZED, .90, 2.85, 0.0, "SÉRIE ×%d" % _chain)


func _effect(pos: Vector2, tint: Color, life: float, lift: float, reach: float, caption: String) -> Dictionary:
	return {"pos": pos, "tint": tint, "age": 0.0, "life": life, "lift": lift, "reach": reach, "caption": caption}


func _push(collection: Array[Dictionary], item: Dictionary, capacity: int) -> void:
	if collection.size() >= capacity:
		collection.pop_front()
	collection.append(item)


func _shot(event: Dictionary, actor: Actor, sight: Sight, own: bool) -> void:
	if actor == null or event.ends.is_empty():
		return
	var elite: bool = event.type == "elite_shot"
	var pos: Vector2 = event.pos
	var start := actor.muzzle_position() if not elite else pos
	var forward := Vector2(sin(actor.rotation.y), cos(actor.rotation.y)) if not elite else pos.direction_to(event.ends.front())
	var tint := Ink.RED if elite else Color("ff885c") if event.get("cosmic", false) else Color("ffc667")
	var stage: int = event.get("weapon_stage", 0)
	var heavy := not elite and stage >= 2 and actor.cls in [2, 4]
	actor.kick = 1.0 if heavy or elite else .80 if stage > 0 else .58
	var traces: Array[Dictionary] = []
	var ends: Array = event.ends
	# Sample the volley evenly so large shotgun bursts preserve the visible spread.
	var limit := 12 if own else 6
	var count := mini(ends.size(), limit)
	for i in count:
		var end: Vector2 = ends[roundi(float(i) * (ends.size() - 1) / maxi(1, count - 1))]
		var origin := start if (end - pos).dot(forward) >= 0.0 else pos - forward * .45
		_trace(traces, sight, origin, end, false)
	var radial: Array = event.get("radial_ends", [])
	for end: Vector2 in radial:
		_trace(traces, sight, pos, end, true)
	_push(_shots, {"pos": pos, "start": start, "forward": forward, "tint": tint, "traces": traces,
		"age": 0.0, "life": .15 if heavy else .115, "scale": (1.0 if heavy else .65) * (1.0 if own or elite else .70)}, SHOT_LIMIT)


func _trace(traces: Array[Dictionary], sight: Sight, start: Vector2, end: Vector2, radial: bool) -> void:
	# Visibility can change along a line from a squad member. Stop at the first shadow.
	var last := start
	for i in range(1, 7):
		var sample := start.lerp(end, i / 6.0)
		if not sight.visible_at(sample):
			var low := last
			var high := sample
			for step in 4:
				var middle := low.lerp(high, .5)
				if sight.visible_at(middle):
					low = middle
				else:
					high = middle
			last = low
			break
		last = sample
	if start.distance_squared_to(last) > .015:
		traces.append({"start": start, "end": last, "radial": radial})


func _hit(event: Dictionary, own: bool) -> void:
	var amount: int = event.damage
	var bleeding: bool = event.get("bleeding", false)
	if amount <= 0 or (bleeding and not own):
		return
	var pos: Vector2 = event.pos
	if own:
		# Group simultaneous bonus damage without duplicating text over the target.
		for i in range(_impacts.size() - 1, -1, -1):
			var recent := _impacts[i]
			if recent.age > .025:
				break
			if recent.value > 0 and recent.pos == pos:
				recent.value += amount
				return
	_impact(pos, BLOOD if bleeding else CONTACT, .46 if own else .17, .65 if bleeding else 1.0, amount if own else 0, own)


func _impact(pos: Vector2, tint: Color, life: float, size: float, value: int, own: bool) -> void:
	var effect := _effect(pos, tint, life, 1.22, size, "")
	effect.value = value
	effect.own = own
	_push(_impacts, effect, IMPACT_LIMIT)


func _cue(pos: Vector2, tint: Color, caption: String, life: float, lift: float, reach: float) -> void:
	_push(_cues, _effect(pos, tint, life, lift, reach, caption), CUE_LIMIT)


func _player_cue(event: Dictionary, pos: Vector2, own: bool) -> void:
	match event.type:
		"raclure_grab":
			_cue(pos, Ink.RED, "SAISI" if own else "ALLIÉ SAISI", 1.15, 2.45, 1.45)
		"raclure_release":
			_cue(pos, Ink.MINT, "LIBÉRÉ" if own else "", .90, 2.10, 1.15)
		"down":
			_cue(pos, Ink.RED, "À TERRE", 1.20, .80, 1.65)
		"revive":
			_cue(pos, Ink.MINT, "RELEVÉ", .82, 2.15, 1.35)
		"upgrade":
			_cue(pos, Ink.MINT, "", .55, 2.10, 1.25)
		"pickup":
			var bonus: Dictionary = Catalog.BONUSES.get(event.kind, {})
			if not bonus.is_empty():
				_cue(pos, bonus.color, bonus.name.to_upper() if own else "", .72, 2.45, 1.25)


func draw(canvas: Ink, camera: Camera3D, sight: Sight) -> void:
	_canvas = canvas
	_camera = camera
	_sight = sight
	for effect in _shots:
		if sight.visible_at(effect.pos):
			_draw_shot(effect)
	for effect in _impacts:
		if sight.visible_at(effect.pos):
			_draw_impact(effect)
	for effect in _cues:
		if sight.visible_at(effect.pos):
			_draw_cue(effect)
	if not _chain_cue.is_empty() and sight.visible_at(_chain_cue.pos):
		_draw_cue(_chain_cue)
	# The canvas owns this module. Release the drawing context to avoid a cycle.
	_canvas = null
	_camera = null
	_sight = null


func _at(pos: Vector2, lift: float) -> Vector2:
	return _camera.unproject_position(Vector3(pos.x, Arena.ground_height(pos) + lift, pos.y))


func _draw_shot(shot: Dictionary) -> void:
	var age: float = shot.age / shot.life
	var tint: Color = shot.tint
	for beam: Dictionary in shot.traces:
		var head: Vector2 = beam.start.lerp(beam.end, lerpf(.76, 1.0, minf(age * 5.0, 1.0)))
		if not _sight.visible_at(head):
			continue
		var tail: Vector2 = beam.start.lerp(head, smoothstep(.08, 1.0, age) * .81)
		var alpha := (1.0 - age) * (.36 if beam.radial else .78)
		var tone := Color("e9a1f2") if beam.radial else tint
		var a := _at(tail, 1.35)
		var b := _at(head, 1.35)
		_canvas.draw_line(a, b, Color(tone, alpha * .31), 2.4 + shot.scale, true)
		_canvas.draw_line(a.lerp(b, .43), b, Color(tone.lightened(.38), alpha), 1.15, true)
	var intensity := 1.0 - smoothstep(.0, .66, age)
	if intensity <= 0.0 or not _sight.visible_at(shot.start):
		return
	var muzzle := _at(shot.start, 1.35)
	var axis := muzzle.direction_to(_at(shot.start + shot.forward, 1.35))
	var spread := (10.0 + intensity * 9.0) * float(shot.scale)
	_canvas.draw_line(muzzle - axis * spread * .12, muzzle + axis * spread, Color(tint, intensity * .83), 2.1, true)
	for turn in [-.48, .48]:
		var ray := axis.rotated(turn)
		_canvas.draw_line(muzzle + ray * 2.0, muzzle + ray * spread * .65, Color(tint, intensity * .58), 1.5, true)


func _draw_impact(effect: Dictionary) -> void:
	var age: float = effect.age / effect.life
	var color: Color = effect.tint
	var center := _at(effect.pos, effect.lift)
	var contact := 1.0 - smoothstep(0.0, .49, age)
	if contact > 0.0:
		var strong: bool = effect.value < 0
		var radius: float = lerpf(3.0, 14.0 if strong else 9.0, 1.0 - contact) * effect.reach
		var tint := Color(color, contact * (1.0 if effect.own else .54))
		for i in (6 if strong else 4):
			var dir := Vector2.from_angle(PI * .25 + i * (TAU / (6.0 if strong else 4.0)))
			_canvas.draw_line(center + dir * radius, center + dir * (radius + 4.25 + 2.5 * contact), tint, 2.0 if strong else 1.6, true)
		if strong:
			_canvas.draw_arc(center, radius, -.25, PI * 1.27, 16, Color(color, contact * .55), 1.55, true)
	if effect.value > 0:
		var label := _at(effect.pos, 2.10 + age * .75)
		var alpha := 1.0 - smoothstep(.36, 1.0, age)
		var pts := 17 if effect.value >= 98 else 14
		_canvas.txt(label.x + 12.0, label.y, str(effect.value), _canvas.mono, pts,
			Color(color.lightened(.27), alpha), 0.0, 68.0, true)


func _draw_cue(effect: Dictionary) -> void:
	var age: float = effect.age / effect.life
	var color: Color = effect.tint
	if effect.reach > 0.0 and age < .5:
		var ring := _at(effect.pos, .10)
		var radius := _canvas.get_viewport_rect().size.y / _camera.size * float(effect.reach)
		radius *= lerpf(.34, 1.0, smoothstep(.0, .5, age))
		var tint := Color(color, .88 * (1.0 - 2.0 * age))
		_canvas.draw_set_transform(ring, 0.0, Vector2(1.0, .836))
		for i in 4:
			var start := i * PI * .5 + .18
			_canvas.draw_arc(Vector2.ZERO, radius, start, start + .84, 9, tint, 2.1, true)
		_canvas.draw_set_transform(Vector2.ZERO)
	if effect.caption.is_empty():
		return
	var anchor := _at(effect.pos, effect.lift + .48 * smoothstep(.0, .52, age))
	var alpha := 1.0 - smoothstep(.54, 1.0, age)
	var caption: String = effect.caption
	var width := _canvas.span(_canvas.bold, 18, caption) + 22.0
	var rect := Rect2(anchor.x - width * .5, anchor.y - 19.0, width, 25.0)
	_canvas.cut(rect, Color(Ink.DARK, .84 * alpha), 5.0)
	_canvas.slab(rect.position.x, rect.position.y, 3.0, rect.size.y, Color(color, alpha))
	_canvas.txt(anchor.x, anchor.y, caption, _canvas.bold, 18, Color(color, alpha), .5)
