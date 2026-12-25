extends RefCounted
## FUBAR's trucks keep off a road where he has just lost two. fubarfor.gd, beside this file, runs it
## every second of the match, inside his own turn. What it remembers is in seat.trucks.
##
## After two losses near a road the game buys no new truck for it, but those he has drive on. In one
## match a tank beside the road shot eleven of his that way in four minutes, one after the other.
##
## So he closes the road. Trucks that haven't reached the place yet wait well before it, out and
## home, and the others stay at the gate. When nothing has been lost there for a while, one truck
## tries the road. If it gets through, the rest follow, one after the other. If not, they wait again.
## There is always a next try, so no base is cut off for good.
##
## His alarm (fubarfor_alarm.gd) looks for the vehicle that shot them. When that one is destroyed, it
## sets "freed" on the closed road, and the next try starts at once. Still only one truck goes: he
## often doesn't know who shot, and there may be another.
##
## A waiting truck is marked as one that has left its road (off_run). The game sends those on by
## itself after 8 s, unless this part says every second that it still waits. So none is left standing
## when this part is off.

const NET := "res://scripts/logistics/supply_net.gd"
const BOTS := "res://scripts/logistics/rts_seat.gd"

## How long after the last loss there one truck tries the road. In 12 recorded matches about one in
## three of the next trucks died, whether it had been quiet for 30 seconds or for 150.
const WAIT_S := 60.0
## This many losses within this time and this near a road close it. The game goes by the same
## numbers when it stops buying.
const LOSSES := 2
const LOSSES_S := 150.0
const ROAD_R := 60.0
## The next loss belongs to the same closed road when it is this near one of the others.
const SAME_M := 200.0
## The trucks wait this far before the place, by road: in 34 recorded cases an enemy vehicle came
## within 250 m of that spot 5 times, and of one 200 m before the place every other time. With less
## road than that they go home. One this close to its spot stays there, and no two stand closer.
const OFF_M := 400.0
const NEARLY_M := 20.0
const SPACE_M := 15.0
## When the road is free again, they go on this far apart.
const GAP_S := 10.0
## A try that isn't decided after this long is over.
const TRY_S := 240.0
## The game sends a truck off when its time is up, which runs on the way home too. So that is never
## less than this.
const HELD_S := 2.0


func run(seat: Dictionary, now: float) -> bool:
	var jobs := _jobs(seat)
	if not seat.has("trucks"):
		seat.trucks = {"seen": {}, "recent": [], "closed": [], "waiting": {}, "next_go": 0.0, "gate": 0,
			"turned": 0, "stops": 0, "tries": 0, "through": 0, "freed_tries": 0, "freed_through": 0}
		_wake(seat, jobs)
	var his: Dictionary = seat.trucks
	var stops: int = his.stops
	_count_losses(seat, jobs, now)
	for road: Dictionary in his.closed.duplicate():
		_follow_try(seat, road, jobs, now)
	for road: Dictionary in his.closed:
		if road.try.is_empty() and (road.freed or now - road.last >= WAIT_S):
			_start_try(seat, road, jobs, now)
	_hold(seat, jobs)
	_go_on(seat, now)
	if his.stops > stops:
		_say_stop(seat, now)
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("trucks", {})
	if his.get("stops", 0) == 0:
		return ""
	return "trucks stopped %d times, %d of %d tries got through%s%s" % [his.stops, his.through, his.tries,
		" (%d of %d with the vehicle there destroyed)" % [his.freed_through, his.freed_tries]
			if his.freed_tries > 0 else "",
		", now %d wait on the road and %d at the gate" % [his.waiting.size(), his.gate]
			if his.waiting.size() + his.gate > 0 else ""]


## Every truck job of his own bases, with the way there from the gate. The game keeps the
## list: a truck is on its way out, unloading, on its way home, or due to leave.
func _jobs(seat: Dictionary) -> Array:
	var net: Variant = seat.cmd.net
	var jobs := []
	for base: Variant in net.fobs:
		if not is_instance_valid(base) or base.team != seat.team \
				or (seat.force >= 0 and load(BOTS).seat_of(base) != seat.force):
			continue
		var way: PackedVector3Array = net.haul_path(base)
		for job: Dictionary in net._runs.get(base.get_instance_id(), []):
			jobs.append({"base": base, "way": way, "run": job})
	return jobs


## A match saved while they waited has them standing on the road, and nothing else sends them on.
func _wake(seat: Dictionary, jobs: Array) -> void:
	var states: Dictionary = load(NET).Run
	for job: Dictionary in jobs:
		var truck: Variant = job.run.get("truck")
		if not _alive(truck) or truck.has_orders() or job.run.get("stranded", false) or job.way.size() < 2:
			continue
		var way: PackedVector3Array = job.way.duplicate()
		if job.run.state == states.RETURNING:
			way.reverse()
		elif job.run.state != states.INBOUND:
			continue
		print("[fubarfor] side %d: a truck stood on the road and drives on" % seat.team)
		truck.follow_path(way, true)


func _count_losses(seat: Dictionary, jobs: Array, now: float) -> void:
	var seen: Dictionary = seat.trucks.seen
	seat.trucks.seen = {}
	for truck: Variant in seen.values():
		if is_instance_valid(truck) and truck.dead:
			_lost(seat, truck, jobs, now)
	for job: Dictionary in jobs:
		var truck: Variant = job.run.get("truck")
		if _alive(truck):
			seat.trucks.seen[truck.get_instance_id()] = truck


func _lost(seat: Dictionary, truck: Variant, jobs: Array, now: float) -> void:
	var his: Dictionary = seat.trucks
	var at: Vector3 = truck.global_position
	var id: int = truck.get_instance_id()
	var waited: Dictionary = his.waiting.get(id, {})
	his.waiting.erase(id)
	for road: Dictionary in his.closed:
		if road.try.get("id", 0) == id or _nearest(road.spots, at) <= SAME_M \
				or (not waited.is_empty() and _crosses(waited.route, road.spots)):
			if not road.try.is_empty():
				print("[fubarfor] %s side %d: a truck is lost at (%.0f, %.0f), the others wait again" % [
					_clock(now), seat.team, at.x, at.z])
			if _nearest(road.spots, at) > ROAD_R * 0.5:
				road.spots.append(at)
			road.last = now
			road.try = {}
			road.freed = false
			return
	his.recent = his.recent.filter(func(one: Dictionary) -> bool: return now - one.when <= LOSSES_S)
	his.recent.append({"at": at, "when": now})
	for job: Dictionary in jobs:
		var near: Array = his.recent.filter(func(one: Dictionary) -> bool: return _crosses(job.way, [one.at]))
		if near.size() >= LOSSES:
			his.closed.append({"spots": near.map(func(one: Dictionary) -> Vector3: return one.at), "last": now,
				"try": {}, "freed": false})
			his.recent = his.recent.filter(func(one: Dictionary) -> bool: return not near.has(one))
			his.stops += 1
			return


## One truck goes: the waiting one nearest to the place, or else the first that is due at the gate.
func _start_try(seat: Dictionary, road: Dictionary, jobs: Array, now: float) -> void:
	var his: Dictionary = seat.trucks
	var states: Dictionary = load(NET).Run
	var best: Dictionary = {}
	var best_m := INF
	for job: Dictionary in jobs:
		var mine: Dictionary = his.waiting.get(_id(job.run.get("truck")), {})
		if mine.is_empty():
			continue
		var here := _along(mine.route, mine.truck.global_position)
		if not is_same(_first(his.closed, mine.route, here), road):
			continue
		var m: float = _stretch(mine.route, road.spots).x - here
		if m < best_m:
			best_m = m
			best = job
	if not best.is_empty():
		var truck: Variant = best.run.truck
		var mine: Dictionary = his.waiting[truck.get_instance_id()]
		his.waiting.erase(truck.get_instance_id())
		truck.follow_path(mine.route, mine.back)
		road.try = {"run": best.run, "id": truck.get_instance_id(), "state": best.run.state, "since": now}
	else:
		for job: Dictionary in jobs:
			if job.run.state == states.WAITING and seat.cmd.net.is_live(job.base) \
					and is_same(_first(his.closed, job.way, 0.0), road):
				job.run.t = 0.0
				road.try = {"run": job.run, "id": 0, "state": states.INBOUND, "since": now}
				break
	if not road.try.is_empty():
		his.tries += 1
		his.freed_tries += int(road.freed)
		print("[fubarfor] %s side %d: one truck tries the road at (%.0f, %.0f), %s%s" % [_clock(now), seat.team,
			road.spots[0].x, road.spots[0].z, "from the gate" if best.is_empty() else "%.0f m before it" % best_m,
			", the vehicle there is destroyed" if road.freed else ""])
		road.try["freed"] = road.freed
		road.freed = false


## The road is free when that truck is past the place, or unloads at a base there.
func _follow_try(seat: Dictionary, road: Dictionary, jobs: Array, now: float) -> void:
	if road.try.is_empty():
		return
	var states: Dictionary = load(NET).Run
	var run: Dictionary = road.try.run
	var truck: Variant = run.get("truck")
	if road.try.id == 0 and _alive(truck):
		road.try.id = truck.get_instance_id()
	var through := false
	var over: bool = now - road.try.since > TRY_S
	if road.try.id == 0:
		pass
	elif not _alive(truck) or truck.get_instance_id() != road.try.id:
		# Not shot, or _count_losses would have ended this. So it is back at the gate, or its base is gone.
		# The next one is mostly on its way out by now: the game sends it in the frame after this one is in.
		through = road.try.state == states.RETURNING and run.state in [states.WAITING, states.INBOUND]
		over = true
	elif run.state != road.try.state:
		through = run.state == states.UNLOADING
		over = true
	elif truck.has_orders() and truck._route.size() > 1:
		# When its base is lost, the game turns it round, and the way home may not come by the place.
		var place := _stretch(truck._route, road.spots)
		over = over or place.x == INF
		through = place.x < INF and _along(truck._route, truck.global_position) > place.y
	if through:
		_open(seat, road, jobs, now)
	elif over:
		road.try = {}


func _open(seat: Dictionary, road: Dictionary, jobs: Array, now: float) -> void:
	var his: Dictionary = seat.trucks
	var states: Dictionary = load(NET).Run
	his.closed.erase(road)
	his.through += 1
	his.freed_through += int(road.try.freed)
	print("[fubarfor] %s side %d: the truck got through at (%.0f, %.0f), %d go on from the road and %d from the gate" % [
		_clock(now), seat.team, road.spots[0].x, road.spots[0].z, his.waiting.size(), his.gate])
	var turn: int = his.waiting.size()
	for job: Dictionary in jobs:
		if job.run.state == states.WAITING and _crosses(job.way, road.spots):
			turn += 1
			job.run.t = maxf(job.run.t, GAP_S * turn)


## Nobody drives into a closed road, except the truck that tries it.
func _hold(seat: Dictionary, jobs: Array) -> void:
	var his: Dictionary = seat.trucks
	var states: Dictionary = load(NET).Run
	var still := {}
	his.gate = 0
	his.turned = 0
	for job: Dictionary in jobs:
		var run: Dictionary = job.run
		if run.state in [states.WAITING, states.RETURNING] and not _first(his.closed, job.way, 0.0).is_empty() \
				and not his.closed.any(func(road: Dictionary) -> bool: return is_same(road.try.get("run"), run)):
			run.t = maxf(run.t, HELD_S)
			if run.state == states.WAITING:
				his.gate += 1
		if run.state in [states.INBOUND, states.RETURNING] and _alive(run.get("truck")) \
				and not run.get("stranded", false):
			_stop(his, run)
			still[run.truck.get_instance_id()] = true
	for id: int in his.waiting.keys():
		if still.has(id):
			continue
		# Its base is gone. The game sends home only those that were on the way out.
		var mine: Dictionary = his.waiting[id]
		his.waiting.erase(id)
		if _alive(mine.truck) and not mine.truck.has_orders():
			mine.truck.follow_path(mine.route, mine.back)


## A truck that is at the place already, or past it, drives on. One that waits already keeps farther
## off when there is a new loss.
func _stop(his: Dictionary, run: Dictionary) -> void:
	var states: Dictionary = load(NET).Run
	var truck: Variant = run.truck
	var id: int = truck.get_instance_id()
	var mine: Dictionary = his.waiting.get(id, {})
	if not mine.is_empty() and truck.has_orders() and truck.dest != mine.to:
		# The game has sent it elsewhere.
		his.waiting.erase(id)
		mine = {}
	var waits := not mine.is_empty()
	if waits:
		run.off_t = 0.0
	if his.closed.is_empty():
		return
	var route: PackedVector3Array = mine.route if waits else truck._route.duplicate()
	if route.size() < 2:
		return
	var here := _along(route, truck.global_position)
	var there := _wait_at(his.closed, id, route, here, waits)
	if run.state == states.RETURNING:
		there = maxf(there, 0.0)
	if there == INF or (waits and (truck.has_orders() or here <= there + NEARLY_M)):
		return
	var stand := _free(his, route, here if here <= there + NEARLY_M else there)
	if stand <= 0.0 and run.state == states.INBOUND:
		his.waiting.erase(id)
		truck.follow_path(_back(route, here, 0.0), true)
		run.state = states.RETURNING
		his.turned += 1
		return
	stand = maxf(stand, 0.0)
	if stand == here:
		truck.stop()
	else:
		truck.follow_path(_back(route, here, stand), true)
		his.turned += 1
	truck.off_run = true
	his.waiting[id] = {"truck": truck, "route": route, "at": _point(route, stand), "to": truck.dest,
		"back": stand != here}


## The farthest a truck can stand along its route, up to this, with SPACE_M to all that wait.
func _free(his: Dictionary, route: PackedVector3Array, stand: float) -> float:
	while stand > 0.0 and his.waiting.values().any(func(other: Dictionary) -> bool:
			return _nearest([other.at], _point(route, stand)) < SPACE_M):
		stand -= SPACE_M
	return stand


## How far along its route a truck has to wait, or INF when no closed road is ahead of it. Below 0
## when there isn't enough road.
func _wait_at(closed: Array, id: int, route: PackedVector3Array, here: float, waits: bool) -> float:
	var there := INF
	if closed.any(func(road: Dictionary) -> bool: return road.try.get("id", 0) == id):
		return INF
	for road: Dictionary in closed:
		var place := _stretch(route, road.spots)
		if here < (place.y if waits else place.x):
			there = minf(there, place.x - OFF_M)
	return there


## The first closed road that something this far along a route comes to, or {}.
func _first(closed: Array, route: PackedVector3Array, here: float) -> Dictionary:
	var first := {}
	var nearest := INF
	for road: Dictionary in closed:
		var place := _stretch(route, road.spots)
		if here < place.y and place.x < nearest:
			nearest = place.x
			first = road
	return first


## Those with no closed road ahead go on, the farthest along first.
func _go_on(seat: Dictionary, now: float) -> void:
	var his: Dictionary = seat.trucks
	if now < his.next_go:
		return
	var best := 0
	var best_m := -1.0
	for id: int in his.waiting:
		var mine: Dictionary = his.waiting[id]
		var here := _along(mine.route, mine.truck.global_position)
		if here > best_m and _wait_at(his.closed, id, mine.route, here, true) == INF:
			best = id
			best_m = here
	if best == 0:
		return
	var goes: Dictionary = his.waiting[best]
	his.waiting.erase(best)
	goes.truck.follow_path(goes.route, goes.back)
	his.next_go = now + GAP_S


func _say_stop(seat: Dictionary, now: float) -> void:
	var his: Dictionary = seat.trucks
	var road: Dictionary = his.closed.back()
	var bases := {}
	for job: Dictionary in _jobs(seat):
		if _crosses(job.way, road.spots):
			bases["(%.0f, %.0f)" % [job.base.global_position.x, job.base.global_position.z]] = true
	print("[fubarfor] %s side %d: his trucks stop, lost at %s, on the road to %s: %d drive back, %d wait on the road, %d at the gate" % [
		_clock(now), seat.team, " and ".join(road.spots.map(func(at: Vector3) -> String:
			return "(%.0f, %.0f)" % [at.x, at.z])), " ".join(bases.keys()), his.turned,
		his.waiting.size(), his.gate])


## From where along a route to where it runs within ROAD_R of one of these places: x INF if nowhere.
func _stretch(route: PackedVector3Array, spots: Array) -> Vector2:
	var place := Vector2(INF, -INF)
	var gone := 0.0
	for i in range(1, route.size()):
		var a := _flat(route[i - 1])
		var b := _flat(route[i])
		var long := a.distance_to(b)
		for spot: Vector3 in spots:
			var on := Geometry2D.get_closest_point_to_segment(_flat(spot), a, b)
			var off := on.distance_to(_flat(spot))
			if off > ROAD_R:
				continue
			var half := sqrt(ROAD_R * ROAD_R - off * off)
			var mid := gone + a.distance_to(on)
			place.x = minf(place.x, maxf(mid - half, gone))
			place.y = maxf(place.y, minf(mid + half, gone + long))
		gone += long
	return place


func _crosses(route: PackedVector3Array, spots: Array) -> bool:
	return _stretch(route, spots).x < INF


## How far along its route something is: at the nearest point of it, which is how the game finds a
## truck's place on a road too.
func _along(route: PackedVector3Array, at: Vector3) -> float:
	var best := 0.0
	var best_off := INF
	var gone := 0.0
	for i in range(1, route.size()):
		var a := _flat(route[i - 1])
		var b := _flat(route[i])
		var on := Geometry2D.get_closest_point_to_segment(_flat(at), a, b)
		var off := on.distance_to(_flat(at))
		if off < best_off:
			best_off = off
			best = gone + a.distance_to(on)
		gone += a.distance_to(b)
	return best


## The way back along a route, from one point of it to an earlier one.
func _back(route: PackedVector3Array, from: float, to: float) -> PackedVector3Array:
	var way := PackedVector3Array([_point(route, from)])
	var gone := 0.0
	var passed := []
	for i in range(1, route.size()):
		gone += _flat(route[i - 1]).distance_to(_flat(route[i]))
		if gone > to and gone < from:
			passed.push_front(route[i])
	way.append_array(PackedVector3Array(passed))
	way.append(_point(route, to))
	return way


func _point(route: PackedVector3Array, m: float) -> Vector3:
	var gone := 0.0
	for i in range(1, route.size()):
		var long := _flat(route[i - 1]).distance_to(_flat(route[i]))
		if long > 0.0 and gone + long >= m:
			return route[i - 1].lerp(route[i], (m - gone) / long)
		gone += long
	return route[route.size() - 1]


func _nearest(spots: Array, to: Vector3) -> float:
	return spots.map(func(at: Vector3) -> float: return _flat(at).distance_to(_flat(to))).min()


func _alive(truck: Variant) -> bool:
	return is_instance_valid(truck) and not truck.dead


func _id(truck: Variant) -> int:
	return truck.get_instance_id() if is_instance_valid(truck) else 0


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _clock(now: float) -> String:
	return "%d:%02d" % [int(now) / 60, int(now) % 60]
