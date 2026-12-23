extends RefCounted
## FUBAR's tanks and IFVs in his attacks on flags, whether fubarfor_assault.gd leads the men or not. fubarfor.gd,
## beside this file, runs it every second of the match, inside his own turn, after that part. What it remembers is
## in seat.tanks.
##
## When an attack goes in, the game at once sends its vehicles to some 46 m from the flag, and they don't wait
## for the men. In 17 recordings bots lost 9 tanks and carriers in front of held flags: 4 in the 15 minutes they
## were within 75 m of one and well ahead of their men, and none in the 5 minutes they were that near and level
## with them.
##
## So his stand OFF_M from the flag, beside the men, so that nobody is in the other's fire. A rocket man shoots at
## a vehicle that stands still from up to 90 m. In the recordings one would have been that near to a vehicle at
## 100 m from the flag in 15% of the time, at 75 m in 46%, and at 46 m in 74%. A tank's guns reach 115 m. By what
## fell to vehicles in the recordings, a tank kills a fifth less from 100 m than from 75, and an IFV two fifths.
##
## The game keeps a place for each vehicle of an attack, and drives it there every turn. This part only writes
## another place there, with a MARK. That is saved with a match, and so are places that nobody needs any more:
## with the mark, they are found and removed.

const FORCE := "res://scripts/logistics/rts_force.gd"
const ASSAULT := "user://mods/fubar/fubarfor_assault.gd"
const STUCK := "user://mods/fubar/fubarfor_stuck.gd"

const MARK := "fubar"

const OFF_M := 100.0
## Vehicles stand this far from each other, and this far beside the line from a man's place to the flag.
const ABREAST_M := 14.0
const CLEAR_M := 5.0
## He looks for such a place on both sides of the men, in steps of STEP_DEG. Free ground counts this near it.
const STEP_DEG := 3.0
const STEPS := 20
const ROOM_M := 8.0


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("tanks"):
		seat.tanks = {"on": {}, "took_part": 0, "lost": 0}
	var on: Dictionary = seat.tanks.on
	var attacks := _attacks(seat)
	for index: int in on.keys():
		if not attacks.has(index):
			_finish(seat, on[index], now)
			on.erase(index)
	var placed := {}
	for index: int in attacks:
		if not on.has(index):
			on[index] = {"flag": attacks[index].flag, "hulls": {}, "places": {}, "closest": INF}
		_lead(seat, on[index], attacks[index].groups, placed)
	_clear(seat, placed)
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("tanks", {"on": {}, "took_part": 0, "lost": 0})
	var now: Array = his.on.values().filter(func(mine: Dictionary) -> bool: return not mine.hulls.is_empty())
	if his.took_part == 0 and now.is_empty():
		return ""
	var out := "vehicles in attacks on flags: %d before, lost %d" % [his.took_part, his.lost]
	for mine: Dictionary in now:
		out += ", now %d at %s" % [mine.hulls.size() - _lost(mine), mine.flag.letter]
	return out


## The game places them again when the seat isn't his any more.
func give_back(seat: Dictionary) -> void:
	if seat.has("tanks"):
		seat.tanks.on.clear()
		_clear(seat, {})


## His attacks that have gone in on a flag, by flag. Not a look at the enemy, an answer to an attack of theirs, nor
## men who arrive by air or in carriers.
func _attacks(seat: Dictionary) -> Dictionary:
	var out := {}
	var points: Variant = seat.cmd.net.points
	var force: Variant = seat.cmd.war.force
	var kinds: Script = load(FORCE)
	for g: Dictionary in [] if points == null else force._groups.get(force._k(seat.team), []):
		if g.phase != kinds.Phase.ATTACK or not g.get("hhour", false) or g.plan in [kinds.Plan.PROBE, kinds.Plan.AIRBORNE] \
				or g.has("answer") or g.has("rush") or g.target.get("kind") != "point":
			continue
		for flag: Variant in points.points:
			if flag.index == g.target.get("point") and flag.holder != seat.team:
				out.get_or_add(flag.index, {"flag": flag, "groups": []}).groups.append(g)
	return out


## The vehicles in the attacks on one flag. Notes in placed which of them have a place of his, by attack.
func _lead(seat: Dictionary, mine: Dictionary, groups: Array, placed: Dictionary) -> void:
	for g: Dictionary in groups:
		# If the game thinks that nearly nobody holds the flag, they go straight there.
		if g.get("weak", false):
			continue
		placed[g.id] = {}
		for v: Variant in g.hulls:
			if not _fights(seat, v):
				continue
			var id: int = v.get_instance_id()
			mine.hulls[id] = v
			if not mine.places.has(id):
				mine.places[id] = _beside(seat, mine, groups, v)
			g.posts[id] = {"k": "atk@%d,%d" % [roundi(g.target.at.x), roundi(g.target.at.z)], "at": mine.places[id], MARK: true}
			placed[g.id][id] = true
			mine.closest = minf(mine.closest, _apart(v.global_position, mine.flag.at))


## Not those that fetch men or have some aboard.
func _fights(seat: Dictionary, v: Variant) -> bool:
	return _is_up(v) and not v.tracks_dead and (v.is_tank() or v.is_ifv()) and not seat.cmd.armour.busy(v) \
		and (v.bay == null or v.bay.aboard() == 0)


## A place for this vehicle on the side of his men, as near to their middle as it can be without being in their
## way. If there is none, in their way. Without any men, on the side where it is.
func _beside(seat: Dictionary, mine: Dictionary, groups: Array, v: Variant) -> Vector3:
	var flag_at: Vector3 = mine.flag.at
	var force: Variant = seat.cmd.war.force
	var stuck: Script = load(STUCK)
	var map: Variant = seat.cmd.game.map
	var men := _where_the_men_are(seat, mine.flag, groups)
	var middle: Vector3 = v.global_position if men.is_empty() \
		else men.reduce(func(sum: Vector3, at: Vector3) -> Vector3: return sum + at) / men.size()
	var first := _bearing(flag_at, middle)
	var side := -1.0 if angle_difference(first, _bearing(flag_at, v.global_position)) < 0.0 else 1.0
	var others: Array = mine.places.keys().filter(func(id: int) -> bool: return _is_up(mine.hulls[id])).map(
		func(id: int) -> Vector3: return mine.places[id])
	var here: int = stuck.ground(map, v.global_position)
	var in_the_way := Vector3.INF
	for i in 2 * STEPS + 1:
		var turn := deg_to_rad(STEP_DEG) * ceili(i / 2.0) * (side if i % 2 == 1 else -side)
		var spot := flag_at + Vector3(OFF_M, 0, 0).rotated(Vector3.DOWN, first + turn)
		var at: Vector3 = force._free_vehicle(spot)
		if _apart(at, spot) > ROOM_M or others.any(func(other: Vector3) -> bool: return _apart(other, at) < ABREAST_M) \
				or stuck.ground(map, at) != here:
			continue
		if men.all(func(man_at: Vector3) -> bool:
				return absf(angle_difference(_bearing(flag_at, man_at), _bearing(flag_at, at))) * _apart(at, flag_at) >= CLEAR_M):
			return at
		if in_the_way == Vector3.INF:
			in_the_way = at
	return in_the_way if in_the_way != Vector3.INF \
		else force._free_vehicle(flag_at + Vector3(OFF_M, 0, 0).rotated(Vector3.DOWN, first))


## The places that fubarfor_assault.gd has given the men near the flag, and where the others are.
func _where_the_men_are(seat: Dictionary, flag: Variant, groups: Array) -> Array:
	var out := []
	var orders: Dictionary = seat.get("assaults", {}).get("on", {}).get(flag.index, {}).get("orders", {})
	for g: Dictionary in groups:
		for sq: Variant in g.get("secs", []):
			for man: Variant in sq.alive() if is_instance_valid(sq) else []:
				var order: Dictionary = orders.get(man.get_instance_id(), {"at": Vector3.INF, "onto": false})
				if _apart(man.body.global_position, flag.at) <= load(ASSAULT).REACH_M:
					out.append(man.body.global_position if order.onto or order.at == Vector3.INF else order.at)
	return out


## Removes his places from all attacks but these, and the game sets its own again.
func _clear(seat: Dictionary, placed: Dictionary) -> void:
	var force: Variant = seat.cmd.war.force
	for g: Dictionary in force._groups.get(force._k(seat.team), []):
		var posts: Dictionary = g.get("posts", {})
		for id: Variant in posts.keys():
			if posts[id] is Dictionary and posts[id].has(MARK) and not placed.get(g.id, {}).has(id):
				posts.erase(id)


func _finish(seat: Dictionary, mine: Dictionary, now: float) -> void:
	if mine.hulls.is_empty():
		return
	var lost := _lost(mine)
	seat.tanks.took_part += mine.hulls.size()
	seat.tanks.lost += lost
	print("[fubarfor] %d:%02d side %d: attack on %s: %d vehicles with a place, the nearest %.0f m from the flag, %d lost" % [
		int(now) / 60, int(now) % 60, seat.team, mine.flag.letter, mine.hulls.size(), mine.closest, lost])


static func _lost(mine: Dictionary) -> int:
	return mine.hulls.values().filter(func(v: Variant) -> bool: return not _is_up(v)).size()


static func _is_up(v: Variant) -> bool:
	return is_instance_valid(v) and not v.dead


static func _bearing(from: Vector3, to: Vector3) -> float:
	return atan2(to.z - from.z, to.x - from.x)


static func _apart(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
