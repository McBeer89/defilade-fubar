extends RefCounted
## FUBAR's ambush on foot at the enemy's supply road, one squad at a time. fubarfor.gd, beside this
## file, runs it every second of the match, inside his own turn. What it remembers is in seat.ambush.
##
## In 19 recorded matches the only men on foot who killed trucks were rocket soldiers. One within 60 m
## of the road with no enemy near him hit 21 of the 29 trucks that came by, and from farther off 6 of
## 72. But hardly anyone has tried it on the open road, so this is a trial: the log counts the trucks
## and the men it costs.
##
## A squad of three to five with a rocket goes when it has nothing to do, another one stays, and
## neither his flags nor an alarm nor an attack needs men. It lies beside a road that a person's map
## shows as well: the one from a base he knows of to the next, or to the gate.
##
## The game has a guard for its own roads, and it leads this squad as one. It would call that in after
## 90 s without danger, so while they lie there, this says every second that there is some. If this
## part ever stops, or the match is saved and loaded, they come home by themselves. The game sends out
## one such guard at most. So when his own road needs one, this squad gives up its place.

const BOTS := "res://scripts/logistics/rts_seat.gd"
const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const OPS := "res://scripts/logistics/rts_ops.gd"
const FORCE := "res://scripts/logistics/rts_force.gd"
const WATCH := "res://scripts/logistics/exp_base_watch.gd"
const POSTS := "user://mods/fubar/fubarfor_posts.gd"
const ESTIMATOR := "res://scripts/logistics/rts_estimator.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"
const VEHICLE := "res://scripts/vehicles/vehicle.gd"

const LEAST := 3
const MOST := 5
## With fewer bases than this he needs his men for the next one.
const BASES := 2
## How often he looks for a chance, and how long he waits after an ambush.
const LOOK_S := 10.0
const REST_S := 120.0
## How far they lie from the road, in metres. The game's rockets reach a vehicle from 11 to 58 m, and
## the squad spreads out over 7. The game also tries three fifths of this.
const OFF_M := 30.0
## The nearest that the place may be to an enemy base or the enemy's gate, to a flag, and to an enemy
## he knows of. On the way there, half of that is enough.
const BASE_M := 150.0
const FLAG_M := 120.0
const ENEMY_M := 120.0
## The farthest from his own bases and flags. Half of the quiet places in the recordings were within
## 580 m.
const FAR_M := 600.0
## A place loses half of its worth at this distance from the squad.
const HALF_AS_GOOD := 400.0
## He looks at the road every so many metres, and asks the game about this many of the best places.
const STEP_M := 40.0
const TRIES := 4
## After this many ambushes this near without a truck, he never lies there again.
const FAILURES := 2
const SAME_M := 150.0
## They come home after so long without a truck, when they haven't got there in so long, and when so
## many enemies are known this near.
const QUIET_S := 300.0
const WAY_S := 480.0
const CROWD := 3
const CROWD_M := 100.0
const FRESH_S := 15.0
## A truck comes by when his side sees it this near, and is lost there when it dies this near.
const BY_M := 60.0
const LOST_M := 100.0
const SEEN_S := 2.0
## Until this long after a vehicle was seen, he takes it to be there still.
const HULL_S := 60.0

const HOME_FIRST := "his own road needs a guard"


func run(seat: Dictionary, now: float) -> bool:
	if seat.cmd.ground == null:
		return true
	if not seat.has("ambush"):
		seat.ambush = {"out": {}, "roads": {}, "failed": [], "next": 0.0, "why": {}, "laid": 0, "there": 0,
			"by": 0, "hit": 0, "sent": 0, "lost": 0}
	var his: Dictionary = seat.ambush
	_learn_roads(seat)
	if not his.out.is_empty():
		_follow(seat, his.out, now)
	elif now >= his.next:
		his.next = now + LOOK_S
		var why := _set_out(seat, now)
		if why != "":
			his.why[why] = his.why.get(why, 0) + 1
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("ambush", {})
	if his.is_empty():
		return ""
	var now := "none"
	if not his.out.is_empty():
		now = "one waits there" if _is_there(his.out) else "one is on its way"
	var all := 0
	for n: int in his.why.values():
		all += n
	var whys: Array = his.why.keys()
	whys.sort_custom(func(a: String, b: String) -> bool: return his.why[a] > his.why[b])
	return "ambushes at their supply roads: %d, %d got there, trucks that came by: %d, lost there: %d, men lost: %d of %d; now: %s%s" % [
		his.laid, his.there, his.by, his.hit, his.lost, his.sent, now,
		"" if all == 0 else "; what stopped one: " + ", ".join(whys.slice(0, 4).map(func(why: String) -> String:
			return "%d%% %s" % [roundi(100.0 * his.why[why] / all), why]))]


# --- The roads he knows ---

## His map gets the road of a base when he knows both of its ends, and a new one only while his men
## see the base.
func _learn_roads(seat: Dictionary) -> void:
	var net: Variant = seat.cmd.net
	var picture: Variant = seat.cmd._pic(seat.team)
	var roads: Dictionary = seat.ambush.roads
	var known := _known_bases(seat)
	for id: int in roads.keys():
		if not known.has(id):
			roads.erase(id)
	for id: int in known:
		if roads.has(id) and picture._now() - picture.bases.get(id, {}).get("when", -INF) > SEEN_S:
			continue
		var link: Dictionary = net.links.get(id, {})
		var to: Variant = link.get("to")
		if typeof(to) != TYPE_NIL and (not is_instance_valid(to) or not known.has(to.get_instance_id())):
			continue
		var way := PackedVector3Array()
		for piece: Variant in link.get("roads", []):
			for end: Variant in [piece.a, piece.b]:
				var at := Vector3(end.x, 0.0, end.y)
				if way.is_empty() or _apart(way[-1], at) > 1.0:
					way.append(at)
		if way.size() > 1:
			roads[id] = {"to": 0 if typeof(to) == TYPE_NIL else to.get_instance_id(), "way": way}


## The enemy bases on his map that still stand: seen by soldiers, told to everyone at the start, or
## passed by his side's vehicles (fubarfor_strikes.gd). Each with where it is.
static func _known_bases(seat: Dictionary) -> Dictionary:
	var picture: Variant = seat.cmd._pic(seat.team)
	var out := {}
	for list: Dictionary in [picture.rule_bases, picture.bases, seat.get("strikes", {}).get("found", {})]:
		for id: int in list:
			var base: Variant = instance_from_id(id)
			if base != null and base.team != seat.team and base.hp > 0.0:
				out[id] = base.global_position
	return out


## How many of the bases he knows of get their trucks by each road.
func _traffic(roads: Dictionary) -> Dictionary:
	var out := {}
	for id: int in roads:
		var passed := {}
		var at := id
		while roads.has(at) and not passed.has(at):
			passed[at] = true
			out[at] = out.get(at, 0) + 1
			at = roads[at].to
	return out


# --- Setting out ---

## Sends a squad, or says what stops him.
func _set_out(seat: Dictionary, now: float) -> String:
	var cmd: Variant = seat.cmd
	if cmd.net.fobs.filter(func(base: Variant) -> bool: return _is_his_base(seat, base)).size() < BASES:
		return "fewer than two bases"
	if not seat.get("alarm", {}).get("on", {}).is_empty():
		return "an alarm"
	if not _running(seat).is_empty():
		return "another operation"
	if _attack_gathers(seat):
		return "an attack gathers"
	if cmd.war.points_short(seat.team) > 0:
		return "flags need men"
	if seat.ambush.roads.is_empty():
		return "no road known"
	var waiting := _waiting(seat)
	var able := waiting.filter(func(sq: Variant) -> bool:
		return sq.alive().size() <= MOST and _has_rocket(sq.alive()))
	if able.is_empty():
		return "no squad waits with 3 to 5 men and a rocket"
	if waiting.size() < 2:
		return "no other squad waits"
	if _own_road_in_danger(seat):
		return HOME_FIRST
	var place := _place(seat, able)
	if place.is_empty():
		return "no quiet place"
	_send(seat, place, now)
	return ""


func _is_his_base(seat: Dictionary, base: Variant) -> bool:
	return _owns(seat, base) and base.built and base.hp > 0.0


func _attack_gathers(seat: Dictionary) -> bool:
	var force: Variant = seat.cmd.war.force
	var forming: int = load(FORCE).Phase.FORM
	return force._groups.get(force._k(seat.team), []).any(func(g: Dictionary) -> bool:
		return g.phase == forming and not g.has("answer"))


## Where the game would post a guard on his own supply roads now.
func _own_road_in_danger(seat: Dictionary) -> bool:
	return not seat.cmd.ops._road_hot_spots(seat.team, load(OPS).GUARD_ARMOUR_R).is_empty()


## His squads with nothing to do, by the same rules as for an alarm (fubarfor_alarm.gd). Those at his flags in
## front stay there.
func _waiting(seat: Dictionary) -> Array:
	var cmd: Variant = seat.cmd
	var war: Variant = cmd.war
	var screen: int = load(COMMANDER).Task.SCREEN
	var guards: Array = load(WATCH)._keep.get(seat.team, {}).values()
	var riding: Array = [] if cmd.mounted == null else cmd.mounted.held(seat.team)
	return war._loose(cmd._my_squads(seat.team)).filter(func(sq: Variant) -> bool:
		return cmd._plan.get(sq.get_instance_id(), {}).get("task", -1) == screen and not sq.player \
			and not riding.has(sq) and not guards.has(sq.get_instance_id()) and not war._pad_crew.values().has(sq) \
			and not war.is_picket(seat.team, sq) and not war.force.holds_section(sq) \
			and not cmd.ops.holds_squad(sq) and not sq.in_contact() and not load(POSTS).is_in_front(seat, sq) \
			and sq.alive().filter(func(man: Variant) -> bool: return _fights(man.body)).size() >= LEAST)


## The best place that a squad can get to: where the most trucks should pass, and not far.
func _place(seat: Dictionary, squads: Array) -> Dictionary:
	var roads: Dictionary = seat.ambush.roads
	var traffic := _traffic(roads)
	var home := _own_places(seat)
	var risks := _risks(seat)
	var on_the_way := risks.filter(func(risk: Dictionary) -> bool: return not risk.his)
	var spots := []
	for id: int in roads:
		for at: Vector3 in _steps(roads[id].way):
			if risks.any(func(risk: Dictionary) -> bool: return _apart(risk.at, at) < risk.r) \
					or not home.any(func(his: Vector3) -> bool: return _apart(his, at) <= FAR_M) \
					or seat.ambush.failed.filter(func(was: Vector3) -> bool: return _apart(was, at) <= SAME_M).size() >= FAILURES:
				continue
			for sq: Variant in squads:
				var from: Vector3 = sq.centre()
				if not on_the_way.any(func(risk: Dictionary) -> bool: return _passes(from, at, risk.at) < risk.r / 2.0):
					spots.append({"sq": sq, "at": at, "way": roads[id].way, "bases": traffic[id],
						"worth": traffic[id] / (1.0 + _apart(from, at) / HALF_AS_GOOD)})
	spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.worth > b.worth)
	for spot: Dictionary in spots.slice(0, TRIES):
		var post: Dictionary = seat.cmd.ground.road_guard_post(spot.way, spot.at, spot.sq.centre(), seat.team, OFF_M)
		if not post.is_empty():
			spot.merge(post)
			return spot
	return {}


## Everything they keep away from, and how far.
func _risks(seat: Dictionary) -> Array:
	var cmd: Variant = seat.cmd
	var picture: Variant = cmd._pic(seat.team)
	var fighting := _fighting_roles()
	var out := [{"at": cmd._gate_of(cmd._enemy_of(seat.team)), "r": BASE_M, "his": false}]
	for at: Vector3 in _known_bases(seat).values():
		out.append({"at": at, "r": BASE_M, "his": false})
	if cmd.net.points != null:
		for flag: Variant in cmd.net.points.points:
			out.append({"at": flag.at, "r": FLAG_M, "his": flag.holder == seat.team})
	for man: Dictionary in picture.contact_list():
		out.append({"at": man.pos, "r": ENEMY_M, "his": false})
	for hull: Dictionary in picture.hull_list():
		if picture._now() - hull.when <= HULL_S and load(ESTIMATOR).role_of_hull(hull.kind) in fighting:
			out.append({"at": hull.at, "r": ENEMY_M, "his": false})
	return out


func _own_places(seat: Dictionary) -> Array:
	var out := []
	for base: Variant in seat.cmd.net.fobs:
		if _is_his_base(seat, base):
			out.append(base.global_position)
	if seat.cmd.net.points != null:
		for flag: Variant in seat.cmd.net.points.points:
			if flag.holder == seat.team:
				out.append(flag.at)
	return out


func _send(seat: Dictionary, place: Dictionary, now: float) -> void:
	var cmd: Variant = seat.cmd
	var his: Dictionary = seat.ambush
	# A saved match has this, so it is plain data.
	var op: Dictionary = cmd.ops._launch(seat.team, cmd.effective(seat.team), {"kind": load(OPS).Kind.ROAD_GUARD,
		"at": place.post, "watch": place.watch, "squads": [place.sq], "why": "an ambush at their supply road",
		"note": "ambush: a section goes to their supply road"})
	cmd.ops._ops[cmd.ops._k(seat.team)] = _running(seat) + [op]
	var men: int = place.sq.alive().size()
	his.out = {"op": op, "since": now, "there": -1.0, "truck": now, "men": men, "by": {}, "near": {}, "hit": 0,
		"look": now + LOOK_S}
	his.laid += 1
	his.sent += men
	_say(seat, now, "ambush: %d men go to their supply road at (%.0f, %.0f), %.0f m away, for the trucks of %d base%s" % [
		men, op.watch.x, op.watch.z, _apart(place.sq.centre(), op.at), place.bases, "" if place.bases == 1 else "s"])


# --- While they are out ---

func _follow(seat: Dictionary, out: Dictionary, now: float) -> void:
	var ops: Variant = seat.cmd.ops
	if out.there < 0.0 and _is_there(out):
		out.there = now
		out.truck = now
		seat.ambush.there += 1
		_say(seat, now, "ambush: they lie at the road after %.0f s" % (now - out.since))
	if out.there >= 0.0:
		_count_trucks(seat, out, now)
	var why := _over(seat, out, now)
	if why != "":
		_come_home(seat, out, why, now)
		return
	out.op.hot_t = ops._now()
	# The game posts them after four minutes wherever they are.
	if not _is_there(out):
		out.op.since = ops._now()


func _is_there(out: Dictionary) -> bool:
	return out.op.phase != load(OPS).Phase.GO


## A truck that dies here may have been hit by others. That is only for the log.
func _count_trucks(seat: Dictionary, out: Dictionary, now: float) -> void:
	var kinds: Dictionary = load(VEHICLE).Kind
	var trucks := [kinds.TRUCK, kinds.AMMO]
	var picture: Variant = seat.cmd._pic(seat.team)
	for hull: Dictionary in picture.hull_list():
		if hull.kind in trucks and picture._now() - hull.when <= SEEN_S and _apart(hull.at, out.op.watch) <= BY_M:
			out.truck = now
			if is_instance_valid(hull.v):
				out.by[hull.v.get_instance_id()] = true
	for truck: Variant in out.near.values():
		if is_instance_valid(truck) and truck.dead:
			out.hit += 1
	out.near = {}
	for v: Variant in seat.cmd.game.vehicles:
		if is_instance_valid(v) and v.team != seat.team and not v.dead and v.kind in trucks \
				and _apart(v.global_position, out.op.watch) <= LOST_M:
			out.near[v.get_instance_id()] = v


## Why they come home now, or "".
func _over(seat: Dictionary, out: Dictionary, now: float) -> String:
	if not _is_running(seat, out.op):
		return "the game took them back"
	var men: Array = seat.cmd.ops._op_men(out.op)
	if men.size() * 2 <= out.men:
		return "half of them are lost"
	if not _has_rocket(men):
		return "no rocket left"
	var enemies := _enemies_near(seat, out.op.at)
	if enemies >= CROWD:
		return "%d enemies near" % enemies
	if out.there < 0.0 and now - out.since > WAY_S:
		return "they never got there"
	if out.there >= 0.0 and now - out.truck > QUIET_S:
		return "no truck for five minutes"
	if now >= out.look:
		out.look = now + LOOK_S
		if _own_road_in_danger(seat):
			return HOME_FIRST
	return ""


func _enemies_near(seat: Dictionary, at: Vector3) -> int:
	var picture: Variant = seat.cmd._pic(seat.team)
	var fighting := _fighting_roles()
	return picture.contact_list().filter(func(man: Dictionary) -> bool:
		return man.age <= FRESH_S and _apart(man.pos, at) <= CROWD_M).size() \
		+ picture.hull_list().filter(func(hull: Dictionary) -> bool:
			return picture._now() - hull.when <= FRESH_S and _apart(hull.at, at) <= CROWD_M \
				and load(ESTIMATOR).role_of_hull(hull.kind) in fighting).size()


## The game gives a squad without an operation its next job.
func _come_home(seat: Dictionary, out: Dictionary, why: String, now: float) -> void:
	var ops: Variant = seat.cmd.ops
	var his: Dictionary = seat.ambush
	var men: Array = ops._op_men(out.op)
	if _is_running(seat, out.op):
		ops._guard_unpost(men)
		ops._ops[ops._k(seat.team)] = _running(seat).filter(func(op: Dictionary) -> bool: return not is_same(op, out.op))
	var lost: int = maxi(out.men - men.size(), 0)
	his.by += out.by.size()
	his.hit += out.hit
	his.lost += lost
	if out.hit == 0 and why != HOME_FIRST:
		his.failed.append(out.op.watch)
	his.next = now + REST_S
	his.out = {}
	_say(seat, now, "ambush at (%.0f, %.0f) is over: %s. %s, trucks that came by: %d, lost there: %d, men lost: %d of %d" % [
		out.op.watch.x, out.op.watch.z, why,
		"Never there" if out.there < 0.0 else "There for %.0f s" % (now - out.there), out.by.size(), out.hit, lost, out.men])


# --- Small things ---

func _running(seat: Dictionary) -> Array:
	return seat.cmd.ops._ops.get(seat.cmd.ops._k(seat.team), [])


func _is_running(seat: Dictionary, op: Dictionary) -> bool:
	return _running(seat).any(func(one: Dictionary) -> bool: return is_same(one, op))


func _has_rocket(men: Array) -> bool:
	var rocket: int = load(SOLDIER).Kind.ROCKET
	return men.any(func(man: Variant) -> bool:
		return man.body.cls != null and man.body.cls.kind == rocket and not man.body.downed and man.body.rockets > 0)


func _fights(soldier: Variant) -> bool:
	var kinds: Dictionary = load(SOLDIER).Kind
	return soldier.cls != null and not soldier.downed and soldier.cls.kind not in [kinds.MEDEVAC,
		kinds.PORTER, kinds.MORTAR, kinds.MORTAR_AMMO, kinds.DRONE, kinds.ENGINEER, kinds.CREW, kinds.MANPADS]


func _fighting_roles() -> Array:
	var roles: Dictionary = load(ESTIMATOR).Role
	return [roles.TANK, roles.IFV, roles.TECH]


## Places along a road, STEP_M apart.
func _steps(way: PackedVector3Array) -> Array:
	var out := []
	for i in way.size() - 1:
		var n := maxi(ceili(_apart(way[i], way[i + 1]) / STEP_M), 1)
		for k in n:
			out.append(way[i].lerp(way[i + 1], float(k) / n))
	return out


## How near the straight way comes to a place.
func _passes(from: Vector3, to: Vector3, place: Vector3) -> float:
	var at := _on_map(place)
	return at.distance_to(Geometry2D.get_closest_point_to_segment(at, _on_map(from), _on_map(to)))


func _apart(a: Vector3, b: Vector3) -> float:
	return _on_map(a).distance_to(_on_map(b))


func _on_map(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _owns(seat: Dictionary, o: Variant) -> bool:
	return is_instance_valid(o) and o.team == seat.team and (seat.force < 0 or load(BOTS).seat_of(o) == seat.force)


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])
