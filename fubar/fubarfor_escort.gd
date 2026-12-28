extends RefCounted
## A squad goes with FUBAR's digger to a new base. fubarfor.gd, beside this file, runs it every second of the match, inside
## his own turn. What it remembers is in seat.escort.
##
## GAMBIT sends his digger ahead to where his next base will be, and lets it found the base by itself if nobody else is near.
## In a player's match of 26 December 2026, 22:04, one was laid out at 4:09 and built 19 s later, and for a good minute nobody
## but the digger was there. Two men with a missile would have had both.
##
## So as soon as his digger is off to such a place, or a base of his in front is being built, the nearest squad with nothing
## else to do goes there. It goes as one of the game's own road guards: that way nothing else of his takes it, and once there
## the men look for cover and stay. If the place moves, they follow. They are free again when a barracks stands there and
## others of his are there too, two minutes after the base stands, or when nothing comes of it.
##
## GAMBIT sends the digger ahead for his second base in front before he may found it: until 5:30 he wants 26 men first. A squad
## that goes along that early only stands there. In a simulated match it was missing where men were bought by the squads he
## had, so that he had 25 for a while, and that base stood four minutes later than without it. So it goes when that is over.
##
## The digger waits for nobody: if no squad is free, it goes alone, and the first one to get free goes after it. Nor does one
## go where enough of his men are or are on their way to, as to a flag beside it.

const AHEAD := "res://scripts/logistics/gambit_digger.gd"
const DIGGERS := "res://scripts/logistics/rts_digger.gd"
const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const FACILITY := "res://scripts/logistics/facility.gd"
const OPS := "res://scripts/logistics/rts_ops.gd"
const BOTS := "res://scripts/logistics/rts_seat.gd"
const RETREAT := "res://scripts/ai/tactical_retreat.gd"

## The game's own number for a road guard.
const FEWEST := 3
## On foot about three minutes.
const FAR_M := 600.0
## So many others at the place, or on their way to it, are enough without it.
const ENOUGH := 4
const THERE_M := 60.0
## The game lets a base stand a little beside the place that was planned.
const SAME_M := 60.0
const MOVED_M := 10.0
const BARRACKS_M := 110.0
## GAMBIT's digger waits as long for his base before it drives home.
const WAY_S := 300.0
const STAYS_S := 120.0
const GONE_S := 15.0

var _off_for_good := false


func run(seat: Dictionary, now: float) -> bool:
	var his: Dictionary = seat.get_or_add("escort", {"on": {}, "done": [], "sent": 0, "why": ""})
	if _off_for_good or not _fits(seat.cmd, seat.team):
		his.why = "an update changed how a squad is sent"
		if not _off_for_good:
			print("[fubarfor] an update changed how a squad is sent to a new base: his digger goes alone")
		_off_for_good = true
		return true
	var place := _place(seat)
	if not his.on.is_empty():
		_stays(seat, his, place, now)
		return true
	if place == Vector3.INF:
		his.why = "his digger isn't off to a new base"
	elif his.done.any(func(was: Vector3) -> bool: return _off(was, place) <= SAME_M):
		his.why = "one has been there"
	elif _others(seat, place, null) + _on_their_way(seat, place) >= ENOUGH:
		his.why = "his men are there or go there"
	elif _first_men_go(seat, place):
		his.why = "his first men go there"
	else:
		var squad: Variant = _nearest(seat, place)
		his.why = "no squad is free"
		if squad != null:
			_send(seat, his, squad, place, now)
	return true


func give_back(seat: Dictionary) -> void:
	if seat.has("escort") and not seat.escort.on.is_empty():
		_free(seat, seat.escort.on)
	seat.erase("escort")


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("escort", {})
	return "" if his.get("why", "") == "" else "a squad with his digger: %s%s" % [his.why, ", sent so far: %d" % his.sent if his.sent > 0 else ""]


## Where he is about to have a new base, or Vector3.INF: a base in front that isn't built yet, then the place that GAMBIT has
## planned, then the one where his digger waits for it.
func _place(seat: Dictionary) -> Vector3:
	var cmd: Variant = seat.cmd
	var diggers: Array = load(DIGGERS).own_diggers(cmd, seat.team)
	if diggers.is_empty():
		return Vector3.INF
	for base: Variant in _bases(seat):
		if not base.built:
			return base.global_position
	var book: Dictionary = load(AHEAD)._st.get(seat.team, {})
	if not diggers.any(func(digger: Variant) -> bool: return digger.get_instance_id() == book.get("id", 0)):
		return Vector3.INF
	var plan: Dictionary = cmd._stakes.get(seat.team, {})
	if not plan.is_empty():
		return plan.at if plan.get("force", -1) in [-1, seat.force] else Vector3.INF
	return Vector3.INF if load(AHEAD).base_waits(cmd.economy, seat.team) else book.get("at", Vector3.INF)


func _send(seat: Dictionary, his: Dictionary, squad: Variant, at: Vector3, now: float) -> void:
	var cmd: Variant = seat.cmd
	var off := _off(squad.centre(), at)
	# A saved match has this, so it is plain data, as the game's own are.
	var op: Dictionary = cmd.ops._launch(seat.team, cmd.effective(seat.team), {"kind": load(OPS).Kind.ROAD_GUARD, "at": at, "watch": at,
		"squads": [squad], "why": "goes with the digger to a new base", "note": "a squad goes with the digger to a new base"})
	var key: int = cmd.ops._k(seat.team)
	cmd.ops._ops[key] = cmd.ops._ops.get(key, []) + [op]
	his.on = {"squad": squad, "op": op, "at": at, "since": now, "last": now, "stood": -1.0}
	his.sent += 1
	his.why = "on its way"
	_say(seat, now, "a squad of %d goes with his digger to his new base at (%.0f, %.0f), %.0f m off" % [squad.alive().size(), at.x, at.z, off])


func _stays(seat: Dictionary, his: Dictionary, place: Vector3, now: float) -> void:
	var on: Dictionary = his.on
	var ops: Variant = seat.cmd.ops
	if not is_instance_valid(on.squad) or on.squad.alive().is_empty():
		_ends(seat, his, now, "it is gone")
		return
	if not _runs(seat, on.op):
		_ends(seat, his, now, "the game called it off")
		return
	var base: Variant = _base_at(seat, on.at)
	if base != null:
		_moves(seat, on, base.global_position)
		if base.built:
			on.stood = now if on.stood < 0.0 else on.stood
			var others := _others(seat, on.at, on.squad)
			if others >= ENOUGH and _has_barracks(seat, on.at):
				_ends(seat, his, now, "the barracks stand, and %d others are there" % others)
				return
			if now - on.stood >= STAYS_S:
				_ends(seat, his, now, "the base has stood for %.0f s" % STAYS_S)
				return
	elif on.stood >= 0.0:
		_ends(seat, his, now, "the base is gone")
		return
	elif place != Vector3.INF:
		on.last = now
		_moves(seat, on, place)
	elif now - on.last >= GONE_S:
		_ends(seat, his, now, "nothing comes of the base")
		return
	if on.stood < 0.0 and now - on.since >= WAY_S:
		_ends(seat, his, now, "no base stands there after %.0f s" % WAY_S)
		return
	his.why = "it is there" if _off(on.squad.centre(), on.at) <= THERE_M else "on its way"
	# The game ends a guard whose road is quiet, and posts it wherever it is after four minutes.
	on.op.hot_t = ops._now()
	if on.op.phase == load(OPS).Phase.GO:
		on.op.since = ops._now()


func _moves(seat: Dictionary, on: Dictionary, at: Vector3) -> void:
	if _off(on.at, at) <= MOVED_M:
		return
	# The same guard sets out once more, for the new place.
	on.at = at
	on.op.merge({"phase": load(OPS).Phase.GO, "at": at, "watch": at}, true)
	var rules: Variant = seat.cmd.ops
	rules._guard_unpost(on.squad.alive())
	rules._order(on.squad, on.squad.Cmd.MOVE, at, load(COMMANDER).Task.GARRISON)


func _ends(seat: Dictionary, his: Dictionary, now: float, how: String) -> void:
	var on: Dictionary = his.on
	_say(seat, now, "the squad with his digger is free again after %.0f s: %s" % [now - on.since, how])
	_free(seat, on)
	his.done.append(on.at)
	his.on = {}
	his.why = how


func _free(seat: Dictionary, on: Dictionary) -> void:
	if not _runs(seat, on.op):
		return
	var ops: Variant = seat.cmd.ops
	var key: int = ops._k(seat.team)
	ops._guard_unpost(ops._op_men(on.op))
	ops._ops[key] = ops._ops[key].filter(func(op: Dictionary) -> bool: return not is_same(op, on.op))


func _runs(seat: Dictionary, op: Dictionary) -> bool:
	var ops: Variant = seat.cmd.ops
	return ops._ops.get(ops._k(seat.team), []).any(func(one: Dictionary) -> bool: return is_same(one, op))


## The nearest squad that GAMBIT has no use for.
func _nearest(seat: Dictionary, at: Vector3) -> Variant:
	var cmd: Variant = seat.cmd
	var best: Variant = null
	var least := FAR_M
	for squad: Variant in cmd.war._loose(cmd._my_squads(seat.team)):
		var off := _off(squad.centre(), at)
		if off < least and _may_go(seat, squad):
			least = off
			best = squad
	return best


func _may_go(seat: Dictionary, squad: Variant) -> bool:
	var cmd: Variant = seat.cmd
	var force: Variant = cmd.war.force
	var men: Array = squad.alive()
	var tasks: Dictionary = load(COMMANDER).Task
	return men.size() >= FEWEST and not squad.player and not squad.medical and not squad.ride_on \
		and cmd._plan.get(squad.get_instance_id(), {}).get("task", tasks.RESERVE) in [tasks.RESERVE, tasks.MUSTER, tasks.SCREEN, tasks.GARRISON] \
		and not [&"gambit_ambush", &"recon", &"wreck_crew"].any(squad.has_meta) \
		and not squad.in_contact() and not load(RETREAT).retreating(squad) and not cmd.ops.holds_squad(squad) \
		and not cmd.war.is_picket(seat.team, squad) and not cmd.war.stuck_out(squad) \
		and (cmd.get("mounted") == null or not cmd.mounted.holds_squad(squad)) \
		and (force == null or not force.out_with_group(squad) and not force.holds_section(squad)) \
		and men.all(func(man: Variant) -> bool:
			return man.body.carrier == null and man.body.on_gun == null and not man.suspended and not man.build_ordered) \
		and not _is_at_a_base(seat, squad) and not _holds_a_flag(seat, squad)


## Whether GAMBIT has it at one of his bases: against those who are taking it, or because the base is empty.
func _is_at_a_base(seat: Dictionary, squad: Variant) -> bool:
	var id: int = squad.get_instance_id()
	var gambit: Variant = seat.cmd.war._gambit_of(seat.team)
	return gambit != null and gambit.home.homes.values().any(func(one: Dictionary) -> bool: return id in one.sqs or one.watch == id)


## Whether a flag of his side's would have nobody left.
func _holds_a_flag(seat: Dictionary, squad: Variant) -> bool:
	var points: Variant = seat.cmd.net.points
	return points != null and points.points.any(func(flag: Variant) -> bool:
		return flag.holder == seat.team and _off(squad.centre(), flag.at) <= THERE_M and _others(seat, flag.at, squad) == 0)


func _first_men_go(seat: Dictionary, at: Vector3) -> bool:
	var first: Dictionary = seat.get("farther", {})
	return first.get("step", "") in ["starts", "gathers", "goes in"] and _off(first.flag.at, at) <= BARRACKS_M


## How many men of his side are there, but for this squad's.
func _others(seat: Dictionary, at: Vector3, but: Variant) -> int:
	return seat.cmd.game.soldiers.filter(func(man: Variant) -> bool:
		return is_instance_valid(man) and seat.cmd.net.can_stake(man, seat.team) and _off(man.global_position, at) <= THERE_M \
			and (but == null or man.brain == null or man.brain.squad != but)).size()


## Those of his squads that have an order to a place near by, but aren't there yet.
func _on_their_way(seat: Dictionary, at: Vector3) -> int:
	return seat.cmd._my_squads(seat.team).reduce(func(sum: int, squad: Variant) -> int:
		var goes_to: Vector3 = seat.cmd._plan.get(squad.get_instance_id(), {}).get("at", Vector3.INF)
		return sum + (squad.alive().size() if _off(goes_to, at) <= THERE_M and _off(squad.centre(), at) > THERE_M else 0), 0)


func _base_at(seat: Dictionary, at: Vector3) -> Variant:
	for base: Variant in _bases(seat):
		if _off(base.global_position, at) <= SAME_M:
			return base
	return null


## His own in front, those that are still being built included.
func _bases(seat: Dictionary) -> Array:
	var net: Variant = seat.cmd.net
	return net.fobs.filter(func(base: Variant) -> bool:
		return _is_his(seat, base) and base.hp > 0.0 and not base.post and not base.og and not net.is_main_fob(base))


func _has_barracks(seat: Dictionary, at: Vector3) -> bool:
	return seat.cmd.net.facilities.any(func(shed: Variant) -> bool:
		return _is_his(seat, shed) and shed.kind == load(FACILITY).Kind.BARRACKS and shed.built and shed.hp > 0.0 \
			and _off(shed.global_position, at) <= BARRACKS_M)


func _is_his(seat: Dictionary, what: Variant) -> bool:
	return is_instance_valid(what) and what.team == seat.team and (seat.force < 0 or load(BOTS).seat_of(what) == seat.force)


## Before GAMBIT leads there is nobody to ask.
static func _has_homes(gambit: Variant) -> bool:
	return gambit == null or (gambit.get("home") != null and gambit.home.get("homes") is Dictionary)


static func _fits(cmd: Variant, team: int) -> bool:
	return cmd.get("ops") != null and cmd.ops.get("_ops") is Dictionary \
		and ["_launch", "_order", "_guard_unpost", "_op_men", "_k", "_now", "holds_squad"].all(cmd.ops.has_method) \
		and load(OPS).get("Kind") is Dictionary and load(OPS).Kind.has("ROAD_GUARD") and load(OPS).Phase.has("GO") \
		and cmd.get("_plan") is Dictionary and cmd.get("_stakes") is Dictionary and ["effective", "_my_squads"].all(cmd.has_method) \
		and cmd.get("war") != null and ["_loose", "is_picket", "stuck_out", "_gambit_of"].all(cmd.war.has_method) \
		and _has_homes(cmd.war._gambit_of(team)) \
		and ["can_stake", "is_main_fob"].all(cmd.net.has_method) and "soldiers" in cmd.game \
		and ResourceLoader.exists(AHEAD) and load(AHEAD).get("_st") is Dictionary and cmd.get("economy") != null \
		and load(AHEAD).get_script_method_list().any(func(rule: Dictionary) -> bool: return rule.name == "base_waits" and rule.args.size() == 2) \
		and ResourceLoader.exists(RETREAT)


static func _off(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])
