extends Control
## Deployment bay, filmed in an isolated 3D viewport. The same rigid plates form
## the in-game helmet. Each hinge rotates about its actual mounting point.
signal finished
signal started
const Shapes = preload("res://art/shapes.gd")
const Soldier = preload("res://art/soldier.gd")
const Helmet = preload("res://art/helmet.gd")
const Face = preload("res://art/intro_face.gd")
const FLARE = preload("res://art/visor_flare.gdshader")
const LENS = preload("res://art/intro_lens.gdshader")
const DISPLAY_FONT = preload("res://ui/fonts/Anton-Regular.ttf")
const MONO_FONT = preload("res://ui/fonts/IBMPlexMono-Medium.ttf")
const DURATION := 3.34
const BOOT_COLOR := Color(.025, .055, .075, 1)
const ACCENT := Color("58e5d7")
const Y = Vector3.UP
const X = Vector3.RIGHT
const Z = Vector3.BACK
var stage := Node3D.new()
var pilot := Node3D.new()
var neck := Node3D.new()
var camera := Camera3D.new()
var hinges := {}
var face := MeshInstance3D.new()
var eye_material: ShaderMaterial
var flare_material := ShaderMaterial.new()
var spill := OmniLight3D.new()
var elapsed := 0.0
var done := false
var warming := true
var first_frame := true
var frame := SubViewportContainer.new()
var matte := ColorRect.new()
var lens := ColorRect.new()
var coating := ShaderMaterial.new()
var skip_label := Label.new()

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.stretch = true
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.handle_input_locally = false
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	if adapter.contains("llvmpipe") or adapter.contains("swiftshader"):
		frame.stretch_shrink = 2
	else:
		viewport.msaa_3d = Viewport.MSAA_2X
	frame.add_child(viewport)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.add_child(stage)
	_build_bay()
	_build_pilot()
	_build_lights()
	stage.add_child(camera)
	camera.fov = 30
	camera.near = .035
	camera.far = 12
	camera.current = true
	coating.shader = LENS
	lens.material = coating
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lens)
	lens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	skip_label.text = "ÉCHAP  /  PASSER"
	skip_label.add_theme_font_override("font",MONO_FONT)
	skip_label.add_theme_font_size_override("font_size",13)
	skip_label.add_theme_color_override("font_color",Color("bed1d7"))
	skip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	skip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(skip_label)
	skip_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	skip_label.offset_left = -192
	skip_label.offset_right = -31
	skip_label.offset_top = -45
	skip_label.offset_bottom = -18
	matte.color = BOOT_COLOR
	matte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(matte)
	matte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_animate(0)
	if DisplayServer.get_name() == "headless":
		_begin.call_deferred()
	else:
		_warm_up()

func _warm_up():
	# Compile both closed and open helmet passes behind the startup matte.
	_animate(1.4)
	await RenderingServer.frame_post_draw
	if done:
		return
	_animate(0.0)
	await RenderingServer.frame_post_draw
	_begin()

func _begin():
	if done:
		return
	warming = false

func _build_pilot():
	stage.add_child(pilot)
	var torso := MeshInstance3D.new()
	torso.mesh = Soldier.torso(0,ACCENT,true,false)
	pilot.add_child(torso)
	pilot.add_child(neck)
	neck.position = Vector3(0,1.477,.043)
	face.mesh = Face.build()
	neck.add_child(face)
	for part in Helmet.PARTS:
		var m := Shapes.new()
		Helmet.draw(m,part,0,ACCENT)
		var holder := Node3D.new()
		neck.add_child(holder)
		var panel := MeshInstance3D.new()
		panel.mesh = Helmet.finish(m)
		var pivot := Vector3.ZERO
		match part:
			"crown": pivot = Vector3(0,.35,-.19)
			"jaw": pivot = Vector3(0,.065,-.052)
			"left": pivot = Vector3(-.25,.25,-.018)
			"right": pivot = Vector3(.25,.25,-.018)
			"optics":
				eye_material = Helmet.alloy.duplicate()
				panel.material_override = eye_material
		holder.position = pivot
		panel.position = -pivot
		holder.add_child(panel)
		hinges[part] = holder
	# A broad three-piece gorget frames the face at the lower edge of the shot.
	var collar := Shapes.new()
	for i in [-1,1]:
		var s := float(i)
		Helmet.plate(collar,[Vector2(.137,1.46),Vector2(.247,1.55),Vector2(.447,1.483),Vector2(.395,1.396),Vector2(.26,1.351)],.27,.20,Helmet.GRAPHITE,s,.09)
		Helmet.plate(collar,[Vector2(.248,1.509),Vector2(.375,1.477),Vector2(.342,1.451),Vector2(.239,1.474)],.278,.20,Helmet.STEEL,s)
		for j in 3:
			collar.box(Vector3(s*(.29+j*.025),1.43+j*.007,.23),Vector3(.013,.029,.009),Color("c4ba9e"),0,Basis(Z,-s*.44))
		Helmet.plate(collar,[Vector2(.289,1.479),Vector2(.41,1.517),Vector2(.538,1.459),Vector2(.559,1.389),Vector2(.515,1.349),Vector2(.376,1.398)],.259,.095,Helmet.STEEL,s,.063)
		Helmet.plate(collar,[Vector2(.308,1.467),Vector2(.414,1.494),Vector2(.526,1.452),Vector2(.522,1.428),Vector2(.408,1.461),Vector2(.337,1.444)],.267,.095,Helmet.PAINT,s,.01)
		for j in 2:
			var screw := Vector3((.393+.118*j)*s,1.421-.03*j,.268-(.393+.118*j)*.095)
			collar.tube(screw,screw+Z*.005,.0085,Helmet.GASKET,8)
			collar.box(screw+Z*.006,Vector3(.009,.002,.003),Helmet.EDGE)
	collar.place(pilot)
	var quad := QuadMesh.new()
	quad.size = Vector2(2.50,.36)
	flare_material.shader = FLARE
	quad.material = flare_material
	var flare := MeshInstance3D.new()
	flare.mesh = quad
	flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flare.position = Vector3(0,.301,.411)
	neck.add_child(flare)

func _build_lights():
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("101b24")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a6c2d0")
	env.ambient_light_energy = .26
	env.fog_enabled = true
	env.fog_density = .095
	env.fog_light_color = Color("101e29")
	env.fog_light_energy = .65
	var world := WorldEnvironment.new()
	world.environment = env
	stage.add_child(world)
	var key := DirectionalLight3D.new()
	key.light_color = Color("ffe4bf")
	key.light_energy = .77
	key.shadow_enabled = true
	key.shadow_bias = .018
	key.directional_shadow_max_distance = 7.0
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.rotation_degrees = Vector3(-31,32,0)
	stage.add_child(key)
	_point(Vector3(-.84,2.4,.51),Color("9ee8ff"),1.12,2.4)
	_point(Vector3(.83,2.14,-.27),Color("ffb57d"),1.7,2.1)
	_point(Vector3(-.58,2.20,-.26),Color("73eadc"),1.32,2.3)
	spill.light_color = Color("49d8ff")
	spill.omni_range = 1.7
	spill.position = Vector3(.0,1.81,.68)
	stage.add_child(spill)

func _point(at: Vector3, color: Color, energy: float, reach: float):
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	stage.add_child(light)

func _wall_type(words: String, at: Vector3, height: int, color: Color, typeface: Font):
	var text := Label3D.new()
	text.text = words
	text.font = typeface
	text.font_size = height
	text.pixel_size = .0025
	text.outline_size = 0
	text.modulate = color
	text.position = at
	stage.add_child(text)

func _build_bay():
	var bay := Shapes.new()
	var dark := Color("152631")
	var paint := Color("30414a")
	var edge := Color("55636b")
	var yellow := Color("be8451")
	var tube := Color("98eeed00")
	bay.box(Vector3(0,1.65,-2.62),Vector3(10,4,.34),dark)
	for j in range(-4,5):
		var x := j*.63
		bay.box(Vector3(x,1.71,-2.38),Vector3(.615,2.78,.094),paint,.039,Basis.IDENTITY,.025)
		for row in 7:
			bay.box(Vector3(x, .41+row*.43,-2.32),Vector3(.55,.012,.012),dark)
	for i in [-1,1]:
		var s := float(i)
		# Tapered ribs, with an inset gasket and strip lamp.
		var foot := Vector3(s*.97,1.05,-1.47)
		var elbow := Vector3(s*.97,2.07,-1.47)
		var top := Vector3(s*.62,2.62,-1.47)
		bay.beam(foot,elbow,.177,.252,dark,.026)
		bay.beam(elbow,top,.177,.252,dark,.026)
		bay.beam(elbow+Z*.126,top+Z*.126,.059,.02,edge,.006)
		bay.beam(foot+Z*.139,elbow+Z*.139,.041,.018,Color("3ca5a900"),.006)
		for j in 3:
			var start := elbow.lerp(top,.09+j*.28)+Z*.145
			var end := elbow.lerp(top,.30+j*.28)+Z*.145
			bay.beam(start,end,.028,.015,tube)
		bay.box(Vector3(1.47*s,1.71,-2.03),Vector3(.75,1.32,.19),dark,.045)
		bay.box(Vector3(1.47*s,1.72,-1.922),Vector3(.64,1.19,.032),paint,.023)
		for j in 8:
			bay.box(Vector3(1.465*s,2.12+j*.027,-1.894),Vector3(.44,.008,.02),edge)
			bay.box(Vector3((1.28+j*.048)*s,1.22,-1.892),Vector3(.02,.068,.015),yellow,0,Basis(Z,-.46*s))
		bay.tube(Vector3(1.94*s,.72,-2.05),Vector3(1.94*s,2.82,-2.05),.068,edge,10)
		for j in 5:
			bay.tube(Vector3(1.94*s,.9+j*.44,-2.05),Vector3(1.94*s,.94+j*.44,-2.05),.083,dark,10)
		for j in 2:
			var at := Vector3((1.35+j*.21)*s,1.44,-1.884)
			bay.box(at,Vector3(.124,.016,.009),Color("ed9b5200"))
		Shapes.glow(stage,elbow+Z*.162,Vector2(.35,1.58),Color("38b8ba65"),true)
	_wall_type("17",Vector3(1.47,1.81,-1.889),138,Color("728986"),DISPLAY_FONT)
	_wall_type("SAS",Vector3(-1.47,1.83,-1.889),66,Color("748986"),DISPLAY_FONT)
	_wall_type("BASTION",Vector3(-1.47,1.65,-1.889),24,Color("768a8b"),MONO_FONT)
	bay.place(stage)

func _animate(t: float):
	var jaw := 1.0-smoothstep(.13,.62,t)
	var crown := 1.0-smoothstep(.34,.88,t)
	var left := 1.0-smoothstep(.46,.93,t)
	var right := 1.0-smoothstep(.50,.97,t)
	hinges.jaw.rotation.x = jaw*1.04
	hinges.jaw.position.y = .065-.102*jaw
	hinges.crown.rotation.x = -.99*crown
	hinges.left.rotation.y = -1.32*left
	hinges.right.rotation.y = 1.32*right
	var ignite := smoothstep(.96,1.13,t)
	var pulse := smoothstep(1.13,1.46,t)*(1.0-smoothstep(1.65,2.42,t))
	hinges.optics.visible = ignite>.001
	eye_material.set_shader_parameter("ignition",ignite*(1.0+.95*pulse))
	flare_material.set_shader_parameter("power",.044*ignite+.64*pulse)
	spill.light_energy = .08*ignite+1.02*pulse
	face.visible = t < 1.06
	neck.rotation.x = .085*(1-smoothstep(.23,1.38,t))-.025*smoothstep(1.71,2.8,t)
	neck.rotation.y = -.062*(1-smoothstep(.15,1.21,t))+.026*smoothstep(2.0,3.2,t)
	pilot.position.y = .006*sin(t*2.35)
	var dolly := smoothstep(.64,DURATION,t)
	camera.position = Vector3(.033*(1.0-dolly),1.751+.028*dolly,2.02+.36*dolly)
	camera.look_at(Vector3(0,1.781-.046*dolly,.065))

func _process(delta: float):
	if done or warming:
		return
	if first_frame:
		first_frame = false
		started.emit()
		return
	elapsed = minf(DURATION,elapsed+delta)
	_animate(elapsed)
	matte.color.a = 1.0-smoothstep(0.0,.38,elapsed)
	var fade := 1.0-smoothstep(DURATION-.40,DURATION,elapsed)
	frame.modulate.a = fade
	coating.set_shader_parameter("opacity",fade)
	skip_label.modulate.a = fade
	if elapsed >= DURATION:
		skip()

func _input(event: InputEvent):
	if done:
		return
	var key := event as InputEventKey
	var mouse := event as InputEventMouseButton
	if (key and key.pressed and not key.echo and key.keycode in [KEY_ESCAPE,KEY_ENTER,KEY_SPACE]) or (mouse and mouse.pressed and mouse.button_index==MOUSE_BUTTON_LEFT):
		get_viewport().set_input_as_handled()
		skip()

func skip():
	if done:
		return
	done = true
	hide()
	finished.emit()
	queue_free()
