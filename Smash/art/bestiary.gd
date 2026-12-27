extends Node3D
## Imported enemies animated from the replicated simulation state.
const Shape = preload("res://art/shapes.gd")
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
const ARM_BONES = [[&"BrasG", &"CoudeG", &"MainG"], [&"BrasD", &"CoudeD", &"MainD"]]
const SINEW := Color("561d2b")
const SCAR := Color("9b4352")
static var coil_mesh: ArrayMesh
static var wound_mesh: ArrayMesh
var animation: AnimationPlayer
var skeleton: Skeleton3D
var coil: MeshInstance3D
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

func build(kind: String, variant: String, id: int) -> void:
	species = kind
	var scene: PackedScene
	if kind == "raclure":
		scene = BOSS
		_set_clips(&"idle", &"marche", &"marche", &"attaque")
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
	if species in ["zombie", "runner"] and variant != "wrapped":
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
		wound.hide()
		add_child(wound)
		wounds.append(wound)
	if coil_mesh == null:
		var wrap := Shape.new()
		var prior := Vector3(0, .14, .53)
		for i in range(1, 21):
			var step := float(i) / 20.0
			var angle := step * TAU * 1.45
			var next := Vector3(sin(angle) * .53, .14 - step * .78, cos(angle) * .53)
			wrap.tube(prior, next, lerpf(.091, .049, step), SINEW.lerp(SCAR, step), 7)
			prior = next
		coil_mesh = wrap.mesh()
	coil = MeshInstance3D.new()
	coil.mesh = coil_mesh
	coil.hide()
	add_child(coil)

func _pose_arms(data: Dictionary, target_position: Vector3, capturing: bool, dt: float) -> void:
	var health: Array = data.get("arm_hp", [1, 1])
	if capturing:
		capture_side = data.get("capture_arm", -1)
		capture_at = target_position
	skeleton.clear_bones_global_pose_override()
	skeleton.force_update_all_bone_transforms()
	var active: bool = capture_side in [0, 1] and health[capture_side] > 0
	extension = move_toward(extension, float(capturing and active), dt * 7.0) if active else 0.0
	coil.visible = extension > .60 and active
	for side in arms.size():
		var indices := arms[side]
		var shoulder := skeleton.get_bone_global_pose(indices[0])
		var elbow := skeleton.get_bone_global_pose(indices[1])
		var hand := skeleton.get_bone_global_pose(indices[2])
		var destroyed: bool = health[side] <= 0
		wounds[side].visible = destroyed
		if destroyed:
			wounds[side].position = to_local(skeleton.to_global(shoulder.origin))
			var stump := Transform3D(Basis.from_scale(Vector3.ONE * .001), shoulder.origin)
			for index in indices:
				skeleton.set_bone_global_pose_override(index, stump, 1.0, true)
		elif side == capture_side and extension > 0.0:
			var around := capture_at.direction_to(skeleton.to_global(shoulder.origin))
			around.y = 0.0
			around = around.normalized()
			var end := skeleton.to_local(capture_at + around * .53)
			var wrist := hand.origin.lerp(end, extension)
			var bend := elbow.origin.lerp(shoulder.origin.lerp(wrist, .51) + Vector3(0, -.22, 0), extension)
			skeleton.set_bone_global_pose_override(indices[0], _aim_bone(shoulder.origin, bend, skeleton.get_bone_rest(indices[1]).origin), 1.0, true)
			skeleton.set_bone_global_pose_override(indices[1], _aim_bone(bend, wrist, skeleton.get_bone_rest(indices[2]).origin), 1.0, true)
			hand.origin = wrist
			skeleton.set_bone_global_pose_override(indices[2], hand, 1.0, true)
			coil.position = to_local(capture_at) - Vector3.UP * .14
			coil.rotation.y = atan2(around.x, around.z) - global_rotation.y
			coil.scale = Vector3.ONE * smoothstep(.60, .98, extension)
	skeleton.force_update_all_bone_transforms()

func _aim_bone(start: Vector3, end: Vector3, rest: Vector3) -> Transform3D:
	var axis := rest.normalized()
	var towards := end - start
	var along := Basis(Quaternion(Vector3.UP, axis))
	var stretch := along * Basis.from_scale(Vector3(1, maxf(.01, towards.length() / rest.length()), 1)) * along.transposed()
	return Transform3D(Basis(Quaternion(axis, towards.normalized())) * stretch, start)
