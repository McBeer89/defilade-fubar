extends RefCounted
## FUBAR's attacks on a held flag gather before they go in. fubarfor.gd, beside this file, runs it every
## second of the match, inside his own turn. What it remembers is in seat.mass.
##
## An attack forms up on a line some 100 m from its target. For the game a squad has got there as soon as
## it meets an enemy, however far off. In the recordings 25 attacks on flags with six men or more had such
## a line. When they went in, 15 of them had fewer than half their men within 200 m of the flag, and 9 of
## 20 had set out with fewer men than were standing there. In all, 47 attacks took four flags.
##
## Waiting costs men too, and it depends on where. With fewer men than the defenders, a man lasts two to
## four minutes 100 to 125 m from the flag, and eleven to twenty beyond 200 m. So his line lies OUT from it.
## There his squads wait until three quarters of the men have come, or WAIT_S. If those are fewer than the
## defenders he knows of, but all together would be enough, they wait for the rest as well. His squads may set out
## from all over the map, so the wait goes on for those who can still come before LONGEST_S.
##
## Then he counts. With fewer men there than defenders he knows of, the attack is off. The next one at that
## flag waits for LEFT_S, or until it has clearly more. The game asks fubarfor_army_goes.gd before an attack
## goes in, and while the next one forms: that script looks here for the answer. The game forms only one
## attack at a time, so one that stays too small for SHORT_S ends, and another target gets its turn.
##
## The groups of one attack gather together. So the game's own wait, for the others to reach their lines,
## doesn't come on top of this one.
##
## None of this is for raids and looks, for a flag where he knows of nobody, or when half of the men are close
## to it already. If fewer are, they count as there. Those of them who fight, or stand beyond the flag, stay where
## they are until the others have come. In the recordings three men or more were that near in 3 of 31 attacks that
## hadn't gathered, twice with more than half of all the men still behind them.

const FORCE := "res://scripts/logistics/rts_force.gd"
const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const ODDS := "res://scripts/logistics/rts_estimator.gd"
const INTEL := "res://scripts/logistics/rts_intel.gd"
const STUCK := "user://mods/fubar/fubarfor_stuck.gd"

## How far from the flag they gather. Free ground may lie this much beside the place, and none is nearer
## than EDGE to the end of the map.
const OUT := 210.0
const BESIDE := 30.0
const EDGE := 18.0
## A line further off than this isn't the one for this target, as in fubarfor_ways.gd.
const LINE := 250.0
## With at least UPON_IT of the men nearer to the flag than this, the attack is left to the game.
const CLOSE := 180.0
const UPON_IT := 0.5
## A squad is there within NEAR of the line, or within PLACE of its own place on it. The outer ones are
## some 70 m from the middle.
const NEAR := 60.0
const PLACE := 35.0
const LINE_LONG := 120.0
## Vehicles need more room.
const VEHICLE_NEAR := 100.0
const SHARE := 0.75
## From when the first squad of the last group is there, or should have been.
const WAIT_S := 120.0
const LONGEST_S := 300.0
## Defenders are the enemies this near to the flag that he has seen lately: a man in the last minute and
## a half, a vehicle in the last three, a dug-in post in the last eight.
const AT_FLAG := 100.0
const SURE := 0.25
const LEFT_S := 180.0
const MORE := 1.25
const SHORT_S := 30.0
## After an end for this reason, the game rates the target at half its worth for 20 seconds.
const NOT_ENOUGH := "not strong enough"
## For the log, which cuts long lines off.
const MISSING_MOST := 3


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("mass"):
		seat.mass = {"at": -INF, "waits": {}, "goes": {}, "bodies": {}, "left": {}, "short": {}, "went": 0, "waited": 0.0,
			"there": 0.0, "off": 0}
	var his: Dictionary = seat.mass
	var force: Variant = seat.cmd.war.force
	var attacks: Array = force._groups.get(force._k(seat.team), [])
	his.at = force._sim()
	his.waits = {}
	for flag: int in his.left.keys():
		if his.at >= his.left[flag].until:
			his.left.erase(flag)
	_end_the_short(seat, attacks)
	for id: int in his.goes.keys():
		if not attacks.any(func(g: Dictionary) -> bool: return g.id == id and g.target.at == his.goes[id].to):
			his.goes.erase(id)
	var before: Dictionary = his.bodies
	his.bodies = {}
	var bodies := _bodies(attacks.filter(func(g: Dictionary) -> bool: return not his.goes.has(g.id) and _may_gather(g)))
	for name: String in bodies:
		var groups: Array = bodies[name]
		var target := _target(groups)
		var body: Dictionary = before.get(name, {})
		if body.is_empty() or body.to != target.at:
			if _defenders(seat, target.at) == 0:
				continue
			if groups.any(_is_upon_it):
				# For good. Losses there would soon make it fewer than half, and the rest would turn round.
				for g: Dictionary in groups:
					his.goes[g.id] = {"to": g.target.at, "now": false}
				continue
			if not _move_lines(seat, groups):
				continue
			body = {"to": target.at, "since": {}, "defenders": 0, "sent": groups.reduce(func(sum: int, g: Dictionary) -> int:
				return sum + worth(g.secs, g.hulls), 0)}
		his.bodies[name] = body
		for g: Dictionary in groups:
			_keep_near(seat, g)
		_decide(seat, name, groups, body, now)
	return true


## Those that fubarfor_army_goes.gd keeps from setting out, because he has just called one off at that flag.
func _end_the_short(seat: Dictionary, attacks: Array) -> void:
	var his: Dictionary = seat.mass
	var short := {}
	for g: Dictionary in attacks.duplicate():
		if g.phase != load(FORCE).Phase.FORM or g.plan == load(FORCE).Plan.PROBE or g.has("answer") \
				or not his.left.has(g.target.get("id", 0)):
			continue
		var need: int = his.left[g.target.id].need
		var has := worth(g.secs, g.hulls)
		if has >= need:
			continue
		var since: float = his.short.get(g.id, his.at)
		if his.at - since < SHORT_S:
			short[g.id] = since
		else:
			end(seat, g, NOT_ENOUGH + " to go there again: %d of %d men" % [has, need])
	his.short = short


## What these squads and vehicles count for, in men. The game reckons HULL_MEN for a vehicle.
static func worth(squads: Array, hulls: Array) -> int:
	var men := 0
	for sq: Variant in squads:
		if is_instance_valid(sq):
			men += sq.alive().size()
	return men + load(FORCE).HULL_MEN * _fighting(hulls).size()


## Those with a gun for this, of the vehicles that still run.
static func _fighting(hulls: Array) -> Array:
	var odds: Script = load(ODDS)
	return hulls.filter(func(v: Variant) -> bool:
		return is_instance_valid(v) and not v.dead \
			and odds.role_of_hull(v.kind) in [odds.Role.TANK, odds.Role.IFV, odds.Role.TECH])


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("mass", {})
	if his.get("went", 0) + his.get("off", 0) == 0:
		return ""
	var went := "none went in"
	if his.went > 0:
		went = "%d went in (%.0f s at the line and %.0f%% of their men there on average)" % [
			his.went, his.waited / his.went, 100.0 * his.there / his.went]
	return "attacks that gathered before a held flag: %s, %d called off" % [went, his.off]


## On its way to a flag or town, with a line to form up on. Those who ride in and those who answer an attack
## on them go their own way.
func _may_gather(g: Dictionary) -> bool:
	var kinds: Script = load(FORCE)
	return g.phase == kinds.Phase.MOVE and g.plan in [kinds.Plan.ASSAULT, kinds.Plan.ARMOUR, kinds.Plan.COMBINED] \
		and g.target.get("kind", "") in ["point", "town"] and _apart(g.ld, g.target.at) < LINE \
		and not g.get("close", false) and not _squads(g).is_empty() \
		and not ["answer", "mounted", "rush", "frontal_stops"].any(func(key: String) -> bool: return g.has(key))


## The groups of one attack go in at one time, any other attack is one by itself.
func _bodies(attacks: Array) -> Dictionary:
	var out := {}
	for g: Dictionary in attacks:
		var name: String = "C%d" % g.op if g.get("op", 0) != 0 else "F%d" % g.id
		if not out.has(name):
			out[name] = []
		out[name].append(g)
	return out


## The group that pins the enemy down may do it at another flag.
func _target(groups: Array) -> Dictionary:
	for g: Dictionary in groups:
		if g.get("role", "") != "pin":
			return g.target
	return groups[0].target


func _is_close(g: Dictionary, at: Vector3) -> bool:
	return _apart(at, g.target.at) < CLOSE


## Whether so many of its men are close to its flag that it's too late to gather.
func _is_upon_it(g: Dictionary) -> bool:
	var close: Array = _squads(g).filter(func(sq: Variant) -> bool: return _is_close(g, sq.centre()))
	return worth(close, []) >= UPON_IT * worth(g.secs, [])


## The game would call every squad that is close to the flag back to the line. One in a fight would turn its back
## on the enemy, and one beyond the flag would have to go past it. So the place that the game remembers for these is
## where they stand. With more than eight squads that is the place in the row.
func _keep_near(seat: Dictionary, g: Dictionary) -> void:
	var at_line := "%d,%d" % [roundi(g.ld.x), roundi(g.ld.z)]
	for sq: Variant in _squads(g):
		var at: Vector3 = sq.centre()
		var is_beyond := (_flat(at) - _flat(g.target.at)).dot(_flat(g.ld) - _flat(g.target.at)) < 0.0
		if not _is_close(g, at) or not (sq.in_contact() or is_beyond):
			continue
		var id: int = sq.get_instance_id()
		for places: Array in [[g.posts, "ld@" + at_line], [g.get("line_rows", {}), at_line]]:
			var place: Dictionary = places[0].get(id, {})
			# The game's own line is close to the flag too, but with a new line it no longer uses those places.
			if place.get("k", "") != places[1] or not _is_close(g, place.at):
				places[0][id] = {"k": places[1], "at": seat.cmd.war.force._free(at)}


## The game sends the squads to the new line by itself.
func _move_lines(seat: Dictionary, groups: Array) -> bool:
	var places := []
	for g: Dictionary in groups:
		places.append(_gathering_place(seat, g))
	if places.has(Vector3.INF):
		return false
	for i in groups.size():
		groups[i].ld = places[i]
	return true


## On the side the game has chosen for the line. INF if nobody can stand there or walk there. An attack
## from a saved match has its line there already.
func _gathering_place(seat: Dictionary, g: Dictionary) -> Vector3:
	var at := _flat(g.target.at)
	if _apart(g.ld, g.target.at) >= OUT - BESIDE:
		return g.ld
	var to := at + (_flat(g.ld) - at).normalized() * OUT
	var game: Variant = seat.cmd.game
	if maxf(absf(to.x), absf(to.y)) > game.arena.half - EDGE:
		return Vector3.INF
	var place: Vector3 = seat.cmd.war.force._free(Vector3(to.x, 0.0, to.y))
	var stuck: Script = load(STUCK)
	if _flat(place).distance_to(to) > BESIDE or stuck.ground(game.map, place) != stuck.ground(game.map, g.ld):
		return Vector3.INF
	return place


## Whether they still wait, go in or turn back.
func _decide(seat: Dictionary, name: String, groups: Array, body: Dictionary, now: float) -> void:
	var his: Dictionary = seat.mass
	var known := _defenders(seat, body.to)
	# While nobody sees the flag, men he has forgotten may still be there.
	body.defenders = known if seat.cmd._pic(seat.team).known_point(body.to) else maxi(known, body.defenders)
	if body.defenders == 0:
		for g: Dictionary in groups:
			his.goes[g.id] = {"to": g.target.at, "now": false}
		return
	var count := _count(seat, groups, body)
	var waited := 0.0
	if groups.all(func(g: Dictionary) -> bool: return body.since.has(g.id)):
		waited = his.at - groups.map(func(g: Dictionary) -> float: return body.since[g.id]).max()
	var coming := 0
	for one: Array in count.coming:
		if waited + one[1] <= LONGEST_S:
			coming += one[0]
	# After that time, one in a fight or stuck somewhere no longer counts.
	var hoped: int = count.all if waited < WAIT_S else count.worth + coming
	if (waited < WAIT_S or coming > 0) and (count.ready < SHARE * count.men
			or (count.worth < body.defenders and hoped >= body.defenders)):
		for g: Dictionary in groups:
			his.waits[g.id] = true
		return
	var goes: bool = count.worth >= body.defenders
	var stood: float = his.at - body.since.values().min() if not body.since.is_empty() else 0.0
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team,
		_report(seat, name, groups, body, count, stood)])
	if not goes:
		_call_off(seat, groups, body, count)
		return
	his.went += 1
	his.waited += stood
	his.there += float(count.there) / count.men
	for g: Dictionary in groups:
		his.goes[g.id] = {"to": g.target.at, "now": true}
		# Or the game would first have its own share of the squads on the line.
		g.move_due = his.at


## The men who are there, those of them who are ready, what all of it is worth in men, and what it would be with
## everybody. A squad in a fight with somebody near isn't ready, unless it is close to the flag: there they fight
## for this attack. For each squad that is still coming: its men, and the seconds it needs.
func _count(seat: Dictionary, groups: Array, body: Dictionary) -> Dictionary:
	var force: Variant = seat.cmd.war.force
	var out := {"men": 0, "there": 0, "ready": 0, "hulls": 0, "worth": 0, "all": 0, "coming": [], "missing": []}
	for g: Dictionary in groups:
		out.all += worth(g.secs, g.hulls)
		var anybody := false
		for sq: Variant in _squads(g):
			var men: int = sq.alive().size()
			var there := _is_there(g, sq)
			var ready: bool = there and (_is_close(g, sq.centre()) or not seat.cmd.war._held_by_contact(sq, g.ld))
			anybody = anybody or there
			out.men += men
			out.there += men if there else 0
			out.ready += men if ready else 0
			if not ready:
				out.missing.append([sq, g])
			# The game keeps its notes for that in the body, and looks every six seconds.
			var way := _apart(sq.centre(), g.ld)
			if not there and force._on_its_way(body, sq, way, seat.mass.at) and not sq.in_contact():
				out.coming.append([men, (way - NEAR) / load(FORCE).MOVE_PACE_CMD])
		out.hulls += _fighting(g.hulls).filter(func(v: Variant) -> bool:
			return _apart(v.global_position, g.ld) <= VEHICLE_NEAR or _is_close(g, v.global_position)).size()
		if not body.since.has(g.id) and (anybody or seat.mass.at > g.move_due):
			body.since[g.id] = seat.mass.at
	out.worth = out.there + load(FORCE).HULL_MEN * out.hulls
	return out


func _is_there(g: Dictionary, sq: Variant) -> bool:
	var at: Vector3 = sq.centre()
	if _apart(at, g.ld) <= NEAR or _is_close(g, at):
		return true
	# With more than eight squads the game has several rows, and keeps the places in them apart.
	var id: int = sq.get_instance_id()
	var place: Vector3 = g.get("line_rows", {}).get(id, g.posts.get(id, {})).get("at", Vector3.INF)
	return _apart(at, place) <= PLACE and _apart(place, g.ld) <= LINE_LONG


## The game ends no attack from outside its own round, so this does what the round does: end it and take it
## off the list. In the next one its squads are free.
func _call_off(seat: Dictionary, groups: Array, body: Dictionary, count: Dictionary) -> void:
	for g: Dictionary in groups:
		end(seat, g, NOT_ENOUGH + ": %d of %d men there, %d defenders known" % [count.there, count.men, body.defenders])
	seat.mass.off += 1
	leave(seat, _target(groups).id, body.sent, body.defenders)


## The game itself only ends attacks in its own round.
static func end(seat: Dictionary, g: Dictionary, why: String) -> void:
	var force: Variant = seat.cmd.war.force
	var attacks: Array = force._groups.get(force._k(seat.team), [])
	for i in range(attacks.size() - 1, -1, -1):
		if is_same(attacks[i], g):
			force._end(seat.team, g, why)
			attacks.remove_at(i)


## After an attack that failed, the next one there waits for more men, but not for ever. fubarfor_assault.gd
## says so too.
static func leave(seat: Dictionary, target: int, sent: int, defenders: int) -> void:
	seat.mass.left[target] = {"until": seat.mass.at + LEFT_S, "need": maxi(defenders, ceili(sent * MORE))}


## The enemies he knows of at the flag, a fighting vehicle as the game counts it. Trenches don't count:
## every flag has some from the start.
func _defenders(seat: Dictionary, at: Vector3) -> int:
	var roles: Dictionary = load(ODDS).Role
	var sum := 0
	for foe: Dictionary in seat.cmd.brain.intel._rec.get(seat.team, {}).values():
		if foe.kind == "work" or foe.role == roles.NONE or _apart(foe.pos, at) > AT_FLAG \
				or load(INTEL).conf_of(foe, seat.cmd._now()) < SURE:
			continue
		if foe.kind != "hull":
			sum += 1
		elif foe.role in [roles.TANK, roles.IFV, roles.TECH]:
			sum += load(FORCE).HULL_MEN
	return sum


func _squads(g: Dictionary) -> Array:
	return g.secs.filter(func(sq: Variant) -> bool: return is_instance_valid(sq) and not sq.alive().is_empty())


## One line for each attack, with what keeps the squads that are missing.
func _report(seat: Dictionary, name: String, groups: Array, body: Dictionary, count: Dictionary, stood: float) -> String:
	var text := "%s at %s %s after %.0f s at its line: %d of %d men and %d fighting vehicles there, defenders known: %d" % [
		name, seat.cmd.war.force._tname(_target(groups)),
		"goes in" if count.worth >= body.defenders else "is called off",
		stood, count.there, count.men, count.hulls, body.defenders]
	var missing: Array = count.missing
	missing.sort_custom(func(a: Array, b: Array) -> bool: return a[0].alive().size() > b[0].alive().size())
	var said := PackedStringArray()
	for one: Array in missing.slice(0, MISSING_MOST):
		said.append(_whereabouts(seat, one[0], one[1]))
	if missing.size() > MISSING_MOST:
		said.append("%d more squads" % (missing.size() - MISSING_MOST))
	return text if said.is_empty() else text + ". Not ready: " + "; ".join(said)


func _whereabouts(seat: Dictionary, sq: Variant, g: Dictionary) -> String:
	var at: Vector3 = sq.centre()
	var nearest := INF
	for foe: Dictionary in seat.cmd.brain.intel._rec.get(seat.team, {}).values():
		if foe.kind != "work":
			nearest = minf(nearest, _apart(foe.pos, at))
	var plan: Dictionary = seat.cmd._plan.get(sq.get_instance_id(), {})
	return "%d men %.0f m off, %s, nearest enemy %s, %s" % [sq.alive().size(), _apart(at, g.ld),
		"in contact" if sq.in_contact() else "no contact", "unknown" if nearest == INF else "%.0f m" % nearest,
		load(COMMANDER).Task.keys()[plan.task] if plan.has("task") else "no order"]


func _apart(a: Vector3, b: Vector3) -> float:
	return _flat(a).distance_to(_flat(b))


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)
