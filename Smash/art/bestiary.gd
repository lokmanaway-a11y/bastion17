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
const HIT_HEIGHT := 1.35
static var wound_mesh: ArrayMesh
var animation: AnimationPlayer
var skeleton: Skeleton3D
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

func _pose_arms(data: Dictionary, target_position: Vector3, capturing: bool, dt: float) -> void:
	var health: Array = data.get("arm_hp", [1, 1])
	if capturing:
		capture_side = data.get("capture_arm", -1)
		capture_at = target_position
	skeleton.clear_bones_global_pose_override()
	skeleton.force_update_all_bone_transforms()
	var active: bool = capture_side in [0, 1] and health[capture_side] > 0
	var arm_progress: float = data.get("arm_progress", float(capturing))
	extension = move_toward(extension, arm_progress if capturing else 0.0, dt * 7.0) if active else 0.0
	arm_hit_from = Vector3.INF
	arm_hit_to = Vector3.INF
	if capturing and active and extension > .2:
		var base: Vector2 = data.arm_base
		var tip: Vector2 = data.arm_tip
		arm_hit_from = Vector3(base.x, Arena.ground_height(base) + HIT_HEIGHT, base.y)
		arm_hit_to = Vector3(tip.x, Arena.ground_height(tip) + HIT_HEIGHT, tip.y)
	for side in arms.size():
		var indices := arms[side]
		var shoulder := skeleton.get_bone_global_pose(indices[0])
		var destroyed: bool = health[side] <= 0
		wounds[side].visible = destroyed
		if destroyed:
			wounds[side].position = to_local(skeleton.to_global(shoulder.origin))
			var stump := Transform3D(Basis.from_scale(Vector3.ONE * .001), shoulder.origin)
			for index in indices:
				skeleton.set_bone_global_pose_override(index, stump, 1.0, true)
		elif side == capture_side and extension > .001:
			_reach_with_arm(indices, shoulder)
	skeleton.force_update_all_bone_transforms()

func _reach_with_arm(indices: PackedInt32Array, shoulder: Transform3D) -> void:
	var elbow := skeleton.get_bone_global_pose(indices[1])
	var hand := skeleton.get_bone_global_pose(indices[2])
	var upper_axis := skeleton.get_bone_rest(indices[1]).origin
	var lower_axis := skeleton.get_bone_rest(indices[2]).origin
	var shoulder_world := skeleton.to_global(shoulder.origin)
	var forward := capture_at - shoulder_world
	forward.y = 0.0
	var reach := forward.length()
	forward = forward.normalized() if reach > .001 else global_basis.z.normalized()
	var wrist_world := capture_at - forward * minf(.62, reach * .30)
	var elbow_world := shoulder_world.lerp(wrist_world, .34)
	var bend := forward.cross(Vector3.UP) * (-1.0 if capture_side == 0 else 1.0)
	elbow_world += bend * .28
	elbow_world.y = wrist_world.y + .96
	var blend := smoothstep(0.0, 1.0, extension)
	var elbow_at := elbow.origin.lerp(skeleton.to_local(elbow_world), blend)
	var wrist_at := hand.origin.lerp(skeleton.to_local(wrist_world), blend)
	var upper_basis := _stretch_segment(shoulder.basis, upper_axis, elbow_at - shoulder.origin)
	var lower_basis := _stretch_segment(elbow.basis, lower_axis, wrist_at - elbow_at)
	var grip := skeleton.to_local(capture_at + forward * .22 - Vector3.UP * .32) - wrist_at
	var hand_axis := hand.basis * lower_axis.normalized()
	var grip_rotation := Quaternion(hand_axis.normalized(), grip.normalized())
	var hand_basis := Basis(Quaternion.IDENTITY.slerp(grip_rotation, blend)) * hand.basis
	skeleton.set_bone_global_pose_override(indices[0], Transform3D(upper_basis, shoulder.origin), 1.0, true)
	skeleton.set_bone_global_pose_override(indices[1], Transform3D(lower_basis, elbow_at), 1.0, true)
	skeleton.set_bone_global_pose_override(indices[2], Transform3D(hand_basis, wrist_at), 1.0, true)

func _stretch_segment(pose_basis: Basis, rest_offset: Vector3, segment: Vector3) -> Basis:
	if segment.length_squared() < .000001:
		return pose_basis
	var rest_axis := rest_offset.normalized()
	var longitudinal := Basis(Quaternion(Vector3.UP, rest_axis))
	var scale := Basis.from_scale(Vector3(1.0, segment.length() / (pose_basis * rest_offset).length(), 1.0))
	var swing := Basis(Quaternion((pose_basis * rest_axis).normalized(), segment.normalized()))
	return swing * pose_basis * longitudinal * scale * longitudinal.transposed()
