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
## half a minute, with no enemy in sight.

## How far off it looks for other ground, each time all round. An attack has gathered when its men are
## within 45 m of the place, and the game's own places lie up to 20 m from that.
const OFF: Array[float] = [12.0, 24.0, 36.0, 48.0]
const ALL_ROUND := 8
## A squad stands still when it has moved less than STILL metres in STILL_S seconds, and has at least
## TO_GO metres to go.
const STILL := 5.0
const STILL_S := 30.0
const TO_GO := 60.0


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("stuck"):
		seat.stuck = {"instead": {}, "moved": 0, "still": {}, "stood": 0}
	var war: Variant = seat.cmd.war
	var still := {}
	for g: Dictionary in war.force._groups.get(war.force._k(seat.team), []):
		for sq: Variant in g.secs:
			if not is_instance_valid(sq) or sq.alive().is_empty():
				continue
			var id: int = sq.get_instance_id()
			# The game keeps the places on the way in the attack, and those round an undefended target here.
			for places: Dictionary in [g.posts, war._posts.get(seat.team, {})]:
				if places.has(id):
					places[id].at = _instead(seat, g, sq, places[id].at, now)
			still[id] = _watch(seat, g, sq, now)
	seat.stuck.still = still
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("stuck", {})
	if his.get("moved", 0) + his.get("stood", 0) == 0:
		return ""
	return "places in his attacks that nobody could walk to: %d, squads that stood still on their way: %d" % [
		his.moved, his.stood]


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


## Returns where the squad stands, since when, and whether that is in the log.
func _watch(seat: Dictionary, g: Dictionary, sq: Variant, now: float) -> Array:
	var at: Vector3 = sq.centre()
	var was: Array = seat.stuck.still.get(sq.get_instance_id(), [at, now, false])
	if sq.in_contact() or _apart(at, was[0]) >= STILL or _apart(at, sq.cmd_at) < TO_GO:
		return [at, now, false]
	if not was[2] and now - was[1] >= STILL_S:
		was[2] = true
		seat.stuck.stood += 1
		_say(seat, g, now, "stands still at %s, on its way to %s" % [_name(at), _name(sq.cmd_at)])
	return was


func _say(seat: Dictionary, g: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: a squad of F%d %s" % [int(now) / 60, int(now) % 60, seat.team, g.id, what])


func _name(at: Vector3) -> String:
	return "(%.0f, %.0f)" % [at.x, at.z]


func _apart(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
