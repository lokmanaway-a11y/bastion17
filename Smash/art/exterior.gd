extends RefCounted
## Decorative scenes share the existing arena geometry and keep their authored materials.
const Arena = preload("res://game/arena.gd")
const CARGO_RED = preload("res://Bastion17/Conteneurs/Container_Red.scn")
const CARGO_GREEN = preload("res://Bastion17/Conteneurs/Container_Green.scn")
const TRUCK = preload("res://Bastion17/Vehicules/Vehicle_Truck.scn")
const TRUCK_ARMORED = preload("res://Bastion17/Vehicules/Vehicle_Truck_Armored.scn")
const PICKUP = preload("res://Bastion17/Vehicules/Vehicle_Pickup.scn")
const PICKUP_ARMORED = preload("res://Bastion17/Vehicules/Vehicle_Pickup_Armored.scn")
const SPORTS_CAR = preload("res://Bastion17/Vehicules/Vehicle_Sports.scn")
const BARREL = preload("res://Bastion17/Voirie/Barrel.scn")
const BARRIER = preload("res://Bastion17/Voirie/TrafficBarrier_1.scn")
const ROAD = preload("res://Bastion17/Voirie/Street_Straight.scn")
const ROAD_CRACKED = preload("res://Bastion17/Voirie/Street_Straight_Crack2.scn")
const ROAD_TURN = preload("res://Bastion17/Voirie/Street_Turn.scn")
const LAMPS = preload("res://Bastion17/Voirie/StreetLights.scn")
const TRAFFIC_LIGHT = preload("res://Bastion17/Voirie/TrafficLight_1.scn")
const PALLET = preload("res://Bastion17/Voirie/Pallet_Broken.scn")
const CONE = preload("res://Bastion17/Voirie/TrafficCone_1.scn")
const PIPES = preload("res://Bastion17/Voirie/Pipes.scn")
const TIRES = preload("res://Bastion17/Voirie/Wheels_Stack.scn")
const TRASH = preload("res://Bastion17/Voirie/TrashBag_1.scn")
const BLOOD = preload("res://Bastion17/Voirie/Blood_3.scn")
const DRESSING = [
	[ROAD_CRACKED, Vector2(-.35, -18.65), 0.0, .69], [ROAD_TURN, Vector2(-16.1, -22.1), PI*.5, .62],
	[ROAD, Vector2(25.2, 0), PI*.5, .76], [ROAD_CRACKED, Vector2(31.28, 0), PI*.5, .76],
	[ROAD_CRACKED, Vector2(12.05, 19.89), PI*.5, .61],
	[ROAD_CRACKED, Vector2(-29.35, -3.25), 0.0, .62],
	[LAMPS, Vector2(11.9, 7.61), -PI*.5, .43], [LAMPS, Vector2(-10.23, -10.55), PI*.5, .43],
	[LAMPS, Vector2(25.33, 6.56), PI, .37],
	[PALLET, Vector2(-7.3, -9.52), .13, .52],
	[CONE, Vector2(10.03, -6.74), .21, .56], [CONE, Vector2(4.09, -6.75), -.3, .49],
	[TRASH, Vector2(20.37, 6.14), .6, .50], [TRASH, Vector2(-32.8, 8.6), -.3, .56],
	[PALLET, Vector2(5.1, 23.88), -.89, .54],
	[BLOOD, Vector2(2.42, 3.16), -1.3, .71], [BLOOD, Vector2(22.7, -.85), .38, .81],
]
static var bounds := {}

static func build(parent: Node3D) -> void:
	for layout in DRESSING:
		var scene: PackedScene = layout[0]
		var point: Vector2 = layout[1]
		var item := scene.instantiate() as Node3D
		item.scale = Vector3.ONE * float(layout[3])
		item.rotation.y = layout[2]
		item.position = Vector3(point.x, Arena.ground_height(point) + .008, point.y)
		parent.add_child(item)
	for prop: Dictionary in Arena.EXTERIOR_PROPS:
		var footprint: Rect2 = prop.rect
		var turn: bool = prop.kind == "pickup" or prop.kind == "armored_pickup"
		var dimensions := Vector2(footprint.size.y, footprint.size.x) if turn else footprint.size
		obstacle(parent, prop.kind, footprint, PI * .5 if turn else 0.0, dimensions)

static func obstacle(parent: Node3D, kind: String, footprint: Rect2, yaw: float, dimensions: Vector2) -> bool:
	var center := footprint.get_center()
	var scene: PackedScene
	match kind:
		"cargo": scene = CARGO_RED if center.y < 0 else CARGO_GREEN
		"frozen_cargo": scene = CARGO_GREEN if center.y < 0 else CARGO_RED
		"truck": scene = TRUCK
		"snowcat": scene = TRUCK_ARMORED
		"barrel": scene = BARREL
		"barrier": scene = BARRIER
		"pickup": scene = PICKUP
		"armored_pickup": scene = PICKUP_ARMORED
		"sports_car": scene = SPORTS_CAR
		"signal": scene = TRAFFIC_LIGHT
		"tires": scene = TIRES
		"pipes": scene = PIPES
		_: return false
	var pivot := Node3D.new()
	parent.add_child(pivot)
	var item := scene.instantiate() as Node3D
	pivot.add_child(item)
	if not bounds.has(scene):
		var box := AABB()
		for part: MeshInstance3D in item.find_children("*", "MeshInstance3D", true, false):
			var piece := pivot.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
			box = box.merge(piece) if box.has_volume() else piece
		bounds[scene] = box
	var box: AABB = bounds[scene]
	var sx := dimensions.x / maxf(.01, box.size.x)
	var sz := dimensions.y / maxf(.01, box.size.z)
	pivot.scale = Vector3(sx, clampf(minf(sx, sz), .66, 1.16), sz)
	pivot.rotation.y = yaw
	item.position -= Vector3(box.get_center().x, box.position.y, box.get_center().z)
	pivot.position = Vector3(center.x, Arena.ground_height(center), center.y)
	return true
