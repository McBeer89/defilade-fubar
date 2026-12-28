extends Node3D
## What the units of both sides can see, for whoever watches a match: a see-through fan in its side's colour for every
## squad, from its leader, and all round for a vehicle with a weapon. It ends where that one's sight does, or at the first
## wall or smoke. Whoever an enemy sees at this moment has a yellow ring. fubarfor_watch.gd makes it and calls work() in
## every frame.
##
## Eye, reach and width are the game's own numbers, from the drawing that it has for units you select
## (scripts/ui/sight_lens.gd). It bars that one while you watch, and it is for 32 units at most.
## A fan shows the leader's view only: his men see to other sides too. A vehicle's reach is that of its weapon.

const LENS := "res://scripts/ui/sight_lens.gd"
const SOLDIER := "res://scripts/units/soldier.gd"
const CLOCK := "res://scripts/core/sim_clock.gd"
const ASKS: Array[String] = ["eye_of", "cone_of", "reach_of"]
const OF_A_MAN: Array[String] = ["dead", "downed", "surrendered", "below", "carrier", "seen_t"]
## Lines from the eye for each fan.
const RAYS := 44
## How often each fan is measured anew, and how long that may take in one frame, for all of them.
const AGAIN_MS := 500
const WORK_US := 500
## How often he asks who is there, where, and seen.
const ASK_MS := 100
## The height of a standing man's head: whether that is in sight counts, not the ground.
const HEAD_M := 1.48
const UP_M := 0.3
const FILL_ALPHA := 0.1
const RIM_ALPHA := 0.55
const SEEN_S := 1.0
const SEEN_INK := Color(1.0, 0.85, 0.2, 0.9)
const RING_M := 3.0
const RING_WIDE_M := 0.5

## The game's functions. The tests put theirs here.
var _lens: Script = null
var _walls := 0
## By the number of the squad or vehicle: who is there, and its two shapes with the time when its fan was measured.
var _there := {}
var _fans := {}
var _next_ask := 0
## For each side, how its fans are filled and how they are edged.
var _paints := {}
var _ring := _new_ring()


## Whether the game still has what is asked here.
func fits(game: Variant) -> bool:
	var script: Script = load(LENS) if ResourceLoader.exists(LENS) else null
	var soldier: Script = load(SOLDIER) if ResourceLoader.exists(SOLDIER) else null
	var clock: Script = load(CLOCK) if ResourceLoader.exists(CLOCK) else null
	if [script, soldier, clock].has(null) or not game.has_method(&"smoke_blocks") or not "smokes" in game:
		return false
	var walls: Variant = soldier.get_script_constant_map().get("LAYER_WORLD")
	var asks := script.get_script_method_list().filter(func(one: Dictionary) -> bool: return one.args.size() == 1).map(_name_of)
	var has := soldier.get_script_property_list().map(_name_of)
	if not walls is int or not ASKS.all(asks.has) or not OF_A_MAN.all(has.has) or not clock.get_script_method_list().map(_name_of).has("ms"):
		return false
	_lens = script
	_walls = walls
	return true


static func _name_of(one: Dictionary) -> String:
	return one.name


## `ink` gives a side's colour: side, alpha. True unless there was an error.
func work(game: Variant, ink: Callable) -> bool:
	var now := Time.get_ticks_msec()
	if now >= _next_ask:
		_next_ask = now + ASK_MS
		var there: Variant = _units(game)
		if there == null:
			return false
		_there = there
		if _follow() != true:
			return false
	var due := _fans.keys().filter(func(id: int) -> bool: return now - _fans[id].at >= AGAIN_MS and is_instance_valid(_there[id].eyes))
	# Whoever has waited longest comes first.
	due.sort_custom(func(a: int, b: int) -> bool: return _fans[a].at < _fans[b].at)
	var start := Time.get_ticks_usec()
	for id: int in due:
		var fan: Variant = _measure(game, _there[id].eyes)
		if fan == null:
			return false
		if fan.get_surface_count() > 0:
			var side: int = _there[id].side
			if not _paints.has(side):
				_paints[side] = [_paint(ink.call(side, FILL_ALPHA)), _paint(ink.call(side, RIM_ALPHA))]
			for i: int in 2:
				fan.surface_set_material(i, _paints[side][i])
		_fans[id].fan.mesh = fan
		_fans[id].at = now
		if Time.get_ticks_usec() - start >= WORK_US:
			break
	return true


## Two shapes for each who is there, and none for the others. Null after an error.
func _follow() -> Variant:
	for id: int in _fans.keys():
		if not _there.has(id):
			_fans[id].fan.queue_free()
			_fans[id].ring.queue_free()
			_fans.erase(id)
	for id: int in _there:
		var one: Dictionary = _there[id]
		if not _fans.has(id):
			_fans[id] = {"fan": _shape(null), "ring": _shape(_ring), "at": -AGAIN_MS}
		_fans[id].ring.position = one.at + Vector3.UP * UP_M
		_fans[id].ring.visible = one.seen
	return true


## All who can look: by number their side, where they are, whose eyes it goes by and whether an enemy sees them now. Null after an error.
func _units(game: Variant) -> Variant:
	var out := {}
	# The game notes when a man was seen by the time since it was started, and for a vehicle by the match's.
	var clock: float = load(CLOCK).ms() / 1000.0
	var now: float = game.sim_time
	for squad: Variant in game.squads:
		if not is_instance_valid(squad):
			continue
		var men: Array = squad.alive().filter(_looks)
		if men.is_empty():
			continue
		var leader: Variant = squad.get("leader")
		var first: Variant = leader if is_instance_valid(leader) and men.has(leader) else men[0]
		out[squad.get_instance_id()] = {"side": squad.team, "at": first.body.global_position, "eyes": first.body,
			"seen": men.any(func(man: Object) -> bool: return clock - man.body.seen_t <= SEEN_S)}
	for vehicle: Variant in game.vehicles:
		if not is_instance_valid(vehicle) or vehicle.dead:
			continue
		out[vehicle.get_instance_id()] = {"side": vehicle.team, "at": vehicle.global_position, "eyes": vehicle,
			"seen": range(game.cfg.teams).any(func(side: int) -> bool: return side != vehicle.team and now - vehicle.seen_t(side) <= SEEN_S) if vehicle.has_method(&"seen_t") else false}
	return out


## On his feet or lying, above the ground, and not carried.
static func _looks(man: Variant) -> bool:
	if not is_instance_valid(man) or not is_instance_valid(man.body):
		return false
	var body: Object = man.body
	return not (body.dead or body.downed or body.surrendered or body.below or body.carrier != null)


## The fan of this man or vehicle, an empty one if it can't see. Null after an error.
func _measure(game: Variant, who: Object) -> Variant:
	var reach: float = _lens.reach_of(who)
	if reach <= 0.0:
		return ArrayMesh.new()
	var eye: Vector3 = _lens.eye_of(who)
	var cone: Vector4 = _lens.cone_of(who)
	var half := acos(clampf(cone.z, -1.0, 1.0))
	var ask := PhysicsRayQueryParameters3D.create(eye, eye, _walls)
	if who is CollisionObject3D:
		ask.exclude = [who.get_rid()]
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var middle := Vector3(eye.x, _ground(game, eye) + UP_M, eye.z)
	var rim := PackedVector3Array()
	for i: int in RAYS + 1:
		var turn := atan2(cone.y, cone.x) + half * (2.0 * i / RAYS - 1.0)
		var way := Vector3(cos(turn), 0.0, sin(turn))
		var end := eye + way * reach
		end.y = _ground(game, end) + HEAD_M
		ask.to = end
		var hit := space.intersect_ray(ask)
		var far := reach if hit.is_empty() else Vector2(hit.position.x - eye.x, hit.position.z - eye.z).length()
		if not game.smokes.is_empty():
			far = _up_to_smoke(game, eye, end, far / reach) * reach
		var at := eye + way * far
		rim.append(Vector3(at.x, _ground(game, at) + UP_M, at.z))
	return _fan(middle, rim, half < PI - 0.01)


## What share of the way to `end` is free of smoke, if walls leave this much of it.
static func _up_to_smoke(game: Variant, eye: Vector3, end: Vector3, share: float) -> float:
	if not game.smoke_blocks(eye, eye.lerp(end, share)):
		return share
	var free := 0.0
	var shut := share
	for i: int in 5:
		var between := (free + shut) / 2.0
		if game.smoke_blocks(eye, eye.lerp(end, between)):
			shut = between
		else:
			free = between
	return free


static func _ground(game: Variant, at: Vector3) -> float:
	return game.supply.ground_y(at) if is_instance_valid(game.supply) else 0.0


static func _fan(middle: Vector3, rim: PackedVector3Array, is_open: bool) -> ArrayMesh:
	var corners := PackedVector3Array([middle])
	corners.append_array(rim)
	var order := PackedInt32Array()
	for i: int in rim.size() - 1:
		order.append_array([0, i + 1, i + 2])
	var flat := []
	flat.resize(Mesh.ARRAY_MAX)
	flat[Mesh.ARRAY_VERTEX] = corners
	flat[Mesh.ARRAY_INDEX] = order
	var line := rim.duplicate()
	if is_open:
		line.insert(0, middle)
		line.append(middle)
	var edge := []
	edge.resize(Mesh.ARRAY_MAX)
	edge[Mesh.ARRAY_VERTEX] = line
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, flat)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINE_STRIP, edge)
	return mesh


func _shape(mesh: Mesh) -> MeshInstance3D:
	var shape := MeshInstance3D.new()
	shape.mesh = mesh
	shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shape)
	return shape


static func _paint(ink: Color) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.albedo_color = ink
	return paint


static func _new_ring() -> ArrayMesh:
	var corners := PackedVector3Array()
	for i: int in 33:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 32.0)
		corners.append_array([way * RING_M, way * (RING_M + RING_WIDE_M)])
	var flat := []
	flat.resize(Mesh.ARRAY_MAX)
	flat[Mesh.ARRAY_VERTEX] = corners
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, flat)
	mesh.surface_set_material(0, _paint(SEEN_INK))
	return mesh
