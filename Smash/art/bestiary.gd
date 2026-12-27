extends Node3D
## Imported enemies animated from the replicated simulation state.
const Shape = preload("res://art/shapes.gd")
const Arena = preload("res://game/arena.gd")
const BOSS = preload("res://art/assets/bestiary/boss.glb")
const WRAPPED = preload("res://Bastion17/ZombieClassique/TheWrapped.scn")
const HOUNDS = [
	preload("res://art/assets/bestiary/levrier-de-scories.glb"),
	preload("res://art/assets/bestiary/molosse-bifide.glb"),
]
const ZOMBIES = [
	preload("res://art/assets/bestiary/le-hurleur.glb"),
	preload("res://art/assets/bestiary/le-suture.glb"),
	preload("res://art/assets/bestiary/le-veilleur-de-scories.glb"),
]
const RACLURE_SCALE := Vector3(5.65, 5.0, 5.2)
const ARM_BONES = [[&"BrasG", &"CoudeG", &"MainG"], [&"BrasD", &"CoudeD", &"MainD"]]
const SINEW := Color("561d2b")
const SCAR := Color("b65b64")
const SHOULDER_SEGMENTS := 6
const TENDRIL_SEGMENTS := 9
const HIT_HEIGHT := 1.35
static var tendril_mesh: ArrayMesh
static var coil_mesh: ArrayMesh
static var wound_mesh: ArrayMesh
var animation: AnimationPlayer
var skeleton: Skeleton3D
var coil: MeshInstance3D
var tendril: Array[MeshInstance3D] = []
var wounds: Array[MeshInstance3D] = []
var arms: Array[PackedInt32Array] = []
var idle: StringName
var walk: StringName
var run: StringName
var attack: StringName
var species := ""
var visual: Node3D
var extension := 0.0
var capture_side := -1
var capture_at := Vector3.ZERO
var arm_hit_from := Vector3.INF
var arm_hit_to := Vector3.INF
var last_arm_base := Vector2.INF
var last_arm_tip := Vector2.INF

func build(kind: String, variant: String, id: int) -> void:
	species = kind
	var scene: PackedScene
	if kind == "raclure":
		scene = BOSS
		_set_clips(&"idle", &"marche", &"marche", &"attaque")
	elif kind == "big_brother":
		scene = ZOMBIES[2]
		_set_clips(&"idle", &"walk", &"walk", &"attack")
	elif kind == "dog":
		scene = HOUNDS[int(variant == "two_headed")]
		_set_clips(&"Idle", &"Course", &"Course", &"Attaque")
	elif variant == "wrapped":
		scene = WRAPPED
		_set_clips(&"Idle_Watchful", &"Walk_Nervous", &"Run_Frantic", &"Attack_Lunge")
	else:
		scene = ZOMBIES[2 if variant == "blocker" else posmod(id * 17, ZOMBIES.size())]
		_set_clips(&"idle", &"walk", &"walk", &"attack")
	visual = scene.instantiate() as Node3D
	if species == "raclure":
		visual.scale = RACLURE_SCALE
	elif species == "big_brother":
		visual.scale = Vector3(1.95, 1.58, 1.69)
	elif species in ["zombie", "runner"] and variant != "wrapped":
		visual.scale = Vector3.ONE * (0.78 if species == "runner" else .86)
	elif variant == "wrapped":
		visual.rotation.y = PI
	add_child(visual)
	animation = visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip in [idle, walk, run]:
		animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	animation.play(idle)
	animation.advance(0.0)
	animation.seek(fposmod(float(id) * .17, animation.current_animation_length), true)
	if species == "raclure":
		_build_arms()

func _set_clips(rest: StringName, pace: StringName, sprint: StringName, strike: StringName) -> void:
	idle = rest
	walk = pace
	run = sprint
	attack = strike

func pose(data: Dictionary, speed: float, dt: float, target_position: Vector3) -> void:
	var capturing: bool = data.get("capture_target", 0) != 0 and target_position.is_finite()
	var striking: bool = capturing or data.get("melee_time", 0.0) > 0.0
	var clip := attack if striking else (idle if speed < .22 else (run if speed > 1.65 else walk))
	var rate := 1.0
	if striking and species != "raclure":
		rate = maxf(1.0, animation.get_animation(attack).length / .42)
	elif clip != idle and not striking:
		rate = clampf(speed * (.34 if species == "dog" else .57), .55, 1.85)
	if animation.assigned_animation != clip:
		animation.play(clip, .10)
	animation.speed_scale = rate
	animation.advance(dt)
	if species == "raclure":
		_pose_arms(data, target_position, capturing, dt)

func _build_arms() -> void:
	skeleton = visual.find_child("Skeleton3D", true, false) as Skeleton3D
	for names in ARM_BONES:
		var bones := PackedInt32Array()
		for bone_name in names:
			bones.append(skeleton.find_bone(bone_name))
		arms.append(bones)
		var wound := MeshInstance3D.new()
		if wound_mesh == null:
			var cut := Shape.new()
			cut.tube(Vector3.UP * .035, Vector3.DOWN * .095, .118, SINEW, 8, .076)
			cut.tube(Vector3.DOWN * .075, Vector3.DOWN * .117, .074, SCAR, 6, .039)
			wound_mesh = cut.mesh()
		wound.mesh = wound_mesh
		wound.scale = RACLURE_SCALE
		wound.hide()
		add_child(wound)
		wounds.append(wound)
	if coil_mesh == null:
		var wrap := Shape.new()
		var prior := Vector3(0, .14, .57)
		for i in range(1, 21):
			var step := float(i) / 20.0
			var angle := step * TAU * 1.45
			var next := Vector3(sin(angle) * .57, .14 - step * .81, cos(angle) * .57)
			wrap.tube(prior, next, lerpf(.16, .08, step), SCAR.lerp(SINEW, step), 7)
			prior = next
		coil_mesh = wrap.mesh()
	coil = MeshInstance3D.new()
	coil.mesh = coil_mesh
	coil.hide()
	add_child(coil)
	if tendril_mesh == null:
		var cable := Shape.new()
		cable.tube(Vector3.DOWN * .08, Vector3.UP * 1.08, 1.0, SINEW, 8, .91)
		for strand in 4:
			var angle := TAU * strand / 4.0
			var offset := Vector3(cos(angle), 0, sin(angle)) * .87
			cable.tube(offset, offset * .93 + Vector3.UP, .18, SCAR.darkened(.24 + strand * .1), 5, .15)
		tendril_mesh = cable.mesh()
	for segment in SHOULDER_SEGMENTS + TENDRIL_SEGMENTS:
		var part := MeshInstance3D.new()
		part.mesh = tendril_mesh
		part.hide()
		add_child(part)
		tendril.append(part)

func _pose_arms(data: Dictionary, target_position: Vector3, capturing: bool, dt: float) -> void:
	var health: Array = data.get("arm_hp", [1, 1])
	if capturing:
		capture_side = data.get("capture_arm", -1)
		capture_at = target_position
		last_arm_base = data.get("arm_base", Vector2.INF)
		last_arm_tip = data.get("arm_tip", Vector2.INF)
	skeleton.clear_bones_global_pose_override()
	skeleton.force_update_all_bone_transforms()
	var active: bool = capture_side in [0, 1] and health[capture_side] > 0
	var arm_progress: float = data.get("arm_progress", float(capturing))
	extension = move_toward(extension, arm_progress if capturing else 0.0, dt * 7.0) if active else 0.0
	arm_hit_from = Vector3.INF
	arm_hit_to = Vector3.INF
	coil.visible = extension > .60 and active
	for part in tendril:
		part.visible = active and extension > .01
	for side in arms.size():
		var indices := arms[side]
		var shoulder := skeleton.get_bone_global_pose(indices[0])
		var hand := skeleton.get_bone_global_pose(indices[2])
		var world_shoulder := skeleton.to_global(shoulder.origin)
		var destroyed: bool = health[side] <= 0
		wounds[side].visible = destroyed
		if destroyed:
			wounds[side].position = to_local(world_shoulder)
		if destroyed or (side == capture_side and extension > .01):
			var stump := Transform3D(Basis.from_scale(Vector3.ONE * .001), shoulder.origin)
			for index in indices:
				skeleton.set_bone_global_pose_override(index, stump, 1.0, true)
		if not destroyed and side == capture_side and extension > .01:
			var around := capture_at.direction_to(world_shoulder)
			around.y = 0.0
			around = around.normalized()
			if around.is_zero_approx():
				around = global_basis.z.normalized()
			var start := to_local(world_shoulder)
			var grounded := Vector2(world_shoulder.x, world_shoulder.z) if not last_arm_base.is_finite() else last_arm_base
			var base := Vector3(grounded.x, Arena.ground_height(grounded) + HIT_HEIGHT, grounded.y)
			var target := capture_at
			if last_arm_tip.is_finite():
				target = Vector3(last_arm_tip.x, Arena.ground_height(last_arm_tip) + HIT_HEIGHT, last_arm_tip.y)
			var wrist := to_local(base.lerp(target, extension / maxf(arm_progress, extension)) + around * .57 * extension)
			var joint := to_local(skeleton.to_global(hand.origin)).lerp(to_local(base), smoothstep(0.0, .45, extension))
			_pose_tendril(start, joint, wrist)
			if capturing and extension > .2:
				arm_hit_from = to_global(joint)
				arm_hit_to = to_global(wrist)
			coil.position = to_local(capture_at) - Vector3.UP * .14
			coil.rotation.y = atan2(around.x, around.z) - global_rotation.y
			coil.scale = Vector3.ONE * smoothstep(.60, .98, extension)
	skeleton.force_update_all_bone_transforms()

func _pose_tendril(start: Vector3, joint: Vector3, end: Vector3) -> void:
	var side := Vector3.UP.cross(end - joint).normalized()
	var control_a := start.lerp(joint, .25) + side * .76
	var control_b := start.lerp(joint, .70) + side * .28
	var previous := start
	for i in SHOULDER_SEGMENTS:
		var step := float(i + 1) / SHOULDER_SEGMENTS
		var point := start.bezier_interpolate(control_a, control_b, joint, step)
		_link_arm(tendril[i], previous, point, lerpf(.55, .28, step))
		previous = point
	for i in TENDRIL_SEGMENTS:
		var step := float(i + 1) / TENDRIL_SEGMENTS
		var point := joint.lerp(end, step)
		_link_arm(tendril[SHOULDER_SEGMENTS + i], previous, point, lerpf(.27, .16, step))
		previous = point

func _link_arm(part: MeshInstance3D, start: Vector3, end: Vector3, width: float) -> void:
	var delta := end - start
	var axis := delta.normalized() if delta.length_squared() > .0001 else Vector3.UP
	var rotation := Basis(Quaternion(Vector3.UP, axis))
	part.transform = Transform3D(rotation.scaled_local(Vector3(width, maxf(.01, delta.length()), width)), start)
