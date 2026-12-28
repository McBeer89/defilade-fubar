extends RefCounted
## FUBAR's first base goes to the rich place on his half, or else his digger founds one more base there later. fubarfor.gd,
## beside this file, runs it every second of the match, inside his own turn. What it remembers is in seat.rich.
##
## Every map has a place on each side's half where a truck brings up to two and a half times as much. GAMBIT goes there
## when he can, but his bases keep 230 m apart, and so he never gets one that lies nearer than that to his headquarters or
## to another base of his. A player's may stand 184 m apart, and so may this one. Nearer than that nobody can build there.
##
## **His first base.** GAMBIT plans it in the first seconds, and on the rich place only if that is at most 500 m from his
## headquarters and costs him 25 s at most. On the large maps it lies farther out, so in half of a player's matches both
## generals had their first base on ordinary ground, where it brought 1,100 to 1,450 supply in ten minutes. On a rich place
## it was 2,500 to 3,300. So it may cost more seconds here, as long as it doesn't lie farther back than where GAMBIT planned
## it. GAMBIT's own rules then found it and send the digger. The log says at the start what came of it.
##
## **One more later.** His digger goes alone: the game counts it as men on the spot, and it digs the base too. It leaves once
## he has two bases in front and nothing is left to build. That base counts for GAMBIT like any other.

const BOTS := "res://scripts/logistics/rts_seat.gd"
const DIGGERS := "res://scripts/logistics/rts_digger.gd"
const PURSE := "res://scripts/logistics/gambit_purse.gd"
const FACILITY := "res://scripts/logistics/facility.gd"
const RICH := "res://scripts/logistics/gambit_rich.gd"

## So much later than where GAMBIT planned it, by the digger's way, and so far from his headquarters his first base may lie.
const FIRST_LATE_S := 75.0
const FIRST_M := 700.0
## GAMBIT plans none any more after this.
const FIRST_BY_S := 240.0
## Afterwards his digger is on its way to the planned place: in a match that was loaded, or a seat taken over late.
const PLAN_IS_NEW_S := 10.0

const FRONT_BASES := 2
## As far as GAMBIT lets a digger go for a base. On the large maps the place lies far out: in one of a player's matches of
## 26 December 2026 GAMBIT had a base on his 702 m from its headquarters, while FUBAR's own limit of 460 m kept him off his.
const TRIP_M := 900.0
## Farther from his headquarters than this his first factory comes first. In two of three simulated matches on a large map
## the digger was away when that was laid out, and it stood two minutes later.
const NEAR_M := 460.0
## It is on his half if the enemy's gate is this many times as far off as his own. The one in the middle isn't.
const HALF := 1.2
## A base this near makes the place taken, his headquarters too.
const TAKEN_M := 60.0
## The nearer to its middle, the more a truck brings: 1.85 times as much there, 1.3 times 30 m from it, 0.75 from 60 m on.
const FROM_MIDDLE: Array[float] = [0.0, 6.0, 12.0, 18.0, 24.0, 30.0]
const ROUND := 16
const THERE_M := 25.0
const LOOK_S := 10.0
## Where nothing can stand so near to the middle, he looks farther out only then: each place asked for goes through every house.
const FARTHER_S := 1.0
## Something else turns the digger away now and then.
const AGAIN_S := 2.0
## The longest way takes it some 210 s.
const TRY_S := 300.0
const REST_S := 60.0
const MOST_TRIES := 4

## Which seat goes for a place: [match, side, place] -> seat. Two of him on a side don't both go.
var _claims := {}


func run(seat: Dictionary, now: float) -> bool:
	var his: Dictionary = seat.get_or_add("rich", {"at": Vector3.INF, "claim": [], "since": 0.0, "sent": -INF, "look": 0.0, "ring": 0, "tries": 0,
		"why": "", "no": "", "first": ""})
	if his.first == "":
		his.first = _first_base(seat, now)
		if his.first != "":
			_say(seat, now, his.first)
	if his.tries < 0:
		return true
	if not _fits(seat.cmd):
		his.tries = -1
		print("[fubarfor] an update changed how a base is founded: he leaves the rich place on his half alone")
		return true
	if his.claim.is_empty() and now >= his.look and his.tries < MOST_TRIES:
		his.look = now + LOOK_S
		_set_out(seat, his, now)
	if his.claim.is_empty():
		return true
	var cmd: Variant = seat.cmd
	var digger: Variant = _digger(seat, his.at)
	if digger == null:
		_leave(seat, his, now, "his digger is lost or hides")
	elif now - his.since >= TRY_S:
		_leave(seat, his, now, "the money for it didn't come in" if _off(digger.global_position, his.at) <= THERE_M else "it took too long")
	elif load(PURSE).hot(cmd, seat.team, his.at):
		_leave(seat, his, now, "enemies are near")
	elif cmd.net.placement_error(his.at, seat.team, true) != "":
		_leave(seat, his, now, "nothing can be built there any more")
	elif cmd.net.balance(seat.team) >= cmd.net.fob_price(seat.team) and cmd.net.men_near(his.at, seat.team):
		if cmd.net.build_fob(his.at, seat.team, true) == null:
			_leave(seat, his, now, "the game refused it")
		else:
			_leave(seat, his, now, "")
	elif _off(digger.global_position, his.at) > THERE_M and _off(digger.dest, his.at) > THERE_M and now - his.sent >= AGAIN_S:
		his.sent = now
		digger.order_to(his.at)
	return true


func give_back(seat: Dictionary) -> void:
	_claims.erase(seat.get("rich", {}).get("claim"))
	seat.erase("rich")


## Why he doesn't go for one now. What he does the log has when it happens.
func line(seat: Dictionary) -> String:
	var why: String = seat.get("rich", {}).get("why", "")
	return "" if why == "" else "no base on a rich place: " + why


## Where his first base goes, for the log, or nothing as long as GAMBIT hasn't planned it.
func _first_base(seat: Dictionary, now: float) -> String:
	var cmd: Variant = seat.cmd
	if not _fits_first(cmd):
		return "his first base stays where GAMBIT plans it: an update changed how"
	if cmd.net.fobs.any(func(base: Variant) -> bool: return _is_his(seat, base) and not _is_main(cmd.net, base)):
		return "his first base stays where GAMBIT founded it"
	if not cmd._stakes.has(seat.team):
		return "" if now < FIRST_BY_S else "GAMBIT has planned no first base"
	var plan: Dictionary = cmd._stakes[seat.team]
	var planned: Vector3 = plan.at
	if cmd._now() - float(plan.t) > PLAN_IS_NEW_S or not int(plan.get("force", -1)) in [-1, seat.force]:
		return "his first base stays at (%.0f, %.0f): his digger is on its way there" % [planned.x, planned.z]
	var places := "Rich places: %s." % ", ".join(cmd.game.arena.flags.map(func(spot: Vector3) -> String: return "(%.0f, %.0f)" % [spot.x, spot.z]))
	var found := _first_place(seat, planned)
	if found.at == Vector3.INF:
		return "his first base stays at (%.0f, %.0f), where GAMBIT planned it: %s. %s" % [planned.x, planned.z, found.why, places]
	cmd._stakes.erase(seat.team)
	cmd._start_base(seat.team, found.at)
	var at: Vector3 = cmd._stakes.get(seat.team, found).at
	# What GAMBIT does with a rich place he has chosen himself: his digger's way there counts as the party's, he founds none
	# short of it, and his third base needs no more men than usual.
	load(RICH)._st.get_or_add(seat.team, {}).fubarfor_first = at
	var front: Variant = cmd.war.force.frontal(seat.team) if cmd.war.force != null else null
	if front != null and front.gambit != null:
		front.gambit.purse.depot = at
	return "his first base goes to the rich place at (%.0f, %.0f), %.0f s later than at (%.0f, %.0f), and brings %.1f times as much a minute. %s" % [
		at.x, at.z, found.late, planned.x, planned.z, found.pays, places]


## The rich place that pays the most as his first base, by GAMBIT's own reckoning, or why there is none.
func _first_place(seat: Dictionary, planned: Vector3) -> Dictionary:
	var cmd: Variant = seat.cmd
	var net: Variant = cmd.net
	var rich: Script = load(RICH)
	var theirs: Vector3 = cmd._enemy_ground(seat.team)
	var flags: Array = rich.even_flags(net, cmd._gate_of(seat.team), theirs)
	var home: Vector3 = rich._nearest(net, seat.team, planned)
	var least: float = rich.rate(net, seat.team, planned)
	var best := {"at": Vector3.INF, "why": "none lies on his half", "pays": 0.0, "late": 0.0}
	for spot: Vector3 in _spots(seat):
		var no := ""
		var at := Vector3.INF
		var late := 0.0
		if _off(spot, planned) <= TAKEN_M:
			no = "that is a rich place"
		elif flags.any(func(flag: Vector3) -> bool: return _off(flag, spot) <= rich.EVEN_R):
			no = "the other lies beside a flag in the middle"
		else:
			at = rich.spot(cmd, seat.team, spot, 1)
			if at == Vector3.INF:
				no = "nothing can stand on the other"
			else:
				var way: float = rich.way(net, home, at)
				late = (way - rich.way(net, home, planned)) / rich.DRIVE_MPS
				if _off(theirs, at) > _off(theirs, planned):
					no = "the other lies farther back"
				elif way > FIRST_M or late > FIRST_LATE_S:
					no = "the other is %.0f m off and would stand %.0f s later" % [way, late]
				elif load(PURSE).hot(cmd, seat.team, at):
					no = "enemies are near the other"
				elif not rich.driven(cmd, seat.team, at):
					# Without one that is near and has nothing to build, GAMBIT would send men on foot.
					no = "his digger isn't free for the other"
				elif rich.far_round(cmd, seat.team, 1, at, flags):
					no = "the way to the other goes far round"
		var pays: float = rich.rate(net, seat.team, at) / maxf(least, 0.01) if no == "" else 0.0
		if no == "" and pays < rich.MORE:
			no = "the other brings only %.1f times as much" % pays
		if no == "" and pays > best.pays:
			best = {"at": at, "why": "", "pays": pays, "late": late}
		elif best.at == Vector3.INF:
			best.why = no
	return best


func _set_out(seat: Dictionary, his: Dictionary, now: float) -> void:
	var cmd: Variant = seat.cmd
	if cmd.game.get("arena") == null or load(PURSE).ending(cmd.game):
		his.why = ""
		return
	his.why = _is_busy(seat)
	if his.why != "":
		his.ring = 0
		return
	var spots := _spots(seat)
	var free := spots.filter(func(spot: Vector3) -> bool: return not _has_base(cmd.net, spot))
	if free.is_empty():
		his.ring = 0
		his.why = "none for him to take" if spots.is_empty() else "there is one already"
		return
	var metres := FROM_MIDDLE[his.ring]
	# The reason holds for all distances from the middle together.
	if his.ring == 0:
		his.no = "nothing can stand there"
	his.ring = (his.ring + 1) % FROM_MIDDLE.size()
	if his.ring > 0:
		his.look = now + FARTHER_S
	for spot: Vector3 in free:
		if _from_home(seat, spot) > NEAR_M and not _has_factory(seat):
			his.no = "his first factory comes first"
			continue
		var claim := [cmd.game.get_instance_id(), seat.team, spot]
		var at := _place(cmd, seat.team, spot, metres)
		if _claims.has(claim):
			his.no = "another seat of his is on it"
			continue
		if at == Vector3.INF:
			continue
		if load(PURSE).hot(cmd, seat.team, at):
			his.no = "enemies are near it"
			continue
		var digger: Variant = _digger(seat, at)
		if digger == null:
			# With one he begins at the middle again: it pays the most.
			his.merge({"why": "no digger is free", "ring": 0, "look": now + LOOK_S}, true)
			return
		if _off(digger.global_position, at) > TRIP_M:
			his.no = "his digger is too far from it"
			continue
		_claims[claim] = seat.force
		his.merge({"at": at, "claim": claim, "since": now, "sent": -INF, "ring": 0, "tries": his.tries + 1}, true)
		_say(seat, now, "his digger goes to found a base on the rich place at (%.0f, %.0f), %.0f m off" % [at.x, at.z,
			_off(digger.global_position, at)])
		return
	his.why = his.no


## Founded, or given up for this reason. Then the digger is GAMBIT's again.
func _leave(seat: Dictionary, his: Dictionary, now: float, why: String) -> void:
	_claims.erase(his.claim)
	his.claim = []
	his.why = why
	his.look = now + REST_S
	_say(seat, now, "%s, %.0f s after his digger set out" % ["base founded on the rich place" if why == "" else
		"no base on the rich place: " + why, now - his.since])


## What he has to do first, or nothing: his bases in front, all that is to be built, and a party out for another base.
func _is_busy(seat: Dictionary) -> String:
	var net: Variant = seat.cmd.net
	var his: Array = (net.fobs + net.facilities).filter(func(one: Variant) -> bool: return _is_his(seat, one))
	if seat.cmd.staking_party(seat.team) or not his.all(func(one: Variant) -> bool: return one.built):
		return "something else is to be built first"
	# The game's lists have a type each: one asked for something of another kind reports an error every time.
	var front: Array = net.fobs.filter(func(one: Variant) -> bool: return _is_his(seat, one) and not one.post and not _is_main(net, one))
	return "" if front.size() >= FRONT_BASES else "he needs %d bases in front first" % FRONT_BASES


## The rich places on his half, the nearest to his headquarters first. One nearer to a player's of his side is theirs.
func _spots(seat: Dictionary) -> Array:
	var cmd: Variant = seat.cmd
	var bots: Script = load(BOTS)
	var bases: Array = cmd.net.fobs.filter(func(base: Variant) -> bool: return is_instance_valid(base) and base.hp > 0.0)
	var mains: Array = bases.filter(func(base: Variant) -> bool: return base.team == seat.team and _is_main(cmd.net, base))
	var off := func(spot: Vector3, those: Array) -> float:
		return those.reduce(func(least: float, base: Variant) -> float: return minf(least, _off(base.global_position, spot)), INF)
	var own: Array = mains.filter(func(base: Variant) -> bool: return _is_his(seat, base))
	var players: Array = mains.filter(func(base: Variant) -> bool:
		return not _is_his(seat, base) and bots.person(cmd.game, seat.team, bots.seat_of(base)))
	var spots: Array = cmd.game.arena.flags.filter(func(spot: Vector3) -> bool:
		return off.call(spot, own) <= off.call(spot, players) \
			and _off(cmd._enemy_ground(seat.team), spot) >= _off(cmd._gate_of(seat.team), spot) * HALF)
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return off.call(a, own) < off.call(b, own))
	return spots


func _from_home(seat: Dictionary, spot: Vector3) -> float:
	return seat.cmd.net.fobs.reduce(func(least: float, base: Variant) -> float:
		return minf(least, _off(base.global_position, spot)) if _is_his(seat, base) and _is_main(seat.cmd.net, base) else least, INF)


## One that stands: he goes for no place while anything of his is still to be built.
func _has_factory(seat: Dictionary) -> bool:
	var factory: int = load(FACILITY).Kind.FACTORY
	return seat.cmd.net.facilities.any(func(shed: Variant) -> bool: return _is_his(seat, shed) and shed.kind == factory)


func _has_base(net: Variant, spot: Vector3) -> bool:
	return net.fobs.any(func(base: Variant) -> bool:
		return is_instance_valid(base) and base.hp > 0.0 and _off(base.global_position, spot) <= TAKEN_M)


## A place this far from the middle where a player could build.
func _place(cmd: Variant, team: int, spot: Vector3, metres: float) -> Vector3:
	for i in ROUND if metres > 0.0 else 1:
		var at := Vector3(spot.x, 0.0, spot.z) + Vector3(metres, 0.0, 0.0).rotated(Vector3.UP, TAU * i / ROUND)
		if cmd.net.placement_error(at, team, true) == "":
			return at
	return Vector3.INF


## His nearest digger that isn't running from fire, or null.
func _digger(seat: Dictionary, to: Vector3) -> Variant:
	var best: Variant = null
	for one: Variant in load(DIGGERS).own_diggers(seat.cmd, seat.team):
		if one.digger != null and one.digger._shy_t <= 0.0 \
				and (best == null or _off(one.global_position, to) < _off(best.global_position, to)):
			best = one
	return best


func _is_his(seat: Dictionary, one: Variant) -> bool:
	return is_instance_valid(one) and one.team == seat.team and one.hp > 0.0 and (seat.force < 0 or load(BOTS).seat_of(one) == seat.force)


func _is_main(net: Variant, base: Variant) -> bool:
	return base.og or net.is_main_fob(base)


static func _fits(cmd: Variant) -> bool:
	return cmd.has_method("staking_party") and cmd.has_method("_enemy_ground") and cmd.has_method("_gate_of") \
		and ["placement_error", "build_fob", "men_near", "fob_price", "balance", "is_main_fob"].all(cmd.net.has_method) \
		and ResourceLoader.exists(PURSE)


## An update could change how GAMBIT plans his first base. Then that one stays his, and the later one goes on.
static func _fits_first(cmd: Variant) -> bool:
	if cmd.game.get("arena") == null or cmd.get("_stakes") == null or not cmd.has_method("_start_base") or not cmd.has_method("_now") or not ResourceLoader.exists(RICH):
		return false
	var rich: Script = load(RICH)
	var takes := {}
	for one: Dictionary in rich.get_script_method_list():
		takes[one.name] = one.args.size()
	var wants := {"even_flags": 3, "rate": 3, "spot": 4, "way": 3, "far_round": 5, "driven": 3, "_nearest": 3}
	return wants.keys().all(func(name: String) -> bool: return takes.get(name) == wants[name]) and rich.get("_st") is Dictionary \
		and rich.get_script_constant_map().has_all(["EVEN_R", "MORE", "DRIVE_MPS"])


static func _off(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])
