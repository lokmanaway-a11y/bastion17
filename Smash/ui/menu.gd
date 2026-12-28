extends "res://ui/ink.gd"

const Catalog = preload("res://game/catalog.gd")
const Controls = preload("res://ui/controls.gd")
const PROFILE := "user://profile.cfg"
signal command(what: String, data: Dictionary)

var selected := 0
var skin := 0
var muted := false
var best := 0
var new_record := false
var mode := ""
var overlay := ""
var message := ""
var message_time := 0.0
var roster := {}
var local_id := 1
var address := ""
var is_network := false
var results := {}
var nickname: LineEdit
var remote: LineEdit
var controls := Controls.new()
var _targets := {}
var _active := ""
var _pressed := ""
var _focus := ""
var _keyboard_focus := false
var _pad_field := ""
var _pad_text := ""
var _pad_caps := false
var _elapsed := 0.0
var _select_time := 0.0
var _skins := {}


func _ready() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_STOP
	nickname = _field("Pseudo", 14)
	_load_profile()
	nickname.alignment = HORIZONTAL_ALIGNMENT_CENTER
	nickname.text_submitted.connect(func(_value): nickname.release_focus())
	nickname.focus_entered.connect(func(): nickname.select_all.call_deferred())
	nickname.focus_exited.connect(_save_profile)
	remote = _field("IP ou https://…#code", 192)
	remote.text_submitted.connect(func(_value): _act("join"))
	_update_fields()
	resized.connect(_update_fields)
	mouse_exited.connect(func(): _active = "")


func _load_profile() -> void:
	var file := ConfigFile.new()
	file.load(PROFILE)
	nickname.text = str(file.get_value("player", "name", "Soldat %02d" % randi_range(10,99)))
	best = maxi(0, int(str(file.get_value("player","best",0))))
	var saved_class := int(str(file.get_value("player","class",0)))
	if saved_class in Catalog.SELECTABLE_CLASSES:
		selected = saved_class
	var saved_skins = file.get_value("player","skins",{})
	if saved_skins is Dictionary:
		for cls in Catalog.SELECTABLE_CLASSES:
			_skins[cls] = Catalog.skin_id(cls,int(str(saved_skins.get(cls,0))))
	skin = _skins.get(selected,0)
	muted = file.get_value("audio","muted",false) == true
	controls.deadzone = clampf(float(file.get_value("input","deadzone",Controls.DEFAULT_DEADZONE)),Controls.MIN_DEADZONE,Controls.MAX_DEADZONE)
	AudioServer.set_bus_mute(0,muted)


func bind_controls(scheme: Controls) -> void:
	scheme.deadzone = controls.deadzone
	controls = scheme


func _save_profile() -> void:
	var file := ConfigFile.new()
	var who := nickname.text.strip_edges()
	file.set_value("player","name",who if who else "Soldat")
	file.set_value("player","best",best)
	file.set_value("player","class",selected)
	file.set_value("player","skins",_skins)
	file.set_value("audio","muted",muted)
	file.set_value("input","deadzone",controls.deadzone)
	if file.save(PROFILE) != OK:
		push_warning("Impossible d’enregistrer le profil local.")


func record_completed(count: int) -> void:
	if count > best:
		best = count
		new_record = true
		_save_profile()


func _field(hint: String, chars: int) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = hint
	field.max_length = chars
	field.add_theme_font_override("font",body)
	field.add_theme_font_size_override("font_size",17)
	field.add_theme_color_override("font_color",WHITE)
	field.add_theme_color_override("font_placeholder_color",FADED)
	field.add_theme_color_override("caret_color",MINT)
	field.add_theme_color_override("selection_color",Color("206a68"))
	for kind in ["focus","normal","read_only"]:
		field.add_theme_stylebox_override(kind,StyleBoxEmpty.new())
	field.context_menu_enabled = false
	add_child(field)
	return field


func _update_fields() -> void:
	var c := size*0.5
	nickname.visible = mode == "menu" and overlay == ""
	nickname.position = Vector2(size.x-234,28)
	nickname.size = Vector2(151,38)
	remote.visible = overlay == "ip"
	remote.position = c + Vector2(-186,-38)
	remote.size = Vector2(374,40)


func switch(screen: String) -> void:
	if mode != screen or overlay != "":
		_focus = ""
		_keyboard_focus = false
	mode = screen
	overlay = ""
	visible = screen != ""
	_pressed = ""
	_targets.clear()
	_active = ""
	_update_fields()
	queue_redraw()


func show_menu(note: String) -> void:
	message = note
	message_time = 9.0 if note else 0.0
	switch("menu")


func show_connecting(ip: String) -> void:
	address = ip
	switch("connecting")


func show_lobby(team: Dictionary, me: int, ip: String) -> void:
	address = ip
	message_time = 0.0
	roster = team
	local_id = me
	if me in team:
		selected = team[me].cls
		skin = team[me].get("skin",0)
	switch("lobby")


func show_end(state: Dictionary, me: int, online: bool) -> void:
	results = state
	local_id = me
	is_network = online
	switch("over")


func handle_back() -> bool:
	if not visible:
		return false
	if overlay != "":
		if overlay == "keyboard":
			_close_pad_keyboard(false)
			return true
		_overlay("")
		return true
	if nickname.has_focus():
		nickname.release_focus()
		return true
	return false


func _overlay(value: String, preferred := "") -> void:
	overlay = value
	_focus = preferred
	_pressed = ""
	_targets.clear()
	_active = ""
	_update_fields()
	if value == "ip" and not controls.gamepad:
		remote.grab_focus()
		remote.select_all()
	queue_redraw()


func _which(pos: Vector2) -> String:
	for id in _targets:
		if _targets[id].has_point(pos):
			return id
	return ""


func _process(dt: float) -> void:
	if not visible:
		return
	_elapsed += dt
	_select_time = maxf(0, _select_time - dt)
	message_time = maxf(0, message_time - dt)
	if controls.gamepad or _keyboard_focus:
		if _focus not in _targets and not _targets.is_empty():
			_focus = _default_focus()
		_active = _focus
	else:
		_active = _which(get_local_mouse_position())
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _active else Control.CURSOR_ARROW
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_keyboard_focus = false
		var action := _which(event.position)
		if event.pressed:
			_pressed = action
			if nickname.has_focus():
				nickname.release_focus()
		else:
			if action == _pressed and action != "":
				_act(action)
			_pressed = ""
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_ESCAPE and handle_back():
		get_viewport().set_input_as_handled()
		return
	if nickname.has_focus() or remote.has_focus():
		return
	if event.keycode == KEY_TAB:
		_tab_focus(-1 if event.shift_pressed else 1)
		get_viewport().set_input_as_handled()
		return
	if _keyboard_focus or mode in ["pause","over","connecting"] or overlay != "":
		var axes := {KEY_UP:Vector2.UP,KEY_RIGHT:Vector2.RIGHT,KEY_DOWN:Vector2.DOWN,KEY_LEFT:Vector2.LEFT}
		if event.keycode in axes:
			_keyboard_focus = true
			navigate(axes[event.keycode])
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
			_keyboard_focus = true
			_confirm_focus()
			get_viewport().set_input_as_handled()
		return
	if mode in ["menu","lobby"]:
		if event.keycode == KEY_LEFT or event.keycode == KEY_RIGHT:
			_act("prev" if event.keycode == KEY_LEFT else "next")
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ENTER and mode == "menu":
			_act("solo")
			get_viewport().set_input_as_handled()


func _default_focus() -> String:
	var preferred := {"menu":"solo","lobby":"start","pause":"resume","over":"restart","connecting":"cancel"}.get(mode,"") as String
	if overlay != "":
		preferred = {"ip":"address","guide":"back","settings":"deadzone","keyboard":"key_00"}.get(overlay,"") as String
	if preferred in _targets:
		return preferred
	if mode == "lobby" and "pick%d"%selected in _targets:
		return "pick%d"%selected
	return "" if _targets.is_empty() else str(_targets.keys()[0])


func _tab_focus(step: int) -> void:
	var ids := _targets.keys()
	if ids.is_empty():
		return
	var index := ids.find(_focus)
	_keyboard_focus = true
	_focus = ids[posmod(index+step,ids.size())] if index >= 0 else _default_focus()
	_active = _focus
	queue_redraw()


func navigate(direction: Vector2) -> void:
	if direction == Vector2.ZERO or _targets.is_empty():
		return
	_release_fields()
	if _focus not in _targets:
		_focus = _default_focus()
	if _focus == "deadzone" and direction.x != 0:
		_adjust_deadzone(direction.x*0.02)
		return
	var best := INF
	var next := _focus
	var origin: Vector2 = _targets[_focus].get_center()
	for id in _targets:
		if id == _focus:
			continue
		var delta: Vector2 = _targets[id].get_center()-origin
		var along := delta.dot(direction)
		var across := absf(delta.cross(direction))
		if along <= 5.0 or across > along*2.7:
			continue
		var score := along + across*4.0
		if score < best:
			best = score
			next = id
	_focus = next
	_active = _focus
	queue_redraw()


func pad_button(button: int) -> void:
	var direction := Controls.PURCHASE_BUTTONS.find(button)
	if direction >= 0:
		navigate(Controls.PAD_DIRECTIONS[direction])
		return
	_release_fields()
	match button:
		JOY_BUTTON_A:
			_confirm_focus()
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			if mode in ["menu","lobby"] and overlay.is_empty():
				_act("prev" if button == JOY_BUTTON_LEFT_SHOULDER else "next")
		JOY_BUTTON_X, JOY_BUTTON_Y:
			if overlay == "keyboard":
				_act("key_erase" if button == JOY_BUTTON_X else "key_shift")


func _release_fields() -> void:
	if nickname.has_focus():
		nickname.release_focus()
	if remote.has_focus():
		remote.release_focus()


func _confirm_focus() -> void:
	if _focus not in _targets:
		_focus = _default_focus()
	if _focus != "":
		_act(_focus)


func _adjust_deadzone(amount: float) -> void:
	controls.deadzone = snappedf(clampf(controls.deadzone+amount,Controls.MIN_DEADZONE,Controls.MAX_DEADZONE),0.01)
	_save_profile()
	queue_redraw()


func _open_pad_keyboard(field: String) -> void:
	_pad_field = field
	_pad_text = nickname.text if field == "edit" else remote.text
	_pad_caps = false
	_overlay("keyboard")


func _close_pad_keyboard(commit: bool) -> void:
	if commit:
		if _pad_field == "edit":
			nickname.text = _pad_text
			_save_profile()
		else:
			remote.text = _pad_text
	_overlay("" if _pad_field == "edit" else "ip","edit" if _pad_field == "edit" else "join")


func _key_action(action: String) -> void:
	match action:
		"key_done": _close_pad_keyboard(true)
		"key_cancel": _close_pad_keyboard(false)
		"key_erase": _pad_text = _pad_text.left(-1)
		"key_shift": _pad_caps = not _pad_caps
		"key_paste": _add_text(DisplayServer.clipboard_get())
		"key_clear": _pad_text = ""
		"key_space": _add_text(" ")
		_:
			var coordinates := action.trim_prefix("key_")
			if coordinates.length() == 2:
				var keys := _keyboard_rows()
				_add_text(keys[int(coordinates[0])][int(coordinates[1])])


func _add_text(value: String) -> void:
	_pad_text = (_pad_text + value.replace("\n","").replace("\r","")).left(nickname.max_length if _pad_field == "edit" else remote.max_length)


func _keyboard_rows() -> Array[String]:
	if _pad_caps:
		return ["QWERTYUIOP","ASDFGHJKL_","ZXCVBNM-.@","1234567890",":/#?[]%&=+"]
	return ["qwertyuiop","asdfghjkl_","zxcvbnm-.@","1234567890",":/#?[]%&=+"]


func _act(action: String) -> void:
	if action.begins_with("key_"):
		_key_action(action)
		return
	if action.begins_with("pick") or action in ["prev","next"]:
		if action in ["prev","next"]:
			var classes := Catalog.SELECTABLE_CLASSES
			var direction := -1 if action == "prev" else 1
			selected = classes[posmod(classes.find(selected)+direction,classes.size())]
		else:
			selected = int(action.trim_prefix("pick"))
		skin = _skins.get(selected,0)
		_select_time = 0.22
		_send_selection()
		return
	if action.begins_with("skin"):
		skin = Catalog.skin_id(selected,int(action.trim_prefix("skin")))
		_skins[selected] = skin
		_send_selection()
		return
	match action:
		"mute":
			muted = not muted
			_save_profile()
			command.emit("mute",{"muted":muted})
		"copy_tunnel":
			DisplayServer.clipboard_set("cloudflared tunnel --protocol http2 --url http://127.0.0.1:27118")
			message_time = 2.0
		"copy_code":
			DisplayServer.clipboard_set("#" + address.get_slice("#",1))
		"edit":
			if controls.gamepad:
				_open_pad_keyboard("edit")
			else:
				nickname.grab_focus()
				nickname.select_all()
		"address":
			if controls.gamepad:
				_open_pad_keyboard("address")
			else:
				remote.grab_focus()
				remote.select_all()
		"paste_address":
			remote.text = DisplayServer.clipboard_get().strip_edges()
			_focus = "join"
		"ip", "guide", "settings":
			_overlay(action)
		"deadzone_minus": _adjust_deadzone(-0.02)
		"deadzone", "deadzone_plus": _adjust_deadzone(0.02)
		"back":
			_overlay("")
		"solo", "host", "tunnel", "join":
			if action == "join" and remote.text.strip_edges() == "":
				_act("address")
				return
			var who := nickname.text.strip_edges()
			if who.is_empty():
				who = "Soldat"
			_save_profile()
			var data := {"name":who,"cls":selected,"skin":skin}
			if action == "join":
				data["ip"] = remote.text.strip_edges()
			command.emit(action,data)
		_:
			command.emit(action,{})


func _send_selection() -> void:
	_save_profile()
	command.emit("select",{"cls":selected,"skin":skin})


func _draw() -> void:
	_targets.clear()
	if mode in ["menu","lobby"]:
		_deployment()
	elif mode == "connecting":
		_connecting()
	elif mode == "pause":
		_pause()
	elif mode == "over":
		_over()
	if overlay != "":
		_targets.clear()
		match overlay:
			"ip": _join_panel()
			"guide": _guide()
			"settings": _settings()
			"keyboard": _pad_keyboard()
	if controls.gamepad and mode != "":
		_pad_hints()


func _target(id: String, rect: Rect2) -> bool:
	_targets[id] = rect
	return _active == id


func _button(id: String, label: String, rect: Rect2, strong: bool = false, glyph: String = "") -> void:
	var hot := _target(id,rect)
	var fg := INK if strong else (MINT if hot else WHITE)
	var bg := Color("ffac60") if strong else PANEL
	if strong:
		bg = Color("ffc281") if hot else AMBER
	elif hot:
		bg = Color("1a3e44")
	if hot and id == _pressed:
		bg = bg.darkened(0.17)
	cut(rect,bg,9,Color.TRANSPARENT if strong else (MINT if hot else HAIR))
	if hot and (controls.gamepad or _keyboard_focus):
		draw_rect(rect.grow(2.0),MINT,false,2)
	var c := rect.get_center()
	var x := rect.position.x
	if strong:
		stripes(x+15,c.y-8,3,Color(INK,0.65),16,7)
		arrow(rect.end.x - (23 if hot else 27),c.y,fg,1,7,3)
		txt(c.x,c.y+9,label,bold,26,fg,0.5,rect.size.x - 78)
		return
	var dx := 15.0 if glyph else 0.0
	txt(c.x+dx,c.y+7,label,bold,20,fg,0.5,rect.size.x-2*dx-10)
	x = c.x-span(bold,20,label)/2-12
	match glyph:
		"host":
			person(x-7,c.y,fg,0.85)
			cross(x+5,c.y-2,fg,4.5)
		"join":
			line(x-9,c.y,x+3,c.y,fg,2)
			arrow(x-1,c.y,fg,1,5,2)
			line(x-1,c.y-8,x+9,c.y-8,fg,2)
			line(x+9,c.y-8,x+9,c.y+8,fg,2)
			line(x-1,c.y+8,x+9,c.y+8,fg,2)


func _deployment() -> void:
	var x := 58.0 + (size.x-1280)*0.10
	var t := (size.y-720)*0.5
	var w := 438.0
	var right := size.x - 48.0
	var cx := size.x * 0.7
	var end_x := x+w
	# Le jeu reste visible derrière le panneau de déploiement.
	var fade := x+w+(250.0 if mode == "menu" else 86.0)
	gradient(Rect2(0,0,fade,size.y), Color("040e16ff"), Color("040e1600"))
	gradient(Rect2(0,0,fade-140,size.y), Color("051019e0"), Color("05101958"))
	gradient(Rect2(fade-140,0,160,size.y), Color("05101958"), Color("05101900"))
	gradient(Rect2(0,size.y-184,size.x,184), Color("04111a00"), Color("04111ade"), true)
	gradient(Rect2(0,0,size.x,108),Color("04111a8f"),Color("04111a00"),true)
	if mode == "menu":
		_brand(x,t)
		var edit_rect := Rect2(right-219,26,219,42)
		var hot := _target("edit",edit_rect) or nickname.has_focus()
		cut(edit_rect,DARK,8,MINT if hot else HAIR)
		person(right-201,47,MINT,0.88)
		line(right-26,51,right-17,42,MINT if hot else FADED,3)
		line(right-15,41,right-14,40,MINT if hot else FADED,3)
		line(right-28,53,right-27,52,MINT if hot else FADED,2)
		_class_picker(x,t+195,w)
		_button("solo","JOUER EN SOLO",Rect2(x,t+493,w,59),true)
		_button("host","HÔTE IP",Rect2(x,t+563,125,50),false,"host")
		_button("tunnel","HÔTE TUNNEL",Rect2(x+133,t+563,145,50))
		_button("ip","REJOINDRE",Rect2(x+286,t+563,152,50),false,"join")
		var by := size.y-44
		var guide := _target("guide",Rect2(x-8,by-20,157,40))
		var help_color := MINT if guide else FADED
		var q := _target("quit",Rect2(end_x-101,by-20,110,40))
		var exit_color := RED if q else FADED
		var config := _target("settings",Rect2(x+169,by-20,131,40))
		draw_rect(Rect2(x,by-8,24,16),help_color,false,1.5)
		for a in 2:
			for b in 4:
				slab(x+4+b*5,by-5+a*4,2,2,help_color)
		slab(x+6,by+3,12,2,help_color)
		txt(x+35,by+5,"COMMANDES",body,15,help_color)
		txt(x+178,by+5,"RÉGLAGES",body,15,MINT if config else FADED)
		draw_arc(Vector2(end_x-82,by),7,-1.0,PI+1.0,24,exit_color,1.8,true)
		line(end_x-82,by-9,end_x-82,by,exit_color,1.8)
		txt(end_x,by+5,"QUITTER",body,15,exit_color,1.0)
		if message_time > 0 and not overlay:
			_status(message)
	else:
		_lobby(x,t,w)
	_model_selector(size.x*.74 if mode == "lobby" and roster.size() > 1 else cx,size.y*.875)


func _brand(x: float, y: float) -> void:
	# Insigne de la garnison, créneaux et double chevron.
	var y0 := y + 34
	for i in 3:
		slab(x+i*7,y0,5,6,MINT)
	slab(x,y0+5,19,4,MINT)
	draw_polyline(PackedVector2Array([Vector2(x+1.5,y0+8),Vector2(x+1.5,y0+13),Vector2(x+9.5,y0+18),Vector2(x+17.5,y0+13),Vector2(x+17.5,y0+8)]),MINT,3,true)
	txt(x+32,y0+14,"SURVIE ZOMBIE",mono,14,MINT)
	stripes(x+172,y0+3,3,Color(MINT,0.55),11,6)
	txt(x+203,y0+14,"1 À 4 JOUEURS",mono,14,FADED)
	var sx := txt(x-3,y+158,"BASTION",display,106,WHITE)
	txt(x+sx+10,y+158,"17",display,106,AMBER)


func _class_picker(x: float, t: float, w: float) -> void:
	var soldier: Dictionary = Catalog.CLASSES[selected]
	var tint: Color = soldier.color
	var classes := Catalog.SELECTABLE_CLASSES
	txt(x,t+12,"CHOISIR UNE CLASSE",mono,13,FADED)
	line(x+165,t+7,x+w-70,t+7,HAIR)
	txt(x+w,t+12,"%02d / %02d" % [classes.find(selected)+1,classes.size()],mono,13,tint,1)
	var cell := (w - (classes.size()-1)*6)/classes.size()
	for i in classes.size():
		var cls: int = classes[i]
		var item: Dictionary = Catalog.CLASSES[cls]
		var item_color: Color = item.color
		var box := Rect2(x + (cell+6)*i,t+26,cell,70)
		var hot := _target("pick%d"%cls,box)
		var chosen := selected == cls
		var ink := INK if chosen else (item_color if hot else WHITE)
		var fill := item_color if chosen else (Color("22404a") if hot else PANEL)
		cut(box,fill,7,item_color if hot or chosen else HAIR)
		var c := box.get_center()
		firearm(cls,c-Vector2(0,9),65,ink,fill)
		txt(c.x,c.y+23,item.weapon,bold,16,ink,0.5)
	var bar_y := t + 109
	txt(x,bar_y+15,soldier.name.to_upper(),bold,38,WHITE)
	cross(x+w-66,bar_y+6,tint,7)
	txt(x+w,bar_y+11,"%d PV"%soldier.hp,body,16,tint,1)
	txt(x,bar_y+43,soldier.desc,body,17,Color("d4e5e9"),0,w)
	var stats := ["DÉGÂTS","COUPS/MIN","PORTÉE","CHARGEUR"]
	var values := [str(soldier.damage),str(soldier.rpm),(str(soldier.reach).trim_suffix(".0") + " m"),str(soldier.mag)]
	if soldier.pellets > 1:
		values[0] += " × %d" % soldier.pellets
	var fills := [sqrt(float(soldier.damage)/46.0),soldier.rpm/950.0,soldier.reach/23.0,soldier.mag/100.0]
	var pitch := (w+18.0)/4.0
	for i in 4:
		var left := x + pitch*i
		txt(left,t+181,stats[i],mono,12,FADED)
		txt(left,t+210,values[i],bold,27,WHITE)
		var f := clampf(fills[i],0.07,1.0)
		slab(left,t+219,pitch-18,4,HAIR)
		slab(left,t+219,(pitch-18)*f*(1.0-_select_time*1.6),4,tint)
	_skin_picker(x,t+235,w)


func _skin_picker(x: float, y: float, w: float) -> void:
	var finishes: Array = Catalog.SKINS[selected]
	var chosen: Dictionary = finishes[skin]
	var swatch_w := 33.0
	var start := x+w-finishes.size()*swatch_w-5.0*(finishes.size()-1)
	txt(x,y+21,"COLORIS",mono,13,FADED)
	txt(x+76,y+22,chosen.name,bold,22,chosen.color,0,start-x-86)
	for i in finishes.size():
		var box := Rect2(start+i*(swatch_w+5.0),y,swatch_w,29)
		var hot := _target("skin%d"%i,box)
		var paint: Color = finishes[i].color
		cut(box,DARK,5,WHITE if i == skin else (paint if hot else HAIR))
		cut(box.grow(-5.0),paint,3)
		if i == skin:
			var center := box.get_center()
			draw_polyline(PackedVector2Array([center+Vector2(-6,0),center+Vector2(-2,4),center+Vector2(6,-4)]),INK,2.4,true)


func _model_selector(cx: float, y: float) -> void:
	var soldier: Dictionary = Catalog.CLASSES[selected]
	var left := Rect2(cx-151,y-21,42,42)
	var right := Rect2(cx+109,y-21,42,42)
	for side in [-1,1]:
		var box := left if side == -1 else right
		var hot := _target("prev" if side == -1 else "next",box)
		draw_rect(box,PANEL if hot else DARK)
		draw_rect(box,soldier.color if hot else HAIR,false,1.0)
		arrow(box.get_center().x - 3*side,y,soldier.color if hot else WHITE,side,7,2.4)
	slab(cx-103,y-21,206,42,DARK)
	chevrons(cx-78,y-6,soldier.color)
	txt(cx+12,y+7,soldier.name.to_upper(),bold,22,WHITE,0.5)
	var classes := Catalog.SELECTABLE_CLASSES
	for i in classes.size():
		slab(cx-38+20*i,y+30,16,3,soldier.color if classes[i] == selected else HAIR)


func _status(note: String) -> void:
	var w := minf(560,span(body,17,note)+54)
	var x := size.x*0.7-w/2
	var y := 87.0
	cut(Rect2(x,y,w,42),DARK,8,RED)
	txt(x+w/2,y+27,note,body,17,WHITE,0.5,w-20)


func _lobby(x: float, y: float, w: float) -> void:
	var host := local_id == 1
	var title := "HÔTE" if host else "CONNECTÉ"
	draw_circle(Vector2(x+5,y+36),4,MINT,true,-1,true)
	txt(x+20,y+41,title,mono,14,MINT)
	txt(x+w,y+41,"%d / 4 JOUEURS"%roster.size(),mono,14,WHITE,1)
	txt(x-1,y+102,"ESCOUADE",display,54)
	txt(x,y+131,"HTTP 127.0.0.1:27118" if address.begins_with("Tunnel") else "Adresse de l’hôte",body,16,FADED)
	txt(x+w,y+131,address,mono,16,MINT,1,w-158)
	var ids := roster.keys()
	ids.sort()
	for i in 4:
		var top := y+149+i*31
		var r := Rect2(x,top,w,28)
		if i >= ids.size():
			slab(x,top,w,28,Color(INK,0.65))
			txt(x+15,top+19,"PLACE LIBRE",mono,12,Color(FADED,0.7))
			continue
		var id: int = ids[i]
		var member: Dictionary = roster[id]
		var unit: Dictionary = Catalog.CLASSES[member.cls]
		var tint := Catalog.skin_color(member.cls,member.get("skin",0))
		var own := id == local_id
		cut(r,PANEL,4,MINT if own else HAIR)
		person(x+21,top+14,tint,0.8)
		txt(x+40,top+20,member.name,body,17,WHITE,0,166)
		var tag := "HÔTE" if id == 1 else ""
		if own:
			tag = "VOUS" if id != 1 else "VOUS · HÔTE"
		txt(x+216,top+19,tag,mono,12,MINT if own else FADED)
		txt(x+w-16,top+20,unit.name.to_upper(),bold,17,tint,1)
	_class_picker(x,y+289,w)
	if host:
		_button("start","LANCER LA PARTIE",Rect2(x,y+565,w,54),true)
	else:
		txt(x+w/2,y+598,"L’hôte lance la partie…",body,20,MINT,0.5)
	_button("leave","QUITTER LE SALON",Rect2(x,y+632,w,38))
	if host and address.begins_with("Tunnel"):
		var bx := size.x-455
		cut(Rect2(bx,y+20,416,133),DARK,10,HAIR)
		txt(bx+18,y+47,"CLOUDFLARE TUNNEL",mono,14,MINT)
		txt(bx+18,y+72,"1. Lance la commande dans un terminal.",body,16)
		txt(bx+18,y+93,"2. Ajoute le code à l’URL obtenue et partage le lien.",body,16)
		_button("copy_tunnel","COPIÉE" if message_time > 0 else "COPIER LA COMMANDE",Rect2(bx+17,y+104,208,37))
		_button("copy_code","COPIER LE CODE",Rect2(bx+235,y+104,164,37))


func _panel(w: float, h: float, header: String, title: String, tint: Color = MINT) -> Vector2:
	slab(0,0,size.x,size.y,Color("02090fb4"))
	var a := (size-Vector2(w,h))*0.5
	cut(Rect2(a,Vector2(w,h)),Color("08151efa"),18,HAIR)
	slab(a.x,a.y,w,3,tint)
	stripes(a.x+31,a.y+28,3,tint,12,6)
	txt(a.x+63,a.y+39,header,mono,13,tint)
	txt(a.x+30,a.y+96,title,display,46,WHITE,0,w-60)
	return a + Vector2(32,0)


func _join_panel() -> void:
	var p := _panel(468,360,"COOPÉRATION   /   1 À 4 JOUEURS","REJOINDRE")
	txt(p.x,p.y+125,"IP de l’hôte ou lien du tunnel suivi de #code",body,16,FADED)
	var r := Rect2(p.x,p.y+139,404,46)
	var hot := _target("address",r)
	draw_rect(r,PANEL)
	draw_rect(r,MINT if remote.has_focus() or hot else HAIR,false,1)
	_button("join","SE CONNECTER",Rect2(p.x,p.y+202,404,51),true)
	_button("paste_address","COLLER L’ADRESSE",Rect2(p.x,p.y+265,239,38))
	_button("back","RETOUR",Rect2(p.x+250,p.y+265,154,38))


func _connecting() -> void:
	var p := _panel(468,254,"COOPÉRATION","CONNEXION…")
	txt(p.x,p.y+135,address,mono,17,FADED,0,404)
	slab(p.x,p.y+152,404,3,HAIR)
	slab(p.x+150*(sin(_elapsed*3)+1),p.y+152,104,3,MINT)
	_button("cancel","ANNULER",Rect2(p.x,p.y+180,404,46))


func _guide() -> void:
	var p := _panel(684,620,"BASTION 17   /   GUIDE","COMMANDES")
	_controls(p+Vector2(0,118),620)
	txt(p.x,p.y+453,"COFFRES ET SURVIE",mono,13,MINT)
	txt(p.x,p.y+479,"Marche sur un coffre pour récupérer sa récompense personnelle ou collective.",body,17)
	txt(p.x,p.y+503,"Le radar et la réanimation accélérée sont des butins légendaires.",body,17)
	txt(p.x,p.y+527,"Les renforts arrivent après 10 s entre les manches.",body,17,FADED)
	_button("back","RETOUR",Rect2(p.x,p.y+550,620,48),true)


func _controls(p: Vector2, width: float) -> void:
	var purchases := []
	for i in 7:
		purchases.append(controls.purchase_prompt(i))
	var rows := [
		[controls.prompt("move"),"Se déplacer"],
		[controls.prompt("aim")+"  /  "+controls.prompt("fire"),"Viser  /  Maintenir pour tirer"],
		[controls.prompt("reload")+"  /  "+controls.prompt("knife"),"Recharger  /  Frapper au couteau"],
		[controls.prompt("action"),"Ouvrir une porte  /  Acheter au point de vente"],
		[controls.prompt("weapon_panel")+"  /  "+"  ".join(purchases.slice(0,4)),"À l’atelier · Panneau des boosts d’arme"],
		["  ".join(purchases.slice(4,7)),"À l’atelier · Acheter par touche ou clic"],
		["MAINTENIR "+controls.prompt("action"),"Réanimer en 10 s · 5 s avec le butin légendaire"],
		[controls.prompt("roll")+"  /  C","Utiliser la capacité équipée  /  Changer de capacité"],
		[controls.prompt("grenade")+"  /  "+controls.prompt("decoy"),"Grenade explosive  /  Gros Bébé · 10 s"],
		[controls.prompt("fullscreen")+"  /  "+controls.prompt("pause"),"Plein écran  /  Pause"],
	]
	for i in rows.size():
		var y := p.y+i*30
		if i%2 == 0:
			slab(p.x,y,width,30,Color(PANEL,0.77))
		txt(p.x+12,y+20,rows[i][0],mono,13,MINT)
		txt(p.x+width-12,y+21,rows[i][1],body,17,WHITE,1)


func _settings() -> void:
	var p := _panel(520,360,"COMMANDES ET AUDIO","RÉGLAGES")
	txt(p.x,p.y+125,"ZONE MORTE · STICKS G/D",mono,14,MINT)
	var deadzone_box := Rect2(p.x+57,p.y+143,341,42)
	var hot := _target("deadzone",deadzone_box)
	cut(deadzone_box,PANEL,6,MINT if hot else HAIR)
	var pct := roundi(controls.deadzone*100.0)
	txt(p.x+228,p.y+173,"%d %%" % pct,bold,26,WHITE,0.5)
	_button("deadzone_minus","−",Rect2(p.x,p.y+143,47,42))
	_button("deadzone_plus","+",Rect2(p.x+408,p.y+143,47,42))
	var fill := inverse_lerp(Controls.MIN_DEADZONE,Controls.MAX_DEADZONE,controls.deadzone)
	slab(p.x,p.y+194,455,3,HAIR)
	slab(p.x,p.y+194,455*fill,3,MINT)
	txt(p.x,p.y+224,"Augmente la zone morte si les sticks bougent au repos.",body,16,FADED)
	_button("mute","SON COUPÉ" if muted else "SON ACTIVÉ",Rect2(p.x,p.y+246,455,40))
	_button("back","RETOUR",Rect2(p.x,p.y+296,455,42),true)


func _pad_keyboard() -> void:
	var p := _panel(672,526,"MANETTE   /   SAISIE","PSEUDO" if _pad_field == "edit" else "ADRESSE DU SALON")
	var box := Rect2(p.x,p.y+118,608,43)
	cut(box,PANEL,6,MINT)
	var preview := _pad_text
	if preview.is_empty():
		preview = "Pseudo" if _pad_field == "edit" else "IP ou https://…#code"
	elif span(body,20,preview) > 575:
		while span(body,20,"…"+preview) > 575:
			preview = preview.substr(1)
		preview = "…"+preview
	txt(p.x+11,p.y+147,preview,body,20,FADED if _pad_text.is_empty() else WHITE)
	var keys := _keyboard_rows()
	for row in keys.size():
		for column in keys[row].length():
			_button("key_%d%d" % [row,column],keys[row][column],Rect2(p.x+column*61,p.y+180+row*40,57,36))
	_button("key_shift","MAJ",Rect2(p.x,p.y+386,100,35))
	_button("key_space","ESPACE",Rect2(p.x+106,p.y+386,158,35))
	_button("key_erase","EFFACER",Rect2(p.x+270,p.y+386,104,35))
	_button("key_clear","VIDER",Rect2(p.x+380,p.y+386,99,35))
	_button("key_paste","COLLER",Rect2(p.x+485,p.y+386,123,35))
	_button("key_done","VALIDER",Rect2(p.x,p.y+445,365,47),true)
	_button("key_cancel","ANNULER",Rect2(p.x+377,p.y+445,231,47))


func _pad_hints() -> void:
	var label := "CROIX / STICK G   Naviguer     A   Valider     B   Retour"
	if mode in ["menu","lobby"] and overlay.is_empty():
		label += "     LB / RB   Classe"
	if overlay == "keyboard":
		label += "     X   Effacer     Y   Majuscules"
	var w := span(body,15,label)+24
	cut(Rect2(size.x-w-22,size.y-41,w,27),DARK,5)
	txt(size.x-34,size.y-23,label,body,15,MINT,1)


func _pause() -> void:
	var caption := "PARTIE EN LIGNE   /   LE COMBAT CONTINUE" if is_network else "BASTION 17   /   SOLO"
	var p := _panel(655,578,caption,"MENU" if is_network else "PAUSE",AMBER if is_network else MINT)
	_controls(p+Vector2(0,117),591)
	_button("resume","REPRENDRE",Rect2(p.x,p.y+433,591,54),true)
	_button("mute","SON COUPÉ" if muted else "SON ACTIVÉ",Rect2(p.x,p.y+500,181,44))
	_button("settings","RÉGLAGES",Rect2(p.x+191,p.y+500,140,44))
	_button("leave","RETOUR AU MENU",Rect2(p.x+341,p.y+500,250,44))


func _over() -> void:
	var team: Dictionary = results.players
	var total := 0
	for member in team.values():
		total += member.kills
	var escaped: bool = results.get("escaped",false)
	var title := "ÉVACUATION RÉUSSIE" if escaped else ("ESCOUADE TOMBÉE" if is_network else "SOLDAT TOMBÉ")
	var p := _panel(540,480,"FIN DE PARTIE   /   BASTION 17",title,MINT if escaped else RED)
	txt(p.x,p.y+138,"MANCHE %02d" % results.wave,bold,27,MINT)
	var kill_label := "ÉLIMINATION" if total == 1 else "ÉLIMINATIONS"
	txt(p.x+476,p.y+135,"%d %s" % [total,kill_label],mono,14,WHITE,1)
	line(p.x,p.y+157,p.x+476,p.y+157,HAIR)
	var ids := team.keys()
	ids.sort_custom(func(a,b): return team[a].kills > team[b].kills)
	for i in ids.size():
		var member: Dictionary = team[ids[i]]
		var unit: Dictionary = Catalog.CLASSES[member.cls]
		var y := p.y+187+i*35
		person(p.x+10,y-5,unit.color)
		txt(p.x+31,y,member.name,body,18,MINT if ids[i] == local_id else WHITE,0,170)
		txt(p.x+210,y,unit.name.to_upper(),bold,18,unit.color)
		skull(p.x+411,y-5,FADED,0.85)
		txt(p.x+475,y,str(member.kills),mono,16,WHITE,1)
	var mark := "NOUVEAU RECORD" if new_record else "RECORD LOCAL"
	var cleared := "MANCHE TERMINÉE" if best == 1 else "MANCHES TERMINÉES"
	txt(p.x+238,p.y+324,"%s   /   %d %s" % [mark,best,cleared],mono,13,AMBER if new_record else FADED,0.5)
	if local_id == 1 or not is_network:
		_button("restart","REJOUER",Rect2(p.x,p.y+339,476,55),true)
	else:
		txt(p.x+238,p.y+370,"L’hôte peut relancer une partie.",body,18,MINT,0.5)
	_button("leave","RETOUR AU MENU",Rect2(p.x,p.y+406,476,43))
