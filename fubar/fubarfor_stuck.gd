extends RefCounted
## Squads of FUBAR's attacks that stand still on their way. fubarfor.gd, beside this file, runs it
## every second of the match, inside his own turn. What it remembers is in seat.stuck.
##
## For every place in an attack the game takes the nearest free ground, and doesn't ask whether
## anybody can walk there. A squad that finds no way stands still for as long as it is sent there. In
## one match nobody ever got nearer than 26 m to the place where a raid was to gather. Five squads
## with 25 men stood about for a minute, until the raid was called off.
##
## The game's map knows which ground hangs together, and ECHELON asks it before he leads somebody
## anywhere. So this asks it about each place that the game has noted for a squad of his attacks. One
## that the squad can't reach moves to ground nearby that it can, on the side where the attack gathers.
## The game goes by its note.
##
## There may be other reasons. So this also prints a line for a squad that stands still on its way for
## half a minute, with no enemy in sight. In 53 of 94 such cases on 23 December nobody was within 40 m of the
## squad's middle, so the line says where its men are.
##
## And it sends an attack home that gets nowhere, because the game lets him have two out at a time and never ends one
## that is on its way. On 23 December five men kept one of the two places for 18 minutes and never came nearer than
## 700 m to their target. On 24 December eight men of an attack walked on alone, 300 m ahead, while the other twelve
## stood for six minutes. So it goes by where most of the men are.

const FORCE := "res://scripts/logistics/rts_force.gd"
const MASS := "user://mods/fubar/fubarfor_mass.gd"

## How far off it looks for other ground, each time all round. An attack has gathered when its men are
## within 45 m of the place, and the game's own places lie up to 20 m from that.
const OFF: Array[float] = [12.0, 24.0, 36.0, 48.0]
const ALL_ROUND := 8
## A squad stands still when it has moved less than STILL metres in STILL_S seconds, and has at least
## TO_GO metres to go.
const STILL := 5.0
const STILL_S := 30.0
const TO_GO := 60.0
## An attack that never had more men than SMALL goes home when it set off this long ago and nobody of it is
## within AT_TARGET of its target. In eight matches 17 such attacks took longer than that, one of them took
## something, and together they held a place for an hour after it.
const SMALL := 7
const SMALL_S := 360.0
const AT_TARGET := 150.0
## One of any size goes home when half its men are further off than AT_TARGET and haven't come NEARER metres closer for
## NEARER_S. A look or a small one gets no more than LESSER_S, unless it has walked WENT metres since, for example a
## long way round. The game may call it an attack already: as long as none of its squads is near the target, it is
## still on its way. In all recorded matches that was true of about 20 of his 123 attacks, most of which stood because
## of an enemy far off. They held a place for 73 of 551 minutes after it, and none came within 60 m of its target later.
const NEARER := 30.0
const NEARER_S := 240.0
const LESSER_S := 90.0
const WENT := 90.0


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("stuck"):
		seat.stuck = {"instead": {}, "moved": 0, "still": {}, "stood": 0, "out": {}, "home": 0}
	var war: Variant = seat.cmd.war
	var kinds: Script = load(FORCE)
	var still := {}
	var out := {}
	var nowhere: Array[Dictionary] = []
	var groups: Array = war.force._groups.get(war.force._k(seat.team), [])
	for g: Dictionary in groups:
		# How far each man's squad has to go.
		var ways: Array[float] = []
		var here := Vector3.ZERO
		for sq: Variant in g.secs:
			if not is_instance_valid(sq) or sq.alive().is_empty():
				continue
			for man: Variant in sq.alive():
				ways.append(_apart(sq.centre(), g.target.at))
				here += sq.centre()
			var id: int = sq.get_instance_id()
			# The game keeps the places on the way in the attack, and those round an undefended target here.
			for places: Dictionary in [g.posts, war._posts.get(seat.team, {})]:
				if places.has(id):
					places[id].at = _instead(seat, g, sq, places[id].at, now)
			still[id] = _watch(seat, g, sq, now)
		if g.phase == kinds.Phase.FORM:
			continue
		ways.sort()
		var men := ways.size()
		here /= maxi(men, 1)
		var first: float = ways[0] if men > 0 else INF
		var left: float = ways[(men - 1) / 2] if men > 0 else INF
		var his: Dictionary = seat.stuck.out.get(g.id, {"since": now, "men": 0, "to": g.target.at, "left": left, "came": now, "from": here})
		his.men = maxi(his.men, men)
		var on_way: bool = g.phase == kinds.Phase.MOVE or (g.phase == kinds.Phase.ATTACK and first > AT_TARGET)
		if not on_way or his.to != g.target.at or left <= his.left - NEARER:
			his.merge({"to": g.target.at, "left": left, "came": now, "from": here}, true)
		out[g.id] = his
		var on_foot: bool = g.get("hulls", []).is_empty()
		var is_small: bool = his.men <= SMALL and on_foot
		# Those who ride or fly may wait for that first.
		var is_lesser: bool = (is_small or (g.plan == kinds.Plan.PROBE and on_foot)) \
			and g.plan != kinds.Plan.AIRBORNE and not g.has("mounted") and _apart(here, his.from) < WENT
		var stands: bool = now - his.came >= (LESSER_S if is_lesser else NEARER_S) and left > AT_TARGET
		if (stands or (is_small and now - his.since >= SMALL_S and first > AT_TARGET)) and not _has_others(g, groups):
			nowhere.append(g)
			print("[fubarfor] %d:%02d side %d: F%d goes home, %d men who set off %d s ago, %s from %s, no nearer for %d s" % [
				int(now) / 60, int(now) % 60, seat.team, g.id, men, now - his.since,
				"%.0f m" % left if left < INF else "nowhere", _name(g.target.at), now - his.came])
	seat.stuck.still = still
	seat.stuck.out = out
	seat.stuck.home += nowhere.size()
	for g: Dictionary in nowhere:
		load(MASS).end(seat, g, "pulled back: it got nowhere")
	return true


## The game sends a larger attack in several groups with the same "op". One of them may wait for the others, so it stays
## as long as another one is out. In the match of 24 December, 21:52, ten men stood from 16:42 to the end, for the last
## four minutes as all that was left of such an attack.
func _has_others(g: Dictionary, groups: Array) -> bool:
	return g.get("op", 0) != 0 and groups.any(func(other: Dictionary) -> bool:
		return not is_same(other, g) and other.get("op", 0) == g.op)


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("stuck", {})
	if his.get("moved", 0) + his.get("stood", 0) + his.get("home", 0) == 0:
		return ""
	return "places in his attacks that nobody could walk to: %d, squads that stood still on their way: %d, attacks sent home that got nowhere: %d" % [
		his.moved, his.stood, his.home]


## Where to send the squad when the game wants it there. It asks once for each place.
func _instead(seat: Dictionary, g: Dictionary, sq: Variant, place: Vector3, now: float) -> Vector3:
	var known: Dictionary = seat.stuck.instead
	if not known.has(place):
		known[place] = _within_reach(seat, sq.centre(), place, g.assembly)
		if known[place] != place:
			seat.stuck.moved += 1
			_say(seat, g, now, "goes to %s, nobody can walk to %s" % [_name(known[place]), _name(place)])
	return known[place]


## The place itself if there is a way, or if no ground nearby has one.
func _within_reach(seat: Dictionary, from: Vector3, place: Vector3, gathers: Vector3) -> Vector3:
	var map: Variant = seat.cmd.game.map
	var here := ground(map, from)
	if here < 0 or ground(map, place) == here:
		return place
	for off: float in OFF:
		var best := place
		for i in ALL_ROUND:
			var at: Vector3 = seat.cmd.war.force._free(place + Vector3(off, 0, 0).rotated(Vector3.UP, TAU * i / ALL_ROUND))
			if ground(map, at) == here and (best == place or _apart(at, gathers) < _apart(best, gathers)):
				best = at
		if best != place:
			return best
	return place


## All ground that hangs together has one number, -1 is none that the map knows. Other parts ask this too.
static func ground(map: Variant, at: Vector3) -> int:
	if map == null or map._coarse_components.is_empty():
		return 0
	var cell: Vector2i = map._nearest_free_coarse(at)
	return map._comp_of(map._coarse_id(cell)) if cell.x >= 0 else -1


## Returns where the squad stands, since when, whether that is in the log, and where its men were at first.
func _watch(seat: Dictionary, g: Dictionary, sq: Variant, now: float) -> Array:
	var at: Vector3 = sq.centre()
	var was: Array = seat.stuck.still.get(sq.get_instance_id(), [at, now, false, _places(sq)])
	if sq.in_contact() or _apart(at, was[0]) >= STILL or _apart(at, sq.cmd_at) < TO_GO:
		return [at, now, false, _places(sq)]
	if not was[2] and now - was[1] >= STILL_S:
		was[2] = true
		seat.stuck.stood += 1
		_say(seat, g, now, "stands still at %s, on its way to %s: %s" % [_name(at), _name(sq.cmd_at), _how(sq, at, was[3])])
	return was


func _places(sq: Variant) -> Dictionary:
	var out := {}
	for man: Variant in sq.alive():
		out[man.get_instance_id()] = man.body.global_position
	return out


## How its men stand round its middle, and how many of them have gone anywhere since they were at these places.
func _how(sq: Variant, middle: Vector3, before: Dictionary) -> String:
	var places := _places(sq)
	var by_distance: Array = places.values()
	by_distance.sort_custom(func(a: Vector3, b: Vector3) -> bool: return _apart(a, middle) < _apart(b, middle))
	var walked: Array = places.keys().filter(func(id: int) -> bool:
		return _apart(places[id], before.get(id, places[id])) >= STILL)
	return "%d men, %.0f to %.0f m from there, the farthest at %s, %d of them walked" % [places.size(),
		_apart(by_distance[0], middle), _apart(by_distance[-1], middle), _name(by_distance[-1]), walked.size()]


func _say(seat: Dictionary, g: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: a squad of F%d %s" % [int(now) / 60, int(now) % 60, seat.team, g.id, what])


func _name(at: Vector3) -> String:
	return "(%.0f, %.0f)" % [at.x, at.z]


func _apart(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
