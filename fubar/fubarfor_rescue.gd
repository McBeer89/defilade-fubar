extends RefCounted
## Help from far off for FUBAR's bases behind the lines, and a base that has fallen is taken back. fubarfor.gd, beside
## this file, runs it every second of the match, inside his own turn. What it remembers is in seat.rescue.
##
## A raid on a base takes at least a minute from the first enemies near it to its fall, and mostly two or three. Its
## owner had 0 men within 46 m each time a base fell in 19 recorded matches, but mostly 14 to 80 within 350 m.
## fubarfor_alarm.gd sends one or two squads from within 250 m, and at his headquarters there are often none.
##
## So this lends men of whole squads from further off, the nearest first, until there are EDGE times as many as the
## enemies he knows of. A squad that gathers for an attack counts too, and so do the guards of quiet flags and bases. A
## flag keeps two men. Of an attack that has set off already, only the squads that are still near the base stay.
##
## Each man gets an order of his own: he runs there, some 4 m a second, and doesn't stop to fight. They don't wait for
## each other: in 128 staged raids that saved no base, for whoever is there first stops the enemy's clock.
##
## A base that has fallen costs its loser 25 tickets, so it does the same to the enemy when he takes it back. Mostly 2
## to 9 raiders were still there two minutes later. It takes 30 s on the base with no living enemy within 46 m. Here
## there is no clock to stop, and men who come one by one against more enemies fall quickly. So they gather GATHER_M off
## and go in together once they are enough.
##
## The front base is the army's business, unless it is his headquarters. The headquarters' own three guards never leave.
## An order is a man's own, so his squad keeps its job. fubarfor_hold.gd may take a man over from here for the last
## steps. The mark on a man is for a saved match: it has his order, but not this part's memory.

const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const FORCE := "res://scripts/logistics/rts_force.gd"
const ODDS := "res://scripts/logistics/rts_estimator.gd"
const WATCH := "res://scripts/logistics/exp_base_watch.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"
const BRAIN := "res://scripts/ai/soldier_brain.gd"
const ASSAULT := "user://mods/fubar/fubarfor_assault.gd"
const HOLD := "user://mods/fubar/fubarfor_hold.gd"

const MARK := &"fubar_rescue"

## Enemies this near a base count, for so long after he has last seen them. Two of them are a raid.
const RING := 130.0
const SEEN_S := 60.0
## For a base that has fallen it is longer: nobody of his is there any more to see them.
const SEEN_BACK_S := 180.0
const RAID := 2
## His fighting men this near defend it already.
const HOME := 60.0
## As many men for each enemy go. They set off even when there are fewer, for others may follow and the guards shoot
## some of the raiders, but not when there isn't one for every two. MOST men at a time.
const EDGE := 1.5
const LEAST := 0.5
const MOST := 20
## How far off they may be, in a straight line: a run of up to three minutes. Raids by 8 to 16 men took four to five.
const FAR := 700.0
const FAR_BACK := 700.0
## A flag keeps so many of its guards. A flag or a base whose guards leave has had no enemy this near for SEEN_S.
const STAY := 2
const QUIET_R := 200.0
## Of an attack that has set off, a squad this near the base stays. In staged raids 9 to 12 men marched off from beside
## his headquarters with the enemy 100 m from it, and it fell.
const PASSING := 150.0

## To take a base back they gather this far from it and not this near to an enemy.
const GATHER_M := 70.0
const AWAY_M := 55.0
## They are there when they are this near.
const THERE_M := 25.0
## Around the base they stand as far off as fubarfor_hold.gd has its men: an owner within 46 m stops the enemy's clock.
const INSIDE_M := 36.0
const COVER_M := 7.0
const TURN_DEG := 12.0
const TRIES := 30
const APART_M := 4.0
const GOLDEN := 0.618
## Taking one back takes at least so many. When nobody has seen an enemy within DEFENDS_M of it for CLEAR_S, half of
## those who are there go onto it, but at least ONTO.
const LEAST_BACK := 3
const DEFENDS_M := 46.0
const CLEAR_S := 8.0
const ONTO := 3

## The raid is over when he has known of no enemy there for CALM_S. He gives a fallen base up BACK_S after the first men
## have set off, or when nobody could for as long. After they have gone in, he also does when they have had fewer men than
## LOSING for each enemy for LOSING_S.
const CALM_S := 20.0
const BACK_S := 300.0
const LOSING := 0.7
const LOSING_S := 15.0
const REST_S := 30.0

## A man runs for 40 s at most on one order, so he gets it again every RENEW_S, and AGAIN_S after he has stopped. Without
## having come NEARER_M nearer after AGAIN orders he stays with his squad, and somebody else goes.
const ROOM_M := 3.0
const RENEW_S := 30.0
const AGAIN_S := 3.0
const NEARER_M := 10.0
const AGAIN := 3

const NOBODY := "nobody near"
const TOO_MANY := "too many enemies"

## fubarfor_hold.gd knows who can leave his squad for a while, and who has something to do that needs him.
var _hold: Object = load(HOLD).new()


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("rescue"):
		seat.rescue = {"on": {}, "own": {}, "rest": {}, "men": {}, "times": 0, "went": 0, "held": 0, "fell": 0,
			"tries": 0, "back": 0, "given_up": 0, "lost": 0, "why": {}}
		_free_left_behind(seat)
	var his: Dictionary = seat.rescue
	his.men.clear()
	_look_for_fallen(seat, now)
	for id: int in his.own:
		if not his.on.has(id) and now >= his.rest.get(id, 0.0) and _needs_help(seat, his.own[id]):
			his.on[id] = _new(his.own[id], now, false)
	for id: int in his.on.keys():
		if not _lead(seat, his.on[id], now):
			his.on.erase(id)
			his.rest[id] = now + REST_S
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("rescue", {})
	if his.get("times", 0) + his.get("tries", 0) == 0 and his.get("why", {}).is_empty():
		return ""
	var out := "help for raided bases: %d times, held %d, fell %d, fallen bases gone for: %d, taken back %d, given up %d, " % [
		his.times, his.held, his.fell, his.tries, his.back, his.given_up] + "men sent %d, lost %d" % [his.went, his.lost]
	for why: String in his.why:
		out += ", nobody sent %d times: %s" % [his.why[why], why]
	return out


## The men go back to their squads when the seat isn't his any more.
func give_back(seat: Dictionary) -> void:
	for one: Dictionary in seat.get("rescue", {}).get("on", {}).values():
		_let_all_go(one)
	seat.erase("rescue")


# --- Which bases ---

func _new(place: Dictionary, now: float, back: bool) -> Dictionary:
	return {"id": place.id, "at": place.at, "name": place.name, "back": back, "since": now, "heard": now, "stage": "",
		"rally": Vector3.INF, "losing": -1.0, "men": {}, "orders": {}, "onto": {}, "cant": {}, "went": 0,
		"lost": 0, "why": ""}


## Remembers his finished bases, so that he sees when one of them isn't his any more. The men on their way to a raided
## base take it back when it falls before they are there.
func _look_for_fallen(seat: Dictionary, now: float) -> void:
	var his: Dictionary = seat.rescue
	for id: int in his.own.keys():
		var base: Variant = instance_from_id(id) if is_instance_id_valid(id) else null
		if base != null and base.team == seat.team:
			continue
		var place: Dictionary = his.own[id]
		his.own.erase(id)
		var one: Dictionary = his.on.get(id, {})
		if one.get("went", 0) > 0:
			his.fell += 1
			_say(seat, now, "%s has fallen %.0f s after the enemy came, %d of the %d men who went are lost" % [one.name,
				now - one.since, one.lost, one.went])
		if base == null:
			continue
		his.on[id] = _new(place, now, true)
		if not one.get("men", {}).is_empty():
			his.on[id].merge({"men": one.men, "orders": one.orders, "went": one.men.size()}, true)
			his.tries += 1
	var front: Variant = seat.cmd.war._front_base(seat.team)
	for base: Variant in seat.cmd.net.fobs:
		if _hold._is_his(seat, base) and base.built and base.get("post") != true:
			var at: Vector3 = base.global_position
			his.own[base.get_instance_id()] = {"id": base.get_instance_id(), "at": at,
				"rear": base != front or seat.cmd.net.is_main_fob(base), "name": "the base at %.0f,%.0f" % [at.x, at.z]}


func _needs_help(seat: Dictionary, place: Dictionary) -> bool:
	return place.rear and _foes(seat, place.at, RING, SEEN_S) >= RAID


# --- One base ---

## False when it is over.
func _lead(seat: Dictionary, one: Dictionary, now: float) -> bool:
	for who: int in one.men.keys():
		var man: Variant = one.men[who]
		if _hold._is_down(man):
			one.lost += 1
			seat.rescue.lost += 1
			_let_go(one, who)
		elif man.has_meta(_hold.MARK) or not _hold._stays(seat, man):
			_let_go(one, who)
	var base: Variant = instance_from_id(one.id) if is_instance_id_valid(one.id) else null
	if base == null or base.hp <= 0.0:
		return _finish(seat, one, "is destroyed", now)
	var foes := _foes(seat, one.at, RING, SEEN_BACK_S if one.back else SEEN_S)
	var home := _home(seat, one.at, one.men).size()
	var clock: bool = not one.back and base.capture_t > 0.0 and base.capture_team != seat.team
	if clock or foes > 0:
		one.heard = now
	if one.back:
		if base.team == seat.team:
			seat.rescue.back += 1
			return _finish(seat, one, "is his again", now)
		var losing: bool = one.stage in ["in", "onto"] and home + one.men.size() < LOSING * foes
		one.losing = -1.0 if not losing else one.losing if one.losing >= 0.0 else now
		if now - one.since > BACK_S or (losing and now - one.losing >= LOSING_S):
			seat.rescue.given_up += int(one.went > 0)
			return _finish(seat, one, "is given up", now)
	elif now - one.heard > CALM_S:
		seat.rescue.held += int(one.went > 0)
		return _finish(seat, one, "is safe", now)
	_send_more(seat, one, foes, home, now)
	_choose_stage(seat, one, foes, home, now)
	for who: int in one.men.keys():
		_keep_going(seat, one, who, now)
	for who: int in one.men:
		seat.rescue.men[who] = one.id
		_hold._dont_call_back(one.men[who].squad)
	return true


func _finish(seat: Dictionary, one: Dictionary, what: String, now: float) -> bool:
	_let_all_go(one)
	if one.went > 0:
		_say(seat, now, "%s %s after %.0f s, %d of the %d men who went are lost" % [one.name, what, now - one.since, one.lost,
			one.went])
	elif one.why != "":
		seat.rescue.why[one.why] = seat.rescue.why.get(one.why, 0) + 1
	return false


## Whole squads, the nearest first, until they are enough. The first ones only go when all of those who can come are at
## least LEAST for each enemy.
func _send_more(seat: Dictionary, one: Dictionary, foes: int, home: int, now: float) -> void:
	var able := _able(seat, one)
	# Those who only wait at the base don't defend it before they are told to: they would leave with their squad.
	var idle := 0
	for lent: Dictionary in able:
		idle += lent.men.filter(func(man: Variant) -> bool: return _off(man, one.at) <= HOME).size()
	var ours: int = home - idle + one.men.size()
	var lack := ceili(EDGE * foes) - ours
	if one.back:
		lack = maxi(lack, LEAST_BACK - one.men.size())
	lack = mini(lack, MOST - one.men.size())
	if lack <= 0:
		return
	var most := 0
	for lent: Dictionary in able:
		most += lent.men.size()
	if one.went == 0:
		one.why = NOBODY if most < (LEAST_BACK if one.back else 1) \
			else TOO_MANY if ours + most < LEAST * foes else ""
		if one.why != "":
			return
	var squads := 0
	var from := ""
	var sent := 0
	var last := 0.0
	for lent: Dictionary in able:
		if sent >= lack:
			break
		for man: Variant in lent.men:
			one.men[man.get_instance_id()] = man
			man.set_meta(MARK, true)
		squads += 1
		var attack := _attack(seat, lent.sq)
		if not attack.is_empty():
			from += ", %d men from attack %s" % [lent.men.size(),
				"C%d" % attack.op if attack.get("op", 0) != 0 else "F%d" % attack.id]
		sent += lent.men.size()
		last = lent.off
	if sent == 0:
		return
	if one.went == 0:
		seat.rescue["tries" if one.back else "times"] += 1
		if one.back:
			one.since = now
	one.went += sent
	seat.rescue.went += sent
	_say(seat, now, "%s %s: %d men of %d squads go there, from %.0f to %.0f m off. %d of his are there, %d enemies%s" % [
		one.name, "has fallen" if one.back else "is raided", sent, squads, able[0].off, last, home, foes, from])


## "in": to their places around the base. To take one back they wait for each other first ("gather"), and in the end some
## stand on it ("onto").
func _choose_stage(seat: Dictionary, one: Dictionary, foes: int, home: int, now: float) -> void:
	if one.men.is_empty():
		one.stage = ""
	elif one.stage in ["in", "onto"]:
		var there: Array = one.men.values().filter(func(man: Variant) -> bool: return _off(man, one.at) <= DEFENDS_M)
		if one.back and _foes(seat, one.at, DEFENDS_M, CLEAR_S) == 0:
			one.stage = "onto"
			there.sort_custom(func(a: Variant, b: Variant) -> bool: return _off(a, one.at) < _off(b, one.at))
			for man: Variant in there:
				if one.onto.size() < maxi(ceili(one.men.size() / 2.0), ONTO):
					one.onto[man.get_instance_id()] = true
	elif not one.back or foes == 0:
		one.stage = "in"
	else:
		if one.stage != "gather":
			one.stage = "gather"
			one.rally = _rally(seat, one)
		var here: int = one.men.values().filter(func(man: Variant) -> bool:
			return _apart(man.body.global_position, one.rally) <= THERE_M or _off(man, one.at) <= HOME).size()
		if home + here >= EDGE * foes:
			one.stage = "in"
			_say(seat, now, "%d men go in at %s together, against %d" % [here, one.name, foes])


## On the side most of them come from, or else as near to that as he knows of no enemy.
func _rally(seat: Dictionary, one: Dictionary) -> Vector3:
	var middle := Vector3.ZERO
	for man: Variant in one.men.values():
		middle += man.body.global_position / one.men.size()
	var out := middle - (one.at as Vector3)
	out.y = 0.0
	var first := Vector3.INF
	for i in TRIES:
		var turn := deg_to_rad(TURN_DEG * _step(i))
		var spot: Vector3 = seat.cmd.war.force._free(one.at + out.normalized().rotated(Vector3.UP, turn) * GATHER_M)
		if first == Vector3.INF:
			first = spot
		if _foes(seat, spot, AWAY_M, SEEN_S) == 0:
			return spot
	return first


# --- Who goes ---

## The men who can go, by squad, the nearest squad first: {"sq", "men", "off"}.
func _able(seat: Dictionary, one: Dictionary) -> Array:
	var out := []
	for sq: Variant in seat.cmd._my_squads(seat.team):
		var off := _apart(sq.centre(), one.at)
		if off > (FAR_BACK if one.back else FAR):
			continue
		var men := _to_lend(seat, one, sq)
		if not men.is_empty():
			out.append({"sq": sq, "men": men, "off": off})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.off < b.off)
	return out


func _to_lend(seat: Dictionary, one: Dictionary, sq: Variant) -> Array:
	var cmd: Variant = seat.cmd
	if not _hold._may_send(seat, sq) or sq.in_contact() or _is_out(seat, one, sq) \
			or [&"recon", &"wreck_crew", &"howitzer_crew"].any(func(what: StringName) -> bool: return sq.has_meta(what)) \
			or (cmd.mounted != null and cmd.mounted.held(seat.team).has(sq)):
		return []
	var men: Array = sq.alive()
	if cmd.war.is_picket(seat.team, sq) or cmd.war.is_scout(seat.team, sq):
		var flag: Variant = _guards(seat, sq)
		if flag == null or _foes(seat, flag.at, QUIET_R, SEEN_S) > 0:
			return []
		men.sort_custom(func(a: Variant, b: Variant) -> bool: return _off(a, flag.at) < _off(b, flag.at))
		men = men.slice(STAY)
	elif not _can_wait(seat, one, sq):
		return []
	var kinds: Dictionary = load(SOLDIER).Kind
	return men.filter(func(man: Variant) -> bool:
		return not man.has_meta(MARK) and not man.has_meta(_hold.MARK) and not one.cant.has(man.get_instance_id()) \
			and load(ASSAULT)._fights(kinds, man.body) and _hold._can_go(seat, man))


## In one of the game's counter-attacks, the only operation that _may_send lets through. One at this base doesn't count:
## its men come faster this way.
func _is_out(seat: Dictionary, one: Dictionary, sq: Variant) -> bool:
	var ops: Variant = seat.cmd.ops
	return ops._ops.get(ops._k(seat.team), []).any(func(op: Dictionary) -> bool:
		return op.get("squads", []).has(sq) and not (is_instance_valid(op.fob) and op.fob.get_instance_id() == one.id))


## The flag this squad guards, or null.
func _guards(seat: Dictionary, sq: Variant) -> Variant:
	var pickets: Dictionary = seat.cmd.war._pickets.get(seat.team, {})
	for index: Variant in pickets:
		if pickets[index] == sq.get_instance_id():
			for flag: Variant in seat.cmd.net.points.points:
				if is_same(flag.index, index):
					return flag
	return null


## It waits, digs, gathers for an attack or has hardly set off for one, or guards a base with no enemy near.
func _can_wait(seat: Dictionary, one: Dictionary, sq: Variant) -> bool:
	var cmd: Variant = seat.cmd
	var g := _attack(seat, sq)
	if not g.is_empty():
		return (g.phase == load(FORCE).Phase.FORM and not g.get("claim", false)) or _apart(sq.centre(), one.at) <= PASSING
	var tasks: Dictionary = load(COMMANDER).Task
	var job: Dictionary = cmd._plan.get(sq.get_instance_id(), {})
	if job.get("tunnel", false):
		return false
	if job.get("task", -1) == tasks.GARRISON or load(WATCH)._keep.get(seat.team, {}).values().has(sq.get_instance_id()):
		return _foes(seat, sq.centre(), QUIET_R, SEEN_S) == 0
	return job.get("task", -1) in [tasks.SCREEN, tasks.DIG]


## The attack this squad belongs to, or {}.
func _attack(seat: Dictionary, sq: Variant) -> Dictionary:
	var force: Variant = seat.cmd.war.force
	for g: Dictionary in force._groups.get(force._k(seat.team), []):
		if g.get("secs", []).has(sq):
			return g
	return {}


# --- Each man's order ---

func _keep_going(seat: Dictionary, one: Dictionary, id: int, now: float) -> void:
	var man: Variant = one.men[id]
	# Those who are near the base already don't go back to gather.
	var where := "onto" if one.onto.has(id) else "rally" if one.stage == "gather" and _off(man, one.at) > HOME else "ring"
	var order: Dictionary = one.orders.get(id, {})
	if order.get("where", "") != where:
		one.orders.erase(id)
		var spot := _spot(seat, one, man, where)
		if spot[0] == Vector3.INF:
			one.cant[id] = true
			_let_go(one, id)
			return
		one.orders[id] = {"at": spot[0], "cover": spot[1], "where": where, "when": now, "times": 1, "left": _off(man, spot[0])}
		_hold._tell(man, one.orders[id])
		return
	if _apart(man.order_at, order.at) >= 1.0:
		_hold._tell(man, order)
		return
	var left := _off(man, order.at)
	if left <= ROOM_M + COVER_M or now - order.when < (RENEW_S if man.order_direct else AGAIN_S):
		return
	if order.left - left >= NEARER_M:
		order.times = 0
		order.left = left
	if order.times >= AGAIN:
		one.cant[id] = true
		_let_go(one, id)
		return
	order.when = now
	order.times += 1
	_hold._tell(man, order)


## [where, its cover or null]. Without a place, [Vector3.INF, null].
func _spot(seat: Dictionary, one: Dictionary, man: Variant, where: String) -> Array:
	var search: Script = load(ASSAULT)
	if where == "onto":
		return search.on_flag(seat, {"at": one.at}, one.orders, man)
	var out: Vector3 = man.body.global_position - one.at
	out.y = 0.0
	for i in TRIES:
		var spot: Vector3 = one.rally + Vector3(APART_M * sqrt(i), 0, 0).rotated(Vector3.UP, TAU * i * GOLDEN) if where == "rally" \
			else one.at + out.normalized().rotated(Vector3.UP, deg_to_rad(TURN_DEG * _step(i))) * INSIDE_M
		var found: Array = search.near(seat, one.orders, man, spot, COVER_M, one.at)
		if found[0] != Vector3.INF:
			return found
	return [Vector3.INF, null]


## 0, 1, -1, 2, -2 and so on.
func _step(i: int) -> int:
	return ceili(i / 2.0) * (1 if i % 2 == 1 else -1)


## Back to his squad, unless he has got another order meanwhile.
func _let_go(one: Dictionary, id: int) -> void:
	var man: Variant = one.men[id]
	var at: Vector3 = one.orders.get(id, {}).get("at", Vector3.INF)
	one.men.erase(id)
	one.orders.erase(id)
	one.onto.erase(id)
	if is_instance_valid(man):
		man.remove_meta(MARK)
		if is_instance_valid(man.body) and not man.body.dead and at != Vector3.INF and _apart(man.order_at, at) < 1.0:
			_hold._free(man)


func _let_all_go(one: Dictionary) -> void:
	for who: int in one.men.keys():
		_let_go(one, who)


## A saved match has their orders, but not this part's memory.
func _free_left_behind(seat: Dictionary) -> void:
	for sq: Variant in seat.cmd.game.squads:
		if _hold._is_his(seat, sq):
			for man: Variant in sq.alive():
				if man.has_meta(MARK):
					man.remove_meta(MARK)
					_hold._free(man)


# --- Small things ---

## The enemies he has seen this near a place in the last `lately` seconds, a tank or carrier for as many men as the game
## counts it.
func _foes(seat: Dictionary, at: Vector3, r: float, lately: float) -> int:
	var cmd: Variant = seat.cmd
	var roles: Dictionary = load(ODDS).Role
	var known: Dictionary = cmd.brain.intel._rec.get(seat.team, {})
	var n := 0
	for id: int in known:
		var seen: Dictionary = known[id]
		if seen.kind == "work" or cmd._now() - seen.t > lately or _apart(seen.pos, at) > r:
			continue
		var foe: Variant = instance_from_id(id) if is_instance_id_valid(id) else null
		if foe == null or foe.dead:
			continue
		if seen.kind == "hull":
			n += load(FORCE).HULL_MEN * int(seen.role in [roles.TANK, roles.IFV, roles.TECH])
		else:
			n += int(seen.role != roles.NONE and not foe.downed)
	return n


## The fighting men of his side who are there, without those whom this has sent.
func _home(seat: Dictionary, at: Vector3, but: Dictionary) -> Array:
	var kinds: Dictionary = load(SOLDIER).Kind
	return seat.cmd.game.soldiers.filter(func(body: Variant) -> bool:
		return is_instance_valid(body) and body.team == seat.team and not body.dead and not body.downed \
			and not body.surrendered and load(ASSAULT)._fights(kinds, body) and _apart(body.global_position, at) <= HOME \
			and not but.values().any(func(man: Variant) -> bool: return is_instance_valid(man) and is_same(man.body, body)))


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])


func _off(man: Variant, at: Vector3) -> float:
	return _apart(man.body.global_position, at)


func _apart(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
