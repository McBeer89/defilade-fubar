extends RefCounted
## A small position behind FUBAR's headquarters, from which its three guards fight. It faces the entrance of his trucks: a short trench,
## the second gun of fubarfor_road_guns.gd in front of one half of it, a bunker over the other half, and a pit for the man with the
## missiles beside it. That file asks this one, and gives the men their orders.
##
## What it costs: a trench and a pit no supply, a gun in front of a trench as much as one on open ground, a bunker 72. The guards dig
## it all themselves. In the game a digger or a squad that passes may help with a trench. The bunker has the mark that a player's
## click gives to a job for certain men: nobody leaves his own work for it.
##
## THE BUNKER has three openings. The game sends any three men within 30 m of it into a bunker, for good, and new squads set out from
## the headquarters. So its openings count as taken. They are free only while there is fighting, and whoever went in comes out again
## when it is quiet. One of them is for the guard with the rocket launcher.
##
## THE PIT is no place to see aircraft from while the man crouches: his eyes are below the ground then. He stands up while one is near.

const BRUSH := "res://scripts/world/trench_brush.gd"
const LINES := "res://scripts/world/front_works.gd"
const BUNKER := "res://scripts/world/bunker.gd"
const SETTINGS := "res://scripts/core/rts_settings.gd"
const TOOLS := "res://scripts/ui/command.gd"
const STANCE := "res://scripts/ai/direct_stance.gd"

## Four of the stretches that the game digs a trench in, and straight, as a bunker needs it.
const LONG_M := 14.4
## The gun stands before the middle of one half, the bunker over the middle of the other.
const HALF_M := 3.6
## The gun has a bay of its own, so far before the trench.
const BAY_M := 7.0
const FACES := 0.7
## Metres to the side of the middle of the trench and before it.
const PITS: Array[Vector2] = [Vector2(12.5, -3.0), Vector2(-12.5, -3.0), Vector2(0.0, -8.0)]
const PIT_APART_M := 2.5
## His trucks need the road.
const ROAD_M := 8.0
## Nobody digs it: it is called off, for his side digs in eight places at once at most.
const DIG_S := 180.0
const BUILD_S := 420.0
## A trench of his that lies here in a loaded match is this one.
const HERE_M := 36.0

var _trench := 0
var _hole := 0
var _bunker := 0
var _since := 0.0
var _middle := Vector2.ZERO
var _way := Vector2.ZERO
## On which half the gun is: 1 or -1, and 0 without one.
var _gun_half := 0.0
var _pit := Vector2.INF
var _had_bunker := false
var _paid := 0.0
var _holder: Variant = null


## Whether everything of the game's that this calls is there.
static func fits(ground: Object) -> bool:
	return ["plan_stroke", "unplan_stroke", "nest_lip", "plan_lip_nest", "blocked_at"].all(func(what: String) -> bool: return ground.has_method(what)) \
		and "strokes" in ground and ground.get("runs") != null and "half" in ground \
		and [BRUSH, LINES, BUNKER, STANCE].all(func(path: String) -> bool: return ResourceLoader.exists(path))


## Marks it where it fits, facing this way. The road is the one his trucks take.
func lay(cmd: Variant, team: int, at: Vector2, way: Vector2, road: PackedVector2Array, now: float) -> bool:
	var ground: Variant = cmd.game.trench
	var brush: Object = load(BRUSH)
	var lines: Object = load(LINES)
	var beside := way.orthogonal()
	if not _is_off_road(road, [at, at - beside * LONG_M * 0.5, at + beside * LONG_M * 0.5, at + way * BAY_M - beside * HALF_M, at + way * BAY_M + beside * HALF_M]):
		return false
	var line: PackedVector2Array = brush.resample(PackedVector2Array([at - beside * LONG_M * 0.5, at + beside * LONG_M * 0.5]), brush.STEP)
	if not brush.all_ok(brush.check_line(brush.dense(line), lines.Kind.FIRE, ground, ground.runs, ground.half)):
		return false
	var price: float = load(SETTINGS).cost(load(TOOLS).Tool.TRENCH) * 5.0
	if price > 0.0 and not cmd.net.spend(team, price):
		return false
	_trench = ground.plan_stroke(line, lines.Kind.FIRE, way, team)
	_middle = at
	_way = way
	_since = now
	for off in PITS:
		var pit := at + beside * off.x + way * off.y
		if _is_off_road(road, [pit]) and not ground.blocked_at(_deep(pit), lines.PIT_R) and maxf(absf(pit.x), absf(pit.y)) < ground.half - brush.EDGE \
				and ground.runs.sdf(pit.x, pit.y) > PIT_APART_M:
			_pit = pit
			_hole = ground.plan_stroke(brush.pit_ring(pit), lines.Kind.PIT, way, team)
			break
	return _trench != 0


## In a loaded match it is there already: the straight trench of this length that faces the entrance, and what is at it.
func finds(cmd: Variant, team: int, base: Vector2, ahead: Vector2, now: float) -> void:
	var ground: Variant = cmd.game.trench
	var kinds: Dictionary = load(LINES).Kind
	for id: int in ground.strokes:
		var one: Variant = ground.strokes[id]
		if one.team == team and one.kind == kinds.FIRE and one.line.size() > 1 and absf(one.line[0].distance_to(one.line[-1]) - LONG_M) < 0.2:
			var at: Vector2 = (one.line[0] + one.line[-1]) * 0.5
			if at.distance_to(base) <= HERE_M and one.front.dot(ahead) > 0.0:
				_trench = id
				_middle = at
				_way = one.front
				_since = now
	if _trench == 0:
		return
	for id: int in ground.strokes:
		var one: Variant = ground.strokes[id]
		if one.team == team and one.kind == kinds.PIT:
			var at := Vector2.ZERO
			for point: Vector2 in one.line:
				at += point / one.line.size()
			for off in PITS:
				if at.distance_to(_middle + _way.orthogonal() * off.x + _way * off.y) < 1.0:
					_hole = id
					_pit = at
	for bunker: Variant in cmd.game.bunkers:
		if is_instance_valid(bunker) and bunker.team == team and not bunker.fallen and _flat(bunker.centre).distance_to(_middle) <= LONG_M * 0.5:
			_bunker = bunker.get_instance_id()
			_had_bunker = true


func is_laid() -> bool:
	return _trench != 0


## Where somebody has to dig: the trench or its pit, or INF.
func to_dig(cmd: Variant, now: float) -> Vector3:
	var open := [_trench, _hole].filter(func(id: int) -> bool: return _is_open(cmd, id))
	if open.is_empty():
		return Vector3.INF
	if now - _since < DIG_S:
		return _deep(_middle)
	call_off(cmd)
	return Vector3.INF


## Whoever dug is gone, or there was fighting for too long.
func call_off(cmd: Variant) -> void:
	for id: int in [_trench, _hole]:
		if _is_open(cmd, id):
			cmd.game.trench.unplan_stroke(id)
	var bunker: Variant = _built()
	if bunker != null and not bunker.built:
		cmd.net.credit(bunker.team, _paid * (1.0 - cmd.game.trench.works.get(bunker.site_cell, {}).get("done", 0.0)))
		bunker.demolish()
		cmd.game.bunkers.erase(bunker)
		bunker.queue_free()


func is_dug(cmd: Variant) -> bool:
	return _is_dug(cmd, _trench)


## Where the gun goes, as the game names it, or {}.
func gun(cmd: Variant, team: int) -> Dictionary:
	if not is_dug(cmd):
		return {}
	for half: float in [1.0, -1.0]:
		var site: Dictionary = cmd.game.trench.nest_lip(_deep(_half(half)), team, _deep(_way))
		if site.get("ok", false) and _flat(site.out).dot(_way) >= FACES:
			_gun_half = half
			return site
	return {}


## Whether the gun that stands here belongs to it.
func takes(at: Vector3) -> bool:
	var off := _flat(at) - _middle
	if _trench == 0 or off.length() > BAY_M + HALF_M:
		return false
	_gun_half = 1.0 if off.dot(_way.orthogonal()) >= 0.0 else -1.0
	return true


## Ordered once in a match. What there is to say, or "".
func orders_bunker(cmd: Variant, team: int, spare: float, now: float) -> String:
	if _had_bunker or not is_dug(cmd) or _gun_half == 0.0:
		return ""
	var price: float = load(SETTINGS).cost(load(TOOLS).Tool.BUNKER)
	if cmd.net.balance(team) < price + spare:
		return ""
	_had_bunker = true
	var fit: Dictionary = load(BUNKER).fit(cmd.game, _deep(_half(-_gun_half)), team)
	if not fit.ok:
		return "no bunker over the trench behind his headquarters: " + fit.why.to_lower()
	if not cmd.net.spend(team, price):
		_had_bunker = false
		return ""
	var bunker: Variant = cmd.game.build_bunker(fit, team)
	if bunker == null:
		cmd.net.credit(team, price)
		return "no bunker over the trench behind his headquarters: refused"
	_bunker = bunker.get_instance_id()
	_paid = price
	_since = now
	# So does the game with what a player tells certain men to build.
	if cmd.game.trench.works.has(bunker.site_cell):
		cmd.game.trench.works[bunker.site_cell].meta["chosen"] = true
	return "a bunker for %d men over the trench behind his headquarters, at (%.0f, %.0f): the guards who aren't at a gun build it" % [fit.n, bunker.centre.x, bunker.centre.z]


## Where the bunker is to be built, or INF.
func to_build(cmd: Variant, now: float) -> Vector3:
	var bunker: Variant = _built()
	if bunker == null or bunker.built or not cmd.game.trench.works.has(bunker.site_cell):
		return Vector3.INF
	if now - _since >= BUILD_S and cmd.game.trench.works[bunker.site_cell].crew.is_empty():
		call_off(cmd)
		return Vector3.INF
	return cmd.game.trench.centre_of(bunker.site_cell)


## Where the guard with the rocket launcher waits: at the bunker's middle opening, before that in the trench, or INF.
func post(cmd: Variant) -> Vector3:
	var slot: Variant = _slot()
	return slot.position if slot != null else _deep(_half(-_gun_half if _gun_half != 0.0 else -1.0)) if is_dug(cmd) else Vector3.INF


func pit(cmd: Variant) -> Vector3:
	return _deep(_pit) if _is_dug(cmd, _hole) else Vector3.INF


## Sends him there. At an opening he needs the order that goes with it.
func sends(cmd: Variant, man: Variant, metres: float) -> void:
	var slot: Variant = _slot()
	if slot == null:
		man.take_order(post(cmd), null, metres, true)
		return
	if is_instance_valid(slot.reserved_by) and slot.reserved_by != man.body:
		slot.reserved_by = null
	man.hold_building(_built(), slot.position, slot, true, metres)


func is_inside(man: Variant) -> bool:
	return _slot() == null or has_inside(man)


## Whether he has a place in the bunker, by the game's rule or by ours.
func has_inside(man: Variant) -> bool:
	return _built() != null and is_same(man.get("order_house"), _built())


## The openings count as taken by one of the guards. While there is fighting others may have them, but the middle one is his.
func keeps_free(guard: Variant, holder: Variant, fighting: bool) -> void:
	var middle: Variant = _slot()
	if middle == null or holder == null:
		return
	var bunker: Variant = _built()
	_holder = holder
	for slot: Variant in bunker.embrasures():
		var by: Variant = slot.reserved_by if is_instance_valid(slot.reserved_by) else null
		if by == null or by.get("dead") == true:
			if not fighting or slot == middle:
				slot.reserved_by = holder
		elif by == holder:
			if fighting and slot != middle and not _is_at(by, slot):
				slot.reserved_by = null
		elif not fighting and (guard == null or by != guard.body):
			if by.get("brain") != null and has_inside(by.brain):
				by.brain.clear_order(true)
			slot.reserved_by = holder


## The openings are anybody's again.
func frees() -> void:
	var bunker: Variant = _built()
	for slot: Variant in bunker.embrasures() if bunker != null and bunker.built else []:
		if is_instance_valid(slot.reserved_by) and is_instance_valid(_holder) and slot.reserved_by == _holder and not _is_at(_holder, slot):
			slot.reserved_by = null


## He in whose name they are taken may fight from one of them himself.
func _is_at(body: Variant, slot: Variant) -> bool:
	return body.get("brain") != null and has_inside(body.brain) and _flat(body.brain.order_at).distance_to(_flat(slot.position)) < 0.5


## In the pit he sees no aircraft unless he stands.
static func stands(man: Variant, up: bool) -> void:
	var stance: Object = load(STANCE)
	stance.set_posture(man, stance.Posture.STAND if up else stance.Posture.AUTO)


func _slot() -> Variant:
	var bunker: Variant = _built()
	var slots: Array = bunker.embrasures() if bunker != null and bunker.built else []
	return slots[slots.size() / 2] if not slots.is_empty() else null


func _built() -> Variant:
	var bunker: Variant = instance_from_id(_bunker) if _bunker != 0 else null
	return bunker if is_instance_valid(bunker) and not bunker.fallen else null


func _is_open(cmd: Variant, id: int) -> bool:
	var one: Variant = cmd.game.trench.strokes.get(id)
	return one != null and one.dug_count() < one.spans.size()


func _is_dug(cmd: Variant, id: int) -> bool:
	var one: Variant = cmd.game.trench.strokes.get(id)
	return one != null and one.dug_count() == one.spans.size()


func _half(which: float) -> Vector2:
	return _middle + _way.orthogonal() * HALF_M * which


static func _is_off_road(road: PackedVector2Array, points: Array) -> bool:
	for i in road.size() - 1:
		for point: Vector2 in points:
			if Geometry2D.get_closest_point_to_segment(point, road[i], road[i + 1]).distance_to(point) < ROAD_M:
				return false
	return true


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


static func _deep(at: Vector2) -> Vector3:
	return Vector3(at.x, 0, at.y)
