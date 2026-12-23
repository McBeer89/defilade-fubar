extends RefCounted
## FUBAR's diggers keep away from enemy vehicles. fubarfor.gd, beside this file, runs it every
## second of the match, inside his own turn. What it remembers is in seat.diggers.
##
## The game sends a digger wherever there is work, however near the enemy. In one match four
## generals lost eight, each to a vehicle, and one side then had none for seven minutes. The game
## has a rule of its own against this, but it is off, starts only when one is lost, and is for all.

const DIGGERS := "res://scripts/logistics/rts_digger.gd"
const ESTIMATOR := "res://scripts/logistics/rts_estimator.gd"
const BOTS := "res://scripts/logistics/rts_seat.gd"

## He drives off when a vehicle he knows of is this near. In that match this gave at least ten
## seconds before each loss, for 13% of the diggers' time. At 200 m, half had eight at most.
const NEAR := 250.0
## A vehicle not seen for this long may be anywhere.
const FRESH_S := 30.0
## This near a base he is there, or on his way there.
const THERE := 40.0
## The digger's own work may turn him round, and so may the game, for a base party. Then he is sent
## back again, but no sooner than this after the last time.
const AGAIN_S := 5.0


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("diggers"):
		seat.diggers = {"to": {}, "times": 0, "vehicles": []}
	var enemies := _known_vehicles(seat)
	seat.diggers.vehicles = enemies
	var to := {}
	for digger: Variant in load(DIGGERS).own_diggers(seat.cmd, seat.team):
		var here: Vector3 = digger.global_position
		var danger := _nearest(enemies, here)
		if _flat(danger, here) > NEAR:
			continue
		var refuge: Variant = _refuge(seat, here, danger, enemies)
		if refuge == null or _flat(refuge, here) <= THERE:
			continue
		var id: int = digger.get_instance_id()
		var last: Dictionary = seat.diggers.to.get(id, {})
		if not last.is_empty() and (_flat(digger.dest, refuge) <= THERE or now - last.at < AGAIN_S):
			to[id] = last
			continue
		to[id] = {"at": now}
		digger.order_to(refuge)
		if last.is_empty():
			seat.diggers.times += 1
			print("[fubarfor] %d:%02d side %d: his digger at (%.0f, %.0f) drives off, a vehicle is %.0f m away" % [
				int(now) / 60, int(now) % 60, seat.team, here.x, here.z, _flat(danger, here)])
	seat.diggers.to = to
	return true


func line(seat: Dictionary) -> String:
	var times: int = seat.get("diggers", {}).get("times", 0)
	return "diggers drove off %d times" % times if times > 0 else ""


## His economy sends no digger that is on the run, and none to a spot near these vehicles.
func give_back(seat: Dictionary) -> void:
	if seat.has("diggers"):
		seat.diggers.to = {}
		seat.diggers.vehicles = []


## Where he has just seen a vehicle that would shoot at a digger. Artillery isn't one.
func _known_vehicles(seat: Dictionary) -> Array:
	var picture: Variant = seat.cmd._pic(seat.team)
	var estimator: Script = load(ESTIMATOR)
	var shooting := [estimator.Role.TANK, estimator.Role.IFV, estimator.Role.TECH, estimator.Role.AIR]
	return picture.hull_list().filter(func(hull: Dictionary) -> bool:
		return picture._now() - hull.when <= FRESH_S and estimator.role_of_hull(hull.kind) in shooting).map(
			func(hull: Dictionary) -> Vector3: return hull.at)


## His nearest base that is farther from every enemy vehicle than NEAR, and not past the one that
## threatens the digger. Or null, and then he stays where he is.
func _refuge(seat: Dictionary, here: Vector3, danger: Vector3, enemies: Array) -> Variant:
	var best: Variant = null
	for base: Variant in seat.cmd.net.fobs:
		if not is_instance_valid(base) or base.team != seat.team or not base.built or base.hp <= 0.0 \
				or (seat.force >= 0 and load(BOTS).seat_of(base) != seat.force):
			continue
		var at: Vector3 = base.global_position
		if _flat(_nearest(enemies, at), at) <= NEAR or _flat(danger, at) < _flat(here, at):
			continue
		if best == null or _flat(at, here) < _flat(best, here):
			best = at
	return best


func _nearest(places: Array, to: Vector3) -> Vector3:
	var best := Vector3.INF
	for at: Vector3 in places:
		if best == Vector3.INF or _flat(at, to) < _flat(best, to):
			best = at
	return best


func _flat(a: Vector3, b: Vector3) -> float:
	return INF if a == Vector3.INF else Vector2(a.x - b.x, a.z - b.z).length()
