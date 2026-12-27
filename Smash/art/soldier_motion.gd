extends Node3D
## Retarget the supplied gun locomotion to the existing armored body meshes.
const SOURCE = preload("res://Bastion17/Animations/Joueur/Squelette.scn")
const TRACKS := [&"UpperLeg.R", &"UpperLeg.L", &"Torso", &"Head"]
var animation: AnimationPlayer
var skeleton: Skeleton3D
var bones := PackedInt32Array()
var rests: Array[Basis] = []
var body_rest := Vector3.ZERO
var age := 0.0

func setup() -> void:
	var source := SOURCE.instantiate() as Node3D
	add_child(source)
	animation = source.find_child("AnimationPlayer", true, false) as AnimationPlayer
	skeleton = source.find_child("Skeleton3D", true, false) as Skeleton3D
	animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animation.play(&"Idle_Gun")
	animation.advance(0.0)
	skeleton.force_update_all_bone_transforms()
	for track in TRACKS:
		var id := skeleton.find_bone(track)
		bones.append(id)
		rests.append(skeleton.get_bone_global_pose(id).basis.orthonormalized())
	body_rest = skeleton.get_bone_global_pose(bones[2]).origin

func pose(legs: Array, torso: Node3D, head: Node3D, data: Dictionary, speed: float, dt: float) -> void:
	age += dt
	var grabbed: bool = data.get("grabbed_by", 0) != 0
	var crouched: bool = data.get("roll_time", 0.0) > 0.0 or data.get("life", "") == "downed"
	var clip := &"Idle_Gun"
	if data.hp <= 0 or crouched:
		clip = &"Duck"
	elif grabbed:
		clip = &"Punch"
	elif speed > 3.2:
		clip = &"Run_Gun"
	elif speed > .18:
		clip = &"Walk_Gun"
	if animation.assigned_animation != clip:
		animation.play(clip, .10)
	elif grabbed and not animation.is_playing():
		animation.play(clip, .10)
	animation.advance(dt * clampf(speed * .22, .82, 1.48))
	skeleton.force_update_all_bone_transforms()
	for side in 2:
		var pose_delta := _rotation_delta(side)
		legs[side].rotation = Vector3(pose_delta.x * .73, pose_delta.y * .20, pose_delta.z * .37)
	var chest := _rotation_delta(2)
	var neck := _rotation_delta(3)
	var sway := skeleton.get_bone_global_pose(bones[2]).origin - body_rest
	torso.rotation += chest * (.22 if grabbed else .17)
	torso.position += sway * .20
	head.rotation = neck * .25
	head.position += sway * .24
	if grabbed:
		torso.rotation.z += sin(age * 19.0) * .19
		head.rotation.y += sin(age * 17.0) * .22

func _rotation_delta(index: int) -> Vector3:
	var current := skeleton.get_bone_global_pose(bones[index]).basis.orthonormalized()
	return (current * rests[index].transposed()).get_euler()
