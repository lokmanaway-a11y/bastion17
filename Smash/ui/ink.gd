extends Control
## Palette, formes et typographie communes aux écrans et à la visée.

const WHITE := Color("f5f4e9")
const INK := Color("07131b")
const DARK := Color("07121ae8")
const PANEL := Color("12252eee")
const FADED := Color("a6c1ca")
const HAIR := Color("a3c4cf59")
const MINT := Color("64f1cb")
const AMBER := Color("ff9c4a")
const RED := Color("ff6860")
const SHADE := Color("00060ab0")

var display: Font
var bold: Font
var body: Font
var mono: Font


static func font_file(label: String) -> Font:
	var path := "res://ui/fonts/%s.ttf" % label
	# Les exports utilisent la ressource importée. Le second chemin prend en
	# charge un démarrage depuis un projet source encore sans cache .godot.
	if ResourceLoader.exists(path) and FileAccess.file_exists(path + ".import"):
		var asset := load(path) as Font
		if asset:
			return asset
	var raw := FontFile.new()
	if FileAccess.file_exists(path) and raw.load_dynamic_font(path) == OK:
		return raw
	return ThemeDB.fallback_font


func _ready() -> void:
	display = font_file("Anton-Regular")
	bold = font_file("BarlowCondensed-Bold")
	body = font_file("Barlow-SemiBold")
	mono = font_file("IBMPlexMono-Medium")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func span(f: Font, pts: int, value: String) -> float:
	return f.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, pts).x


func txt(x: float, y: float, value: String, f: Font, pts: int, color: Color = WHITE, align: float = 0.0, limit: float = INF, shadow: bool = false) -> float:
	var w := span(f, pts, value)
	while w > limit and pts > 10:
		pts -= 1
		w = span(f, pts, value)
	var at := Vector2(roundf(x - align * minf(w, limit)), roundf(y))
	var max_width := limit + 1 if w > limit else -1.0
	if shadow:
		draw_string_outline(f, at, value, HORIZONTAL_ALIGNMENT_LEFT, max_width, pts, 4, SHADE)
	draw_string(f, at, value, HORIZONTAL_ALIGNMENT_LEFT, max_width, pts, color)
	return w


func slab(x: float, y: float, w: float, h: float, color: Color) -> void:
	if w > 0 and h > 0:
		draw_rect(Rect2(x, y, w, h), color)


func cut(r: Rect2, color: Color, notch: float = 8.0, edge: Color = Color.TRANSPARENT) -> void:
	var a := r.position
	var b := r.end
	var points := PackedVector2Array([a, Vector2(b.x,a.y), b - Vector2(0,notch), b - Vector2(notch,0), Vector2(a.x,b.y)])
	draw_colored_polygon(points, color)
	if edge.a > 0:
		points.append(a)
		draw_polyline(points, edge, 1.0, true)


func line(ax: float, ay: float, bx: float, by: float, color: Color, weight: float = 1.0) -> void:
	draw_line(Vector2(ax,ay), Vector2(bx,by), color, weight, true)


func gradient(r: Rect2, start: Color, end: Color, vertical: bool = false) -> void:
	var corners := PackedVector2Array([r.position, Vector2(r.end.x,r.position.y), r.end, Vector2(r.position.x,r.end.y)])
	var colors := PackedColorArray([start, start, end, end]) if vertical else PackedColorArray([start, end, end, start])
	draw_polygon(corners, colors)


func stripes(x: float, y: float, count: int, color: Color, h: float = 12.0, spacing: float = 7.0) -> void:
	for i in count:
		line(x + i * spacing, y + h, x + h * 0.45 + i * spacing, y, color, spacing * 0.52)


func arrow(x: float, y: float, color: Color, direction: float = 1.0, h: float = 7.0, thickness: float = 2.5) -> void:
	draw_polyline(PackedVector2Array([Vector2(x,y-h), Vector2(x+direction*h*0.8,y), Vector2(x,y+h)]), color, thickness, true)


func keycap(x: float, y: float, name_key: String, color: Color = WHITE, w: float = 24, h: float = 22) -> void:
	var r := Rect2(x,y,w,h)
	draw_rect(r, Color("101f29dd"))
	draw_rect(r, Color(color,0.65), false, 1.0)
	slab(x,y+h-2,w,2,Color(color,0.35))
	txt(r.get_center().x, r.get_center().y+4, name_key, mono, 13, color, 0.5,w-4)


func cross(x: float, y: float, color: Color, radius: float = 7.0) -> void:
	slab(x - radius, y - radius*0.32, radius*2, radius*0.64, color)
	slab(x - radius*0.32, y - radius, radius*0.64, radius*2, color)


func chevrons(x: float, y: float, color: Color, s: float = 1.0) -> void:
	for i in 2:
		var j := y + i * s * 6
		draw_polyline(PackedVector2Array([Vector2(x-8*s,j+4*s),Vector2(x,j),Vector2(x+8*s,j+4*s)]),color,3*s,true)


func person(x: float, y: float, color: Color, s: float = 1.0) -> void:
	draw_circle(Vector2(x,y-5*s),4.5*s,color,true,-1,true)
	draw_colored_polygon(PackedVector2Array([Vector2(x-8*s,y+8*s),Vector2(x-8*s,y+4*s),Vector2(x-4*s,y+1*s),Vector2(x+4*s,y+1*s),Vector2(x+8*s,y+4*s),Vector2(x+8*s,y+8*s)]),color)


func credits(x: float, y: float, color: Color = AMBER, s: float = 1.0) -> void:
	var c := Vector2(x,y)
	draw_circle(c,9*s,color,false,2*s,true)
	draw_arc(c,4.7*s,PI*0.22,PI*1.78,24,color,2*s,true)
	line(x-1*s,y,x+6*s,y,color,1.8*s)


func skull(x: float, y: float, color: Color, s: float = 1.0) -> void:
	draw_circle(Vector2(x,y-1*s),8.0*s,color,true,-1,true)
	slab(x-5*s,y+2*s,10*s,6*s,color)
	for sign_x in [-s,s]:
		var xx: float = x + sign_x*3.4
		line(xx-sign_x*1.6,y+1*s,xx+sign_x*1.7,y-s,INK,3*s)
		slab(x+sign_x*1.6-s*0.45,y+s*5,s*0.9,s*3,INK)


## Silhouettes des six armes, profil latéral dans un cadre 100 × 44.
func firearm(index: int, center: Vector2, width: float, color: Color, holes: Color, stage := 4) -> void:
	var scale_factor := width/100.0
	draw_set_transform(center - Vector2(50,22)*scale_factor, 0, Vector2.ONE*scale_factor)
	if stage < 4:
		_progression_firearm(index,stage,color,holes)
		draw_set_transform(Vector2.ZERO)
		return
	match index:
		0: # M4A1
			slab(9,14,24,7,color)
			piece([0,13,16,13,16,22,6,30,0,30],color)
			piece([29,12,56,12,56,22,51,26,34,26,29,22],color)
			piece([33,25,40,25,36,37,29,37],color)
			piece([45,25,55,22,61,36,51,39],color)
			slab(56,13,20,7,color)
			slab(75,15,24,4,color)
			slab(95,14,5,6,color)
			slab(76,8,3,9,color)
			slab(34,5,16,6,color)
			slab(36,8,9,5,color)
			slab(40,26,5,4,color)
		1: # AK-47
			piece([0,13,17,13,24,16,26,23,20,23,5,32,0,32],color)
			piece([24,12,49,12,57,16,57,24,24,24],color)
			piece([30,23,37,23,32,36,25,36],color)
			piece([43,24,53,24,56,30,63,36,58,43,50,37,46,32],color)
			slab(35,25,11,3,color)
			slab(54,13,20,10,color)
			slab(74,16,26,4,color)
			slab(68,10,14,4,color)
			slab(80,10,4,8,color)
			piece([88,17,92,7,95,7,95,17],color)
		2: # SPAS-12
			piece([0,18,23,18,26,23,9,29,4,33,0,33],color)
			piece([20,13,50,13,50,24,30,24,21,21],color)
			slab(47,13,53,4,color)
			slab(51,17,42,5,color)
			slab(56,19,25,7,color)
			slab(92,9,4,5,color)
			piece([24,20,31,20,31,25,27,34,20,34],color)
			slab(30,25,10,3,color)
			for i in 4:
				slab(60+5*i,20,2,6,holes)
		3: # MP5
			slab(7,15,29,5,color)
			slab(7,12,6,17,color)
			piece([33,12,64,12,67,24,39,24,34,21],color)
			piece([39,22,47,22,42,37,35,37],color)
			piece([54,22,62,22,64,30,69,39,62,41,57,31],color)
			slab(45,25,11,3,color)
			piece([63,13,76,13,84,20,82,24,65,24],color)
			slab(78,14,16,4,color)
			slab(81,8,4,9,color)
			slab(37,8,6,7,color)
		4: # M82
			piece([0,15,14,15,22,17,26,22,14,23,7,29,0,29],color)
			slab(19,14,49,9,color)
			slab(66,16,32,4,color)
			slab(93,14,7,8,color)
			slab(29,5,24,4,color)
			slab(26,3,6,8,color)
			slab(49,2,10,10,color)
			slab(35,9,5,6,color)
			slab(44,9,5,6,color)
			slab(41,23,11,11,color)
			piece([26,23,32,23,27,32,21,32],color)
			line(63,22,72,37,color,3)
			line(63,22,56,37,color,3)
		5: # M249
			piece([0,14,17,14,24,19,20,24,8,25,3,31,0,31],color)
			slab(22,12,45,13,color)
			slab(33,8,17,5,color)
			slab(40,25,19,14,color)
			slab(65,13,13,8,color)
			slab(77,15,23,4,color)
			slab(94,13,5,8,color)
			slab(77,10,4,6,color)
			piece([26,23,33,23,28,34,21,34],color)
			for i in 4:
				slab(51+4*i,15,2,4,holes)
			line(73,21,82,34,color,3)
	draw_set_transform(Vector2.ZERO)


func _progression_firearm(index: int, stage: int, color: Color, holes: Color) -> void:
	if stage == 0:
		var revolver := index == 2
		var muzzle := 78 if index in [2,4] else 71
		piece([22,12,muzzle,12,muzzle,21,49,21,44,27,40,38,27,38,31,23,22,22],color)
		slab(28,9,5,4,color)
		slab(muzzle-6,9,4,4,color)
		slab(47,24,12,3,color)
		slab(56,20,3,5,color)
		if revolver:
			slab(41,12,15,12,color)
			slab(44,14,9,2,holes)
		else:
			slab(27,15,12,2,holes)
		return

	if index == 2 or (index == 4 and stage == 1):
		piece([1,18,24,18,32,14,51,14,52,22,32,24,24,24,7,33,1,32],color)
		slab(50,14,38 if index == 2 and stage == 2 else 48,4,color)
		slab(50,19,33,4,color)
		if index == 2 and stage == 1:
			slab(59,19,19,8,color)
			for i in 3:
				slab(62+i*5,21,2,4,holes)
		else:
			slab(53,19,28,5,color)
		slab(34,24,8,3,color)
		slab(82 if index == 2 and stage == 2 else 92,11,3,4,color)
		return

	var barrel := 81 if stage == 1 else (90 if stage == 2 else 98)
	var bullpup := (index == 5 and stage in [1,2]) or (index == 0 and stage in [2,3])
	var boxy := index == 3
	slab(65,14,barrel-65,4,color)
	slab(barrel-5,13,5,6,color)
	if bullpup:
		piece([4,13,59,13,73,16,70,23,57,23,49,34,41,34,43,24,26,28,6,29,4,25],color)
		slab(23,23,9,11,color)
		if index == 0 and stage == 3:
			slab(21,5,35,3,color)
			slab(21,7,4,7,color)
			slab(51,7,4,7,color)
		else:
			slab(34,19,13,5,holes)
		return
	if boxy and stage == 1:
		slab(27,12,37,11,color)
	else:
		piece([3,14,32,14,32,21,19,23,6,29,3,29],color)
		slab(30,12,39,11,color)
		slab(53,8,10,5,color)
	piece([35,21,45,21,42,37,34,37],color)
	if boxy:
		slab(42,22,7,15,color)
	elif index == 4:
		slab(31,5,24,4,color)
		slab(37,8,11,5,color)
		slab(49,22,11,9,color)
	else:
		piece([48,22,58,22,59,30,65,35,59,41,52,34],color)
	if index == 5 and stage == 3:
		line(77,18,70,34,color,2)
		line(77,18,83,34,color,2)


func piece(coords: Array, color: Color) -> void:
	var path := PackedVector2Array()
	for i in range(0,coords.size(),2):
		path.append(Vector2(coords[i],coords[i+1]))
	draw_colored_polygon(path,color)
