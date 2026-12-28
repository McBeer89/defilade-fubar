extends RefCounted
## FUBAR's damaged vehicles are mended. fubarfor.gd, beside this file, runs it every second of the match, inside
## his own turn, before fubarfor_tanks.gd. What it remembers is in seat.mend.
##
## In 20 recordings bots had 62 tanks and carriers and lost 40 of them. Not one was ever mended, though 21 of those
## 40 had been below 60% for 15 s or more before. Any soldier can do it: the game puts a work site on a vehicle that
## stands still, for free, and calls men who are within 16 m. One man takes about 25 s for half a tank. The game's
## general orders such repairs as well, but only once the vehicle has stood still and been left alone for 15 s, and
## he never drives one to where his men are. In the recordings the nearest two men with no enemy near them were 93 m
## from a vehicle below half, in the middle case.
##
## So a vehicle below half leaves its attack and drives to the nearest place like that. It stays until it is whole.
## Other damaged ones are mended where they stand, if there are men around.
##
## Meanwhile it is down as one that carries a squad, and the game's general leaves those alone. Its STAGE is none of
## the game's, so nobody drives it anywhere, and the squad doesn't hear of it. The game drops such an entry 55 s after
## the last time it was renewed, also in a saved match without this mod.
##
## A vehicle turns around to drive off, and then its weak rear is towards the enemy. The game only drives one
## backwards for the last 16 m, or when it backs away from another vehicle by itself.

const REPAIRS := "res://scripts/logistics/repair_jobs.gd"
const VEHICLE := "res://scripts/vehicles/vehicle.gd"
const ESTIMATOR := "res://scripts/logistics/rts_estimator.gd"
const FORCE := "res://scripts/logistics/rts_force.gd"
const BOTS := "res://scripts/logistics/rts_seat.gd"
const STUCK := "user://mods/fubar/fubarfor_stuck.gd"

const STAGE := 9

## Below this share of its strength it drives back, and below the other one it is mended where it stands.
const BACK := 0.5
const HERE := 0.95
## A place counts as quiet with no enemy he knows of within this many metres, or in a fighting vehicle within the
## other. What he saw longer ago than the times below doesn't count.
const MEN_M := 100.0
const HULL_M := 200.0
const FRESH_S := 30.0
const HULL_S := 60.0
## The nearest place is no farther than this. It takes two men who can work there. The game calls them from 16 m.
const FAR_M := 300.0
const HANDS := 2
const CALL_M := 15.0
## It stands behind the men, seen from the enemy, or else among them, this far from any other vehicle.
const BEHIND_M := 8.0
const ROOM_M := 9.0
## It is there this near to its place, or when it stops this near.
const THERE_M := 5.0
const ALMOST_M := 14.0
## An order to drive is repeated after this long.
const TELL_S := 6.0
## A vehicle that fights another one stays in the fight while he has seen an enemy's this near, this lately. After
## that the game would keep it there for up to 45 s more. This is how long the game lets one go that it sends far away.
const FIGHT_M := 130.0
const SEEN_S := 5.0
const LET_GO_S := 20.0
## So long without getting GAIN_M nearer, or without anybody at work, and he looks for another place. After so
## long in all he gives up. It then has this long until he tries again, and also when it is whole.
const STUCK_S := 25.0
const GAIN_M := 4.0
const MOST_S := 180.0
const AGAIN_S := 60.0
## A vehicle that has stood still for this long can be mended where it is.
const STILL_S := 3.0
const STILL_M := 1.0


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("mend"):
		seat.mend = {"on": {}, "shy": {}, "still": {}, "mended": 0, "gave_up": 0, "lost": 0, "here": 0, "whole": 0}
		_forget_old(seat)
	var his: Dictionary = seat.mend
	for mine: Dictionary in his.on.values():
		_go_on(seat, mine, now)
	for v: Variant in seat.cmd.game.vehicles:
		if not _owns(seat, v) or v.dead or his.on.has(v.get_instance_id()):
			continue
		if not load(REPAIRS).needs(v):
			_is_whole(seat, v, now)
		elif not v.player and not (_share(v) < BACK and _may_drive(seat, v, now) and _send_back(seat, v, now)):
			_mend_here(seat, v, now)
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("mend", {})
	if his.is_empty() or his.on.size() + his.mended + his.gave_up + his.lost + his.here == 0:
		return ""
	var out := "damaged vehicles sent back: %d whole again, %d given up, %d lost; mended where they stood: %d of %d" % [
		his.mended, his.gave_up, his.lost, his.whole, his.here]
	for mine: Dictionary in his.on.values():
		if is_instance_valid(mine.v):
			out += ", now a %s at %.0f%% %s" % [mine.name, 100.0 * _share(mine.v), "at work" if mine.there else "on its way"]
	return out


## The game's general has them back.
func give_back(seat: Dictionary) -> void:
	for id: int in seat.get("mend", {"on": {}}).on.keys():
		_release(seat, id)


# --- Driving back ---

## A tank or carrier. Not one that carries men, has been lent to somebody or stands in a pit, nor the last one of an
## attack whose men are going onto the flag.
func _may_drive(seat: Dictionary, v: Variant, now: float) -> bool:
	var cmd: Variant = seat.cmd
	if v.tracks_dead or v.heli != null or v.is_battery() or v.is_logistics() or v.pit != null or v.factory_departing() \
			or (v.bay != null and v.bay.aboard() > 0) or seat.mend.shy.get(v.get_instance_id(), -INF) > now:
		return false
	return not cmd.armour.busy(v) and not cmd.ops.holds_hull(v) \
		and not (cmd.mounted != null and cmd.mounted.holds_hull(v)) and not _is_needed(seat, v)


func _is_needed(seat: Dictionary, v: Variant) -> bool:
	var led: Dictionary = seat.get("assaults", {}).get("on", {})
	return _groups(seat).any(func(g: Dictionary) -> bool:
		return g.hulls.has(v) and led.get(g.target.get("point", -1), {}).get("goes_in", false) \
			and not g.hulls.any(func(other: Variant) -> bool: return is_instance_valid(other) and other != v and not other.dead))


func _send_back(seat: Dictionary, v: Variant, now: float) -> bool:
	if _is_fighting(seat, v):
		return false
	var place := _place(seat, v, [])
	if place.is_empty():
		return false
	var mine := {"v": v, "id": v.get_instance_id(), "name": load(VEHICLE).KIND_NAME[v.kind], "from": _share(v),
		"began": now, "worked": 0, "tried": []}
	seat.mend.on[mine.id] = mine
	_leave_attacks(seat, v)
	_say(seat, now, "mending: a %s at %.0f%% drives %.0f m to the men at %s" % [mine.name, 100.0 * mine.from,
		_apart(v.global_position, place.at), _at(place.at)])
	_go(seat, mine, place, now)
	return true


func _go(seat: Dictionary, mine: Dictionary, place: Dictionary, now: float) -> void:
	mine.merge({"at": place.at, "sq": place.sq, "best": INF, "moved": now, "told": -INF, "there": false}, true)
	_drive(seat, mine, now)


func _go_on(seat: Dictionary, mine: Dictionary, now: float) -> void:
	var v: Variant = mine.v
	var his: Dictionary = seat.mend
	if not is_instance_valid(v) or v.dead:
		his.lost += 1
		_say(seat, now, "mending: a %s is lost, %.0f s after it was sent back at %.0f%%" % [mine.name, now - mine.began,
			100.0 * mine.from])
		_release(seat, mine.id)
		return
	if not load(REPAIRS).needs(v):
		his.mended += 1
		his.shy[mine.id] = now + AGAIN_S
		_say(seat, now, "mending: a %s is whole again, from %.0f%%, in %.0f s, %d of them at work" % [mine.name,
			100.0 * mine.from, now - mine.began, mine.worked])
		_release(seat, mine.id)
		return
	var why := ""
	if v.player or not _owns(seat, v):
		why = "somebody else has it"
	elif now - mine.began >= MOST_S:
		why = "it takes too long"
	elif v.tracks_dead and not mine.there:
		why = "its tracks are broken"
	elif not _is_quiet(seat, mine.at):
		why = "enemies there"
	elif now - mine.moved >= STUCK_S:
		why = "nobody works on it" if mine.there else "it gets no nearer"
	if why == "":
		_drive(seat, mine, now)
	else:
		_next_place(seat, mine, why, now)


## Another place, or none. One that somebody else drives, that can't drive or whose time is up has none.
func _next_place(seat: Dictionary, mine: Dictionary, why: String, now: float) -> void:
	var v: Variant = mine.v
	load(REPAIRS).of(seat.cmd.game).cancel(v)
	mine.tried.append(mine.at)
	if not v.player and _owns(seat, v) and now - mine.began < MOST_S and not v.tracks_dead:
		var place := _place(seat, v, mine.tried)
		if not place.is_empty():
			_say(seat, now, "mending: a %s at %.0f%% goes to other men at %s: %s" % [mine.name, 100.0 * _share(v), _at(place.at), why])
			_go(seat, mine, place, now)
			return
	seat.mend.gave_up += 1
	seat.mend.shy[mine.id] = now + AGAIN_S
	_say(seat, now, "mending: a %s is given up, from %.0f%% to %.0f%% in %.0f s: %s" % [mine.name, 100.0 * mine.from,
		100.0 * _share(v), now - mine.began, why])
	_release(seat, mine.id)


## To its place, and there it is worked on. In a fight with another vehicle it does what the game says.
func _drive(seat: Dictionary, mine: Dictionary, now: float) -> void:
	var v: Variant = mine.v
	_hold(seat, mine)
	if _is_fighting(seat, v):
		mine.moved = now
		return
	var off := _apart(v.global_position, mine.at)
	if not mine.there and (off <= THERE_M or (off <= ALMOST_M and mine.told > -INF and not v.has_orders())):
		mine.there = true
		mine.moved = now
	if mine.there:
		_work(seat, mine, now)
		return
	if off <= mine.best - GAIN_M:
		mine.best = off
		mine.moved = now
	if now - mine.told >= TELL_S and (not v.has_orders() or _apart(v.dest, mine.at) > ALMOST_M):
		mine.told = now
		_break_off(v, mine.at)
		v.order_to(mine.at)


func _work(seat: Dictionary, mine: Dictionary, now: float) -> void:
	var v: Variant = mine.v
	if v.has_orders():
		v.stop()
	var cell: Vector2i = load(REPAIRS).of(seat.cmd.game).start(v, seat.team)
	if not seat.cmd.game.trench.works.get(cell, {}).get("crew", []).is_empty():
		mine.worked += 1
		mine.moved = now


## The way the game itself lets one go that it sends far away.
func _break_off(v: Variant, to: Vector3) -> void:
	if v.tactics != null and v.tactics.engaged():
		v.tactics.anchor = to
		v.tactics._transit_until = v.tactics._now() + LET_GO_S
		v.tactics._stand_down()


func _is_fighting(seat: Dictionary, v: Variant) -> bool:
	return v.tactics != null and v.tactics.engaged() and _hulls_near(seat, v.global_position, FIGHT_M, SEEN_S)


## The game's general keeps his hands off it for the next few seconds. He does so anyway while its tracks are broken.
func _hold(seat: Dictionary, mine: Dictionary) -> void:
	var armour: Variant = seat.cmd.armour
	if not is_instance_valid(mine.sq) or mine.sq.alive().is_empty():
		mine.sq = _any_squad(seat)
	if mine.sq != null and not mine.v.tracks_dead:
		armour._lift[mine.id] = {"squad": mine.sq, "stage": STAGE, "at": mine.at, "since": armour._now()}
	armour.note_order(mine.v)


func _any_squad(seat: Dictionary) -> Variant:
	for sq: Variant in seat.cmd.game.squads:
		if _owns(seat, sq) and not sq.alive().is_empty():
			return sq
	return null


## An attack that has left would count it as fallen, and break off sooner.
func _leave_attacks(seat: Dictionary, v: Variant) -> void:
	var kinds: Script = load(FORCE)
	for attack: Dictionary in _groups(seat).filter(func(one: Dictionary) -> bool: return v in one.hulls):
		attack.hulls.erase(v)
		if attack.phase == kinds.Phase.FORM:
			continue
		# The game breaks off an attack that has lost too much of what it set out with, and this one isn't lost.
		for most: String in ["peak", "peak_eq"]:
			if attack.has(most):
				attack[most] = max(attack[most] - kinds.HULL_MEN, 0)


func _release(seat: Dictionary, id: int) -> void:
	seat.mend.on.erase(id)
	if seat.cmd.armour._lift.get(id, {}).get("stage") == STAGE:
		seat.cmd.armour._lift.erase(id)


## In a saved match the entries are there, and what this part knew is gone.
func _forget_old(seat: Dictionary) -> void:
	var lifts: Dictionary = seat.cmd.armour._lift
	for id: int in lifts.keys():
		if lifts[id].stage == STAGE:
			lifts.erase(id)


# --- Where ---

## The nearest place with men who can work there and no enemy near: {"at", "sq"}, or {}.
func _place(seat: Dictionary, v: Variant, tried: Array) -> Dictionary:
	var cmd: Variant = seat.cmd
	var stuck: Script = load(STUCK)
	var from: Vector3 = v.global_position
	var enemy: Vector3 = cmd._gate_of(cmd._enemy_of(seat.team))
	var squads: Array = cmd.game.squads.filter(func(sq: Variant) -> bool:
		return _owns(seat, sq) and not sq.player and sq.alive().size() >= HANDS and not sq.in_contact() \
			and not cmd.war.force.out_with_group(sq) and _apart(sq.centre(), from) <= FAR_M)
	squads.sort_custom(func(a: Variant, b: Variant) -> bool: return _apart(a.centre(), from) < _apart(b.centre(), from))
	for sq: Variant in squads:
		var middle: Vector3 = sq.centre()
		var back := Vector3(middle.x - enemy.x, 0.0, middle.z - enemy.z).normalized()
		for off: float in [BEHIND_M, 0.0]:
			var at: Vector3 = cmd.war.force._free_vehicle(middle + back * off)
			if _hands(sq, at) >= HANDS and _is_quiet(seat, at) and _has_room(seat, v, at) \
					and not tried.any(func(was: Vector3) -> bool: return _apart(was, at) <= CALL_M) \
					and stuck.ground(cmd.game.map, at) == stuck.ground(cmd.game.map, from):
				return {"at": at, "sq": sq}
	return {}


## How many of its men the game would call to a site there.
func _hands(sq: Variant, at: Vector3) -> int:
	return sq.alive().filter(func(man: Variant) -> bool:
		return _apart(man.body.global_position, at) <= CALL_M and man.can_dig() and man.dig_in_range(at)).size()


## A wreck is in the way as well, and so is the place of another one that is on its way.
func _has_room(seat: Dictionary, v: Variant, at: Vector3) -> bool:
	return not seat.cmd.game.vehicles.any(func(other: Variant) -> bool:
			return is_instance_valid(other) and other != v and _apart(other.global_position, at) < ROOM_M) \
		and not seat.mend.on.values().any(func(mine: Dictionary) -> bool:
			return mine.id != v.get_instance_id() and _apart(mine.at, at) < ROOM_M)


func _is_quiet(seat: Dictionary, at: Vector3) -> bool:
	return not _hulls_near(seat, at, HULL_M, HULL_S) and not seat.cmd._pic(seat.team).contact_list().any(
		func(man: Dictionary) -> bool: return man.age <= FRESH_S and _apart(man.pos, at) <= MEN_M)


## Whether he has seen an enemy's fighting vehicle this near, no longer ago than that.
func _hulls_near(seat: Dictionary, at: Vector3, within: float, lately: float) -> bool:
	var picture: Variant = seat.cmd._pic(seat.team)
	var estimator: Script = load(ESTIMATOR)
	var fighting := [estimator.Role.TANK, estimator.Role.IFV, estimator.Role.TECH]
	return picture.hull_list().any(func(hull: Dictionary) -> bool:
		return picture._now() - hull.when <= lately and _apart(hull.at, at) <= within \
			and estimator.role_of_hull(hull.kind) in fighting)


# --- Where it stands ---

## Any vehicle, also a helicopter on the ground. Not in an attack that has left: its men have other things to do.
func _mend_here(seat: Dictionary, v: Variant, now: float) -> void:
	var still: Dictionary = seat.mend.still
	var id: int = v.get_instance_id()
	var was: Dictionary = still.get(id, {})
	if was.is_empty() or _apart(was.at, v.global_position) > STILL_M:
		still[id] = {"at": v.global_position, "since": now}
		return
	var jobs: Variant = load(REPAIRS).of(seat.cmd.game)
	if now - was.since < STILL_S or (_share(v) >= HERE and not v.tracks_dead) or jobs.active(v) \
			or not _is_quiet(seat, v.global_position) or _groups(seat).any(func(g: Dictionary) -> bool:
				return g.phase != load(FORCE).Phase.FORM and g.hulls.has(v)):
		return
	if seat.cmd.game.squads.any(func(sq: Variant) -> bool:
			return _owns(seat, sq) and not sq.player and _hands(sq, v.global_position) > 0) \
			and jobs.start(v, seat.team).x > -9000 and not was.has("from"):
		was.merge({"from": _share(v), "began": now})
		seat.mend.here += 1
		_say(seat, now, "mending: a %s at %.0f%% where it stands, at %s" % [load(VEHICLE).KIND_NAME[v.kind],
			100.0 * was.from, _at(v.global_position)])


func _is_whole(seat: Dictionary, v: Variant, now: float) -> void:
	var was: Dictionary = seat.mend.still.get(v.get_instance_id(), {})
	seat.mend.still.erase(v.get_instance_id())
	if was.has("from"):
		seat.mend.whole += 1
		_say(seat, now, "mending: a %s is whole again where it stood, from %.0f%%, in %.0f s" % [
			load(VEHICLE).KIND_NAME[v.kind], 100.0 * was.from, now - was.began])


# --- Small things ---

func _groups(seat: Dictionary) -> Array:
	var force: Variant = seat.cmd.war.force
	return force._groups.get(force._k(seat.team), [])


func _share(v: Variant) -> float:
	return v.hp / v.max_hp()


func _owns(seat: Dictionary, o: Variant) -> bool:
	return is_instance_valid(o) and o.team == seat.team \
		and (seat.force < 0 or load(BOTS).seat_of(o) == seat.force)


func _apart(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _at(where: Vector3) -> String:
	return "(%.0f, %.0f)" % [where.x, where.z]


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])
