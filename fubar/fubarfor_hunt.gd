extends RefCounted
## FUBAR's hunts for tanks and carriers on foot. fubarfor.gd, beside this file, runs it every second of the
## match, inside his own turn. What it remembers is in seat.hunts.
##
## The game leaves each rocket man to himself: he fires at a vehicle that happens to come near him. In 20
## recorded matches one man alone within 120 m destroyed 8 of 45 tanks and carriers, three or more 15 of 23.
## And where the bots' men were outnumbered at the vehicle, they destroyed 1 of 29.
##
## A rocket does the same harm to all sides, times 1.5 from the side and times 3 from the rear, and a tank's
## front turns most of them away. So three to five men first go round it, each by himself, and then they all
## go in together. For that they get the order that a person gives with a click on the vehicle: walk up to 44 m
## from it, and fire as soon as there is a line.
##
## That order follows the vehicle wherever it is. Under fog he may not know that, so the men have it only
## while his side sees the vehicle. Without it they go to where it was last seen, and look.
##
## A man's order is saved with a match, but this part's memory isn't. So a mark says who is on a hunt, and
## when there is no memory of it, he goes back to his squad.

const BOTS := "res://scripts/logistics/rts_seat.gd"
const ODDS := "res://scripts/logistics/rts_estimator.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"
const VEHICLE := "res://scripts/vehicles/vehicle.gd"
const BRAIN := "res://scripts/ai/soldier_brain.gd"
const SQUAD := "res://scripts/ai/squad.gd"
const OPS := "res://scripts/logistics/rts_ops.gd"
const WORD := "res://scripts/ai/hull_word.gd"
const RETREAT := "res://scripts/ai/tactical_retreat.gd"
const ASSAULT := "user://mods/fubar/fubarfor_assault.gd"
const STUCK := "user://mods/fubar/fubarfor_stuck.gd"

const HUNTS := &"fubar_hunt"

const HUNTS_MOST := 2
const LEAST := 3
const MOST := 5
const NEAR_M := 400.0
## A squad of no more than this many men sends nobody.
const PAIR := 2
## His men from this near the vehicle count, as in his assaults.
const FIGHTS_M := 150.0

## How old his picture of the vehicle may be: for a new hunt and to attack it, and until he gives it up. The game
## looks where everything is every 3 s, and less often when it has much to do. A side sees a vehicle from 60 m, so
## on their way round it his men often don't. Replayed on 20 recorded matches, 28 of 93 hunts ended for that reason
## when he gave up after 15 s, and 55 fired. With 60 s and a look at the place 10 end that way, and 71 fire.
const SEEN_S := 7.0
const LOST_S := 60.0
## They go this near to where it was last seen, as with the game's order to attack.
const LOOK_M := 44.0

## They gather this far from it and this far off its nose, or further round, each in cover near his place if
## there is any. The game counts a hit as one on the side from 65 degrees, on the rear from 115.
const ROUND_M := 90.0
const ROUND_DEG := 100.0
const NEXT_DEG := 12.0
const TRIES := 8
const COVER_M := 7.0
const COVERS := 0.5
## Who is this near his place is there.
const THERE_M := 9.0
## Who is this far round and this near is ready, and so is whoever is near enough to fire.
const READY_DEG := 75.0
const READY_M := 110.0
const FIRES_M := 58.0
## New places only when the vehicle has moved or turned this much.
const MOVED_M := 20.0
const TURNED_DEG := 30.0

## They go in when all are ready, this long after the first one is, or after this long anyway.
const WAIT_S := 15.0
const WALK_S := 60.0

## Over: with fewer men than this, with less than this share of the enemies he knows of there, or after this
## long. Then nobody hunts that vehicle for a while.
const TOO_FEW := 2
const LOSING := 0.5
const HUNT_S := 150.0
const REST_S := 90.0

## A man who has lost his order gets it again, but not every second.
const AGAIN_S := 5.0
## An order this near his last one is still from this hunt: the game moves it by up to 14 m at a time.
const OURS_M := 15.0

const DESTROYED := "destroyed"
const GONE := "it left the map"
const LOST_SIGHT := "lost sight of it"
const NOT_THERE := "it was no longer there"
const FEW_LEFT := "too few men left"
const OUTNUMBERED := "outnumbered"
const TOO_LONG := "it took too long"
const NO_ROCKETS := "too few rocket men near"
const NO_CHANCE := "too many enemies there"


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("hunts"):
		seat.hunts = {"on": [], "rest": {}, "begun": 0, "destroyed": 0, "lost": 0, "off": {}, "hunted": {}, "left": {}}
		_free_left_behind(seat)
	var his: Dictionary = seat.hunts
	his.on = his.on.filter(func(hunt: Dictionary) -> bool: return _lead(seat, hunt, now))
	_look_for_one(seat, now)
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("hunts", {})
	if his.get("begun", 0) == 0 and his.get("left", {}).is_empty():
		return ""
	var out := "hunts for tanks and carriers: %d, destroyed %d, men lost %d" % [his.begun, his.destroyed, his.lost]
	if not his.off.is_empty():
		out += ", called off: %s" % ", ".join(his.off.keys().map(func(why: String) -> String:
			return "%s %d" % [why, his.off[why]]))
	for why: String in [NO_ROCKETS, NO_CHANCE]:
		var n: int = his.left.values().count(why)
		if n > 0:
			out += ", %d left alone: %s" % [n, why]
	for hunt: Dictionary in his.on:
		out += ", now %d men after a %s, %s" % [hunt.men.size(), hunt.name, "going in" if hunt.goes_in else "going round it"]
	return out


## The men go back to their squads when the seat isn't his any more.
func give_back(seat: Dictionary) -> void:
	for hunt: Dictionary in seat.get("hunts", {}).get("on", []):
		for man: Variant in hunt.men:
			_let_go(hunt, man)
	seat.erase("hunts")


## Whether this man is on a hunt. Other parts ask this before they give him an order.
static func is_hunting(seat: Dictionary, man: Variant) -> bool:
	return seat.get("hunts", {}).get("on", []).any(func(hunt: Dictionary) -> bool: return hunt.men.has(man))


# --- A new hunt ---

## The vehicle beside his road comes first, then the one whose third rocket man is nearest.
func _look_for_one(seat: Dictionary, now: float) -> void:
	var his: Dictionary = seat.hunts
	if his.on.size() == HUNTS_MOST:
		return
	var found := _vehicles(seat, now)
	if found.is_empty():
		return
	var free := _free_men(seat)
	var road: int = seat.get("alarm", {}).get("road", -1)
	for one: Dictionary in found:
		one.men = _nearest(seat, free, one.at)
		one.third = _apart(one.men[LEAST - 1].body.global_position, one.at) if one.men.size() >= LEAST else INF
		one.road = one.id == road
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.road if a.road != b.road else a.third < b.third)
	for one: Dictionary in found:
		if his.on.size() == HUNTS_MOST:
			break
		var men: Array = one.men.filter(func(man: Variant) -> bool: return not is_hunting(seat, man))
		var ours := _ours(seat, one.at, men)
		var theirs: int = load(ASSAULT).foes_known(seat, one.at, one.id)
		if men.size() < LEAST or ours < theirs:
			if not his.hunted.has(one.id):
				his.left[one.id] = NO_ROCKETS if men.size() < LEAST else NO_CHANCE
			continue
		_begin(seat, one, men, ours, theirs, now)


## The tanks and carriers that his side sees now. The game's order is not for vehicles with thin sides.
func _vehicles(seat: Dictionary, now: float) -> Array[Dictionary]:
	var cmd: Variant = seat.cmd
	var his: Dictionary = seat.hunts
	var roles: Dictionary = load(ODDS).Role
	var known: Dictionary = cmd.brain.intel._rec.get(seat.team, {})
	var out: Array[Dictionary] = []
	for id: int in known:
		var seen: Dictionary = known[id]
		if seen.kind != "hull" or seen.role not in [roles.TANK, roles.IFV] or cmd._now() - seen.t > SEEN_S \
				or now < his.rest.get(id, -INF) or his.on.any(func(hunt: Dictionary) -> bool: return hunt.id == id):
			continue
		var hull: Variant = instance_from_id(id) if is_instance_id_valid(id) else null
		if hull != null and not hull.dead and not load(WORD).soft(hull):
			out.append({"id": id, "hull": hull, "at": seen.pos})
	return out


## Those who can walk there, the nearest first.
func _nearest(seat: Dictionary, free: Array, at: Vector3) -> Array:
	var stuck: Script = load(STUCK)
	var map: Variant = seat.cmd.game.map
	var there: int = stuck.ground(map, at)
	var men := free.filter(func(man: Variant) -> bool:
		return _apart(man.body.global_position, at) <= NEAR_M and stuck.ground(map, man.body.global_position) == there)
	men.sort_custom(func(one: Variant, other: Variant) -> bool:
		return _apart(one.body.global_position, at) < _apart(other.body.global_position, at))
	return men.slice(0, MOST)


## The rocket men of his squads, and of his assaults until those go onto the flag.
func _free_men(seat: Dictionary) -> Array:
	var squads: Array = seat.cmd._my_squads(seat.team)
	for a: Dictionary in seat.get("assaults", {}).get("on", {}).values():
		if not a.goes_in:
			squads += a.squads.filter(func(sq: Variant) -> bool: return is_instance_valid(sq))
	var out := []
	for sq: Variant in squads:
		out += _men_of(seat, sq)
	return out


func _men_of(seat: Dictionary, sq: Variant) -> Array:
	var men: Array = sq.alive()
	if men.size() <= PAIR or not _may_go(seat, sq):
		return []
	return men.filter(func(man: Variant) -> bool:
		return _can_hunt(man) and not load(ASSAULT).is_busy(man) and not is_hunting(seat, man))


## Not a squad of the player's, one that falls back, or one that is out for something else: a raid, a base to
## found, an ambush. Nor one whose men get their places from the game, each man his own: at a flag every 2.5 s,
## beside a road and in a trench every 3 s. It doesn't ask whether a man has other orders, so he would run to
## and fro. And a flag's guard whose middle is too far off, hunters included, loses the flag as its job.
func _may_go(seat: Dictionary, sq: Variant) -> bool:
	var cmd: Variant = seat.cmd
	return not sq.player and not load(RETREAT).retreating(sq) and not _is_out(cmd, sq) \
		and not cmd.war.is_picket(seat.team, sq) and sq.cmd != load(SQUAD).Cmd.CAPTURE \
		and not cmd._plan.get(sq.get_instance_id(), {}).get("line", false)


## In an operation of the game's. Its own hunt for whoever is at his road doesn't count: that sends the whole squad
## straight at the vehicle, and leaves the orders of single men alone.
func _is_out(cmd: Variant, sq: Variant) -> bool:
	return cmd.ops._ops.values().any(func(ops: Array) -> bool:
		return ops.any(func(op: Dictionary) -> bool:
			return op.kind != load(OPS).Kind.HUNT and op.get("squads", []).has(sq)))


## A man with rockets who isn't at a gun, in a bunker or on his way to one, riding, digging or doing something
## for the player.
func _can_hunt(man: Variant) -> bool:
	return man.body.cls.kind == load(SOLDIER).Kind.ROCKET and man.body.has_rocket() and not man.suspended \
		and not man.build_ordered and not man.direct_on and man.body.on_gun == null and man.body.carrier == null \
		and man.order_house == null and not _walks_to_gun(man)


## He remembers the gun long after that. The gun knows who is on his way.
func _walks_to_gun(man: Variant) -> bool:
	return is_instance_valid(man.gun_walk) and is_same(man.gun_walk.walker, man.body)


## His fighting men near the vehicle, and the hunters who are on their way.
func _ours(seat: Dictionary, at: Vector3, men: Array) -> int:
	return load(ASSAULT).men_near(seat, at) + men.filter(func(man: Variant) -> bool:
		return _apart(man.body.global_position, at) > FIGHTS_M).size()


func _begin(seat: Dictionary, one: Dictionary, men: Array, ours: int, theirs: int, now: float) -> void:
	var his: Dictionary = seat.hunts
	var hunt := {"id": one.id, "hull": one.hull, "name": load(VEHICLE).KIND_NAME[one.hull.kind], "men": men,
		"ever": men.duplicate(), "at": one.at, "nose": _nose(one.hull), "age": 0.0, "places": {}, "placed": Vector3.INF,
		"placed_nose": Vector3.ZERO, "orders": {}, "when": {}, "began": now, "ready": -1.0, "goes_in": false, "there": now, "air": false}
	his.on.append(hunt)
	his.begun += 1
	his.hunted[one.id] = true
	his.left.erase(one.id)
	for man: Variant in men:
		man.set_meta(HUNTS, true)
	_say(seat, now, "hunt for a %s at (%.0f, %.0f)%s: %d rocket men, the third %.0f m away, %d men there against %d" % [hunt.name,
		one.at.x, one.at.z, " beside the road" if one.road else "", men.size(), one.third, ours, theirs])
	_lead(seat, hunt, now)


# --- One hunt ---

## False when it is over.
func _lead(seat: Dictionary, hunt: Dictionary, now: float) -> bool:
	_look_at_it(seat, hunt)
	for man: Variant in hunt.men.duplicate():
		if not _stays(seat, man):
			hunt.men.erase(man)
			_let_go(hunt, man)
	var why := _why_over(seat, hunt, now)
	if why != "":
		_finish(seat, hunt, why, now)
		return false
	_go_in_together(seat, hunt, now)
	if not hunt.goes_in:
		_spread_out(seat, hunt)
	for man: Variant in hunt.men:
		if load(ASSAULT).is_busy(man):
			continue
		if hunt.goes_in:
			_send_in(seat, hunt, man, now)
		else:
			_send_round(hunt, man, now)
	return true


## Where the vehicle is and where its nose points, as his side last saw it.
func _look_at_it(seat: Dictionary, hunt: Dictionary) -> void:
	var seen: Dictionary = seat.cmd.brain.intel._rec.get(seat.team, {}).get(hunt.id, {})
	hunt.age = seat.cmd._now() - seen.t if not seen.is_empty() else INF
	if not is_instance_valid(hunt.hull) or hunt.age > SEEN_S:
		return
	hunt.at = seen.pos
	hunt.nose = _nose(hunt.hull)
	hunt.air = hunt.air or seat.cmd.game.vehicles.any(func(v: Variant) -> bool:
		return is_instance_valid(v) and v.heli != null and not v.dead and _is_his(seat, v) \
			and is_same(v.heli.target_hull, hunt.hull))


## When his squad gets a job that needs him, he goes back.
func _stays(seat: Dictionary, man: Variant) -> bool:
	return not _is_down(man) and _can_hunt(man) and _may_go(seat, man.squad)


## Why it is over, or "".
func _why_over(seat: Dictionary, hunt: Dictionary, now: float) -> String:
	if not is_instance_valid(hunt.hull):
		return GONE
	if hunt.hull.dead:
		return DESTROYED
	if hunt.age > LOST_S:
		return LOST_SIGHT
	if _is_not_there(hunt, now):
		return NOT_THERE
	if hunt.men.size() < TOO_FEW:
		return FEW_LEFT
	if _ours(seat, hunt.at, hunt.men) < LOSING * load(ASSAULT).foes_known(seat, hunt.at, hunt.id):
		return OUTNUMBERED
	return TOO_LONG if now - hunt.began > HUNT_S else ""


## Whether all of them have stood where they would see it for as long as his picture may be old, and nobody did.
func _is_not_there(hunt: Dictionary, now: float) -> bool:
	if hunt.age <= SEEN_S or hunt.men.any(func(man: Variant) -> bool:
			return _apart(man.body.global_position, hunt.at) > FIRES_M):
		hunt.there = now
	return now - hunt.there > SEEN_S


func _go_in_together(seat: Dictionary, hunt: Dictionary, now: float) -> void:
	if hunt.goes_in:
		return
	var ready: int = hunt.men.filter(_is_ready.bind(hunt)).size()
	if ready == 0:
		hunt.ready = -1.0
	elif hunt.ready < 0.0:
		hunt.ready = now
	if ready == hunt.men.size() or (ready > 0 and now - hunt.ready >= WAIT_S) or now - hunt.began >= WALK_S:
		hunt.goes_in = true
		hunt.when.clear()
		_say(seat, now, "hunt for a %s: they go in after %.0f s, %d of %d men ready" % [hunt.name, now - hunt.began, ready,
			hunt.men.size()])


func _is_ready(man: Variant, hunt: Dictionary) -> bool:
	var off := _apart(man.body.global_position, hunt.at)
	return off <= FIRES_M or (off <= READY_M and absf(_bearing(hunt, man)) >= READY_DEG)


func _finish(seat: Dictionary, hunt: Dictionary, why: String, now: float) -> void:
	var his: Dictionary = seat.hunts
	var lost: int = hunt.ever.filter(_is_down).size()
	his.lost += lost
	if why == DESTROYED:
		his.destroyed += 1
	else:
		his.off[why] = his.off.get(why, 0) + 1
		his.rest[hunt.id] = now + REST_S
	_say(seat, now, "hunt for a %s: %s%s after %.0f s, %d of %d men lost%s" % [hunt.name, why,
		" by one of them" if why == DESTROYED and _was_them(hunt) else "", now - hunt.began, lost, hunt.ever.size(),
		", his helicopter was after it too" if hunt.air else ""])
	for man: Variant in hunt.men:
		_let_go(hunt, man)


## The game notes on a vehicle who hit it last.
func _was_them(hunt: Dictionary) -> bool:
	return is_instance_valid(hunt.hull.hit_by) and hunt.ever.any(func(man: Variant) -> bool:
		return is_instance_valid(man) and is_same(man.body, hunt.hull.hit_by))


# --- Each man's order ---

## Whoever is furthest round gets his place first. The ones who are ready stay where they are.
func _spread_out(seat: Dictionary, hunt: Dictionary) -> void:
	if hunt.age > SEEN_S or (_apart(hunt.at, hunt.placed) < MOVED_M \
			and hunt.nose.angle_to(hunt.placed_nose) < deg_to_rad(TURNED_DEG)):
		return
	hunt.placed = hunt.at
	hunt.placed_nose = hunt.nose
	hunt.places.clear()
	var men: Array = hunt.men.duplicate()
	men.sort_custom(func(one: Variant, other: Variant) -> bool:
		return absf(_bearing(hunt, one)) > absf(_bearing(hunt, other)))
	var taken: Array[float] = []
	for man: Variant in men:
		var bearing := _bearing(hunt, man)
		if _is_ready(man, hunt):
			taken.append(bearing)
			hunt.places[man.get_instance_id()] = [man.body.global_position, null]
			continue
		var side := 1.0 if bearing >= 0.0 else -1.0
		for i in TRIES:
			var want := side * (maxf(absf(bearing), ROUND_DEG) + i * NEXT_DEG)
			if taken.any(func(other: float) -> bool: return _between(want, other) < NEXT_DEG - 0.1):
				continue
			var place := _place(seat, hunt, man, want)
			if place[0] != Vector3.INF:
				taken.append(want)
				hunt.places[man.get_instance_id()] = place
				break


## [where, its cover or null], so many degrees off its nose. Without a place there, [Vector3.INF, null].
func _place(seat: Dictionary, hunt: Dictionary, man: Variant, degrees: float) -> Array:
	var game: Variant = seat.cmd.game
	var stuck: Script = load(STUCK)
	var spot: Vector3 = hunt.at + hunt.nose.rotated(Vector3.UP, deg_to_rad(degrees)) * ROUND_M
	var here: int = stuck.ground(game.map, man.body.global_position)
	var best := [Vector3.INF, null]
	var least := INF
	for cover: Variant in game.cover.near(spot, COVER_M, seat.team) if game.cover != null else []:
		var off := _apart(cover.position, spot)
		if off < least and off <= COVER_M and not cover.upper and cover.is_valid() and cover.is_free(man.body) \
				and cover.protection_from(hunt.at) >= COVERS \
				and stuck.ground(game.map, cover.position) == here:
			least = off
			best = [cover.position, cover]
	if best[1] == null:
		var open: Vector3 = seat.cmd.war.force._free(spot)
		if _apart(open, spot) <= COVER_M and stuck.ground(game.map, open) == here:
			best = [open, null]
	return best


## He runs there and doesn't stop to fight. Once he is there, it is an order like any other, and he may fire.
func _send_round(hunt: Dictionary, man: Variant, now: float) -> void:
	var id: int = man.get_instance_id()
	if not hunt.places.has(id):
		return
	var place: Array = hunt.places[id]
	if _apart(man.order_at, place[0]) < 1.0 \
			and (man.order_direct or _apart(man.body.global_position, place[0]) <= THERE_M):
		return
	# A new place goes out at once, the same one not every second.
	if _apart(hunt.orders.get(id, Vector3.INF), place[0]) < 1.0 and now - hunt.when[id] < AGAIN_S:
		return
	var cover: Variant = place[1]
	if cover != null and not (cover.is_valid() and cover.is_free(man.body)):
		cover = null
	man.take_order(place[0], cover, COVER_M, true, load(BRAIN).OrderKind.MOVE)
	hunt.orders[id] = place[0]
	hunt.when[id] = now


## The game's own order to attack a vehicle. A man who is still running to his place doesn't fire, so that order
## has to go first.
func _send_in(seat: Dictionary, hunt: Dictionary, man: Variant, now: float) -> void:
	var id: int = man.get_instance_id()
	var has_it := is_same(man.attack_hull, hunt.hull)
	if has_it:
		hunt.orders[id] = man.order_at
	if hunt.age > SEEN_S:
		if has_it:
			man.clear_attack()
		_look_there(seat, hunt, man)
		hunt.when.erase(id)
		return
	if (has_it and not man.order_direct) or now - hunt.when.get(id, -INF) < AGAIN_S:
		return
	if man.order_direct:
		man.take_order(man.body.global_position)
		hunt.orders[id] = man.order_at
	if man.attack(hunt.hull):
		load(WORD).given(man, hunt.hull)
	hunt.when[id] = now


## He goes on to where it was last seen, and may fire on the way. When that is no ground to stand on, he stays.
func _look_there(seat: Dictionary, hunt: Dictionary, man: Variant) -> void:
	var here: Vector3 = man.body.global_position
	var out: Vector3 = here - hunt.at
	out.y = 0.0
	if out.length() <= LOOK_M:
		return
	var want: Vector3 = hunt.at + out.normalized() * LOOK_M
	var spot: Vector3 = seat.cmd.war.force._free(want)
	var stuck: Script = load(STUCK)
	if _apart(spot, want) > COVER_M or stuck.ground(seat.cmd.game.map, spot) != stuck.ground(seat.cmd.game.map, here) \
			or _apart(man.order_at, spot) <= COVER_M:
		return
	man.take_order(spot)
	hunt.orders[man.get_instance_id()] = spot


## Back to his squad, unless he has got another order meanwhile.
func _let_go(hunt: Dictionary, man: Variant) -> void:
	if not is_instance_valid(man):
		return
	man.remove_meta(HUNTS)
	var last: Vector3 = hunt.orders.get(man.get_instance_id(), Vector3.INF)
	if man.build_ordered or man.order_house != null or _walks_to_gun(man):
		man.clear_attack()
	elif is_same(man.attack_hull, hunt.hull) or (man.has_order() and _apart(man.order_at, last) <= OURS_M):
		man.clear_order(true)


func _free_left_behind(seat: Dictionary) -> void:
	for sq: Variant in seat.cmd.game.squads:
		if not _is_his(seat, sq):
			continue
		for man: Variant in sq.alive():
			if man.has_meta(HUNTS):
				man.remove_meta(HUNTS)
				man.clear_order(true)


# --- Small things ---

## Degrees off its nose, to one side or the other.
func _bearing(hunt: Dictionary, man: Variant) -> float:
	var out: Vector3 = man.body.global_position - hunt.at
	out.y = 0.0
	return rad_to_deg(hunt.nose.signed_angle_to(out, Vector3.UP)) if out.length() > 0.1 else 180.0


static func _between(one: float, other: float) -> float:
	return absf(rad_to_deg(angle_difference(deg_to_rad(one), deg_to_rad(other))))


static func _nose(hull: Variant) -> Vector3:
	var nose: Vector3 = -hull.global_transform.basis.z
	nose.y = 0.0
	return nose.normalized() if nose.length() > 0.01 else Vector3.FORWARD


## Or a prisoner. The game removes the dead after a while.
func _is_down(man: Variant) -> bool:
	return not is_instance_valid(man) or not is_instance_valid(man.body) or man.body.dead or man.body.downed \
		or man.body.surrendered


func _is_his(seat: Dictionary, o: Variant) -> bool:
	return is_instance_valid(o) and o.team == seat.team and (seat.force < 0 or load(BOTS).seat_of(o) == seat.force)


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])


static func _apart(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
