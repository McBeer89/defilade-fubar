extends RefCounted
## Help from far off for his side's bases behind the lines, and a base that has fallen is taken back. fubarfor.gd, beside
## this file, runs it every second of the match, inside his own turn. What it remembers is in seat.rescue.
##
## A raid on a base takes at least a minute from the first enemies near it to its fall, and mostly two or three. Its
## owner had 0 men within 46 m each time a base fell in 19 recorded matches, but mostly 14 to 80 within 350 m.
## fubarfor_alarm.gd sends one or two squads from within 250 m, and at his headquarters there are often none.
##
## So this lends men of whole squads from further off, the nearest first, until there are EDGE times as many as the
## enemies he knows of. A squad that gathers for an attack counts too, and so do the guards of quiet flags and bases. A
## flag keeps two men. Of an attack that has set off already, only the squads that are still near the base stay, and
## only when too few others are near it: hardly anybody comes back from there to his attack. The army's attack counts as
## one that has set off, also while it gathers.
##
## Each man gets an order of his own: he runs there, some 4 m a second, and doesn't stop to fight. They don't wait for
## each other: in 128 staged raids that saved no base, for whoever is there first stops the enemy's clock.
##
## A base that has fallen costs its loser 25 tickets, so it does the same to the enemy when he takes it back. Mostly 2
## to 9 raiders were still there two minutes later. It takes 30 s on the base with no living enemy within 46 m. Here
## there is no clock to stop, and men who come one by one against more enemies fall quickly. So they gather GATHER_M off
## and go in together once they are enough. From there they also see how many it takes, for often nobody knows: a base that
## falls was mostly empty. Those who are nearer already when it falls go on, if enough of his side are as near.
##
## An ally's bases get the same help, a person's too: each costs the side 25 tickets. His own come first when there
## aren't enough men for all. He gives an ally ALLY_S to begin himself. The picture he goes by holds what the whole side
## sees, and the game tells the whole side when somebody takes one of its bases. When two of FUBAR are on a side, one
## counts the men whom the other has sent. A fallen base goes to whoever has the most men on it, so one that he takes back is
## his, and no longer the ally's. Without him the side wouldn't have it at all.
##
## The front base is the army's business, an ally's too, unless it is a headquarters. The headquarters' own three guards
## never leave.
## An order is a man's own, so his squad keeps its job. fubarfor_hold.gd may take a man over from here for the last
## steps. The mark on a man is for a saved match: it has his order, but not this part's memory.

const BOTS := "res://scripts/logistics/rts_seat.gd"
const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const FORCE := "res://scripts/logistics/rts_force.gd"
const ODDS := "res://scripts/logistics/rts_estimator.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"
const BRAIN := "res://scripts/ai/soldier_brain.gd"
const ASSAULT := "user://mods/fubar/fubarfor_assault.gd"
const HOLD := "user://mods/fubar/fubarfor_hold.gd"

## On each man he has sent, with the number of the base.
const MARK := &"fubar_rescue"

## Enemies this near a base count, for so long after he has last seen them. Two of them are a raid.
const RING := 130.0
const SEEN_S := 60.0
## For a base that has fallen it is longer: nobody of his is there any more to see them.
const SEEN_BACK_S := 180.0
## While somebody takes the base there are at least as many, even if nobody sees them.
const RAID := 2
## His fighting men this near defend it already.
const HOME := 60.0
## As many men for each enemy go. They set off even when there are fewer, for others may follow and the guards shoot
## some of the raiders, but not when there isn't one for every two. MOST men at a time.
const EDGE := 1.5
const LEAST := 0.5
const MOST := 20
## For an ally's base they set off so much later: another FUBAR has sent his own men by then.
const ALLY_S := 3.0
## How far off they may be, in a straight line: a run of up to three minutes. Raids by 8 to 16 men took four to five.
const FAR := 700.0
const FAR_BACK := 700.0
## A flag keeps so many of its guards. A flag or a base whose guards leave has had no enemy this near for SEEN_S.
const STAY := 2
const QUIET_R := 200.0
## Of an attack that has set off, a squad this near the base stays. In staged raids 9 to 12 men marched off from beside
## his headquarters with the enemy 100 m from it, and it fell.
const PASSING := 150.0
## It goes on with its attack while there are so many other men for each enemy he knows of as near to the base, without
## those of attacks that have set off. In 14 recorded cases 55 men stayed, and two came half the way to their target
## later. With one other man for each, there would have been more enemies than others in 4 of 11 cases, for he doesn't
## know of all of them. With one and a half it was none of 7, and that is what he sends to a base (EDGE). Nobody
## knows whether the 55 saved those bases. In 16 simulated matches squads went on past 20 raids, and no base fell.
const ENOUGH := 1.5

## To take a base back they gather this far from it and not this near to an enemy. In seven recorded tries they did it
## 70 m off, and 40 of the 112 of his side who fell around those bases lay 46 to 95 m from them before anybody had gone
## in. On the side of his nearest base there was no enemy within 80 m of a spot 210 m off, but 150 m off one was there up
## to half of the time. fubarfor_mass.gd gathers as far from a flag.
const GATHER_M := 210.0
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
## Even if he knows of fewer enemies there, he sends men against so many.
const TAKERS := 4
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
		seat.rescue = {"on": {}, "bases": {}, "rest": {}, "men": {}, "times": 0, "allies": 0, "went": 0, "held": 0, "fell": 0,
			"tries": 0, "back": 0, "given_up": 0, "lost": 0, "went_on": 0, "stayed": 0, "why": {}}
		_free_left_behind(seat)
	var his: Dictionary = seat.rescue
	his.men.clear()
	_look_for_fallen(seat, now)
	for id: int in his.bases:
		if not his.on.has(id) and now >= his.rest.get(id, 0.0) and _needs_help(seat, his.bases[id]):
			his.on[id] = _new(his.bases[id], now, false)
	for mine: bool in [true, false]:
		for id: int in his.on.keys():
			if his.on[id].mine == mine and not _lead(seat, his.on[id], now):
				his.on.erase(id)
				his.rest[id] = now + REST_S
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("rescue", {})
	if his.get("times", 0) + his.get("tries", 0) == 0 and his.get("why", {}).is_empty():
		return ""
	var out := "help for raided bases: %d times, held %d, fell %d, fallen bases gone for: %d, taken back %d, given up %d, " % [
		his.times, his.held, his.fell, his.tries, his.back, his.given_up] + "men sent %d, lost %d, for an ally %d times" % [
		his.went, his.lost, his.allies]
	if his.get("went_on", 0) > 0:
		out += ", squads that went on with their attack: %d" % his.went_on
	if his.get("stayed", 0) > 0:
		out += ", squads that stayed with the army, which gathers: %d" % his.stayed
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
	return {"id": place.id, "at": place.at, "name": place.name, "mine": place.mine, "back": back, "since": now, "heard": now,
		"from": now if place.mine else now + ALLY_S, "stage": "", "rally": Vector3.INF, "losing": -1.0, "men": {},
		"orders": {}, "onto": {}, "near": {}, "cant": {}, "go_on": [], "said": {}, "went": 0, "lost": 0, "why": ""}


## Remembers his side's finished bases, so that he sees when it has lost one. The men on their way to a raided base take
## it back when it falls before they are there.
func _look_for_fallen(seat: Dictionary, now: float) -> void:
	var his: Dictionary = seat.rescue
	for id: int in his.bases.keys():
		var base: Variant = instance_from_id(id) if is_instance_id_valid(id) else null
		if base != null and base.team == seat.team:
			continue
		var place: Dictionary = his.bases[id]
		his.bases.erase(id)
		var one: Dictionary = his.on.get(id, {})
		if one.get("went", 0) > 0:
			his.fell += 1
			_say(seat, now, "%s has fallen %.0f s after the enemy came, %d of the %d men who went are lost" % [one.name,
				now - one.since, one.lost, one.went])
		if base == null or (one.is_empty() and not (place.mine or place.rear)):
			continue
		his.on[id] = _new(place, now, true)
		if not one.get("men", {}).is_empty():
			his.on[id].merge({"men": one.men, "orders": one.orders, "went": one.men.size()}, true)
			his.tries += 1
	var fronts := _fronts(seat)
	for base: Variant in seat.cmd.net.fobs:
		if is_instance_valid(base) and base.team == seat.team and base.built and base.get("post") != true:
			var at: Vector3 = base.global_position
			var mine: bool = _hold._is_his(seat, base)
			his.bases[base.get_instance_id()] = {"id": base.get_instance_id(), "at": at, "mine": mine,
				"rear": not fronts.has(base) or seat.cmd.net.is_main_fob(base),
				"name": "%s base at %.0f,%.0f" % ["the" if mine else "an ally's", at.x, at.z]}


## The base nearest to the enemy, for each commander of his side. The game knows only his own.
func _fronts(seat: Dictionary) -> Array:
	var cmd: Variant = seat.cmd
	var gate: Vector3 = cmd._gate_of(cmd._enemy_of(seat.team))
	var out := {}
	for base: Variant in cmd.net.fobs:
		if is_instance_valid(base) and base.team == seat.team and base.built and base.hp > 0.0 and not _hold._is_his(seat, base):
			var whose: int = load(BOTS).seat_of(base)
			if not out.has(whose) or _apart(base.global_position, gate) < _apart(out[whose].global_position, gate):
				out[whose] = base
	return out.values() + [cmd.war._front_base(seat.team)]


func _needs_help(seat: Dictionary, place: Dictionary) -> bool:
	return place.rear and (_is_taken(seat, instance_from_id(place.id)) or _foes(seat, place.at, RING, SEEN_S) >= RAID)


## The game shows this to a whole side.
func _is_taken(seat: Dictionary, base: Variant) -> bool:
	return base.capture_t > 0.0 and base.capture_team != seat.team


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
	if _is_taken(seat, base):
		foes = maxi(foes, RAID)
	if foes > 0:
		one.heard = now
	var others := _others(seat, one)
	if one.back:
		if base.team == seat.team:
			seat.rescue.back += 1
			return _finish(seat, one, "is his again" if one.mine else "is his side's again", now)
		var losing: bool = one.stage in ["in", "onto"] and others.size() + one.men.size() < LOSING * foes
		one.losing = -1.0 if not losing else one.losing if one.losing >= 0.0 else now
		if now - one.since > BACK_S or (losing and now - one.losing >= LOSING_S):
			seat.rescue.given_up += int(one.went > 0)
			return _finish(seat, one, "is given up", now)
	elif now - one.heard > CALM_S:
		seat.rescue.held += int(one.went > 0)
		return _finish(seat, one, "is safe", now)
	if now >= one.from:
		_send_more(seat, one, foes, others, now)
	_choose_stage(seat, one, foes, others, now)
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
func _send_more(seat: Dictionary, one: Dictionary, foes: int, others: Array, now: float) -> void:
	var near := 0 if one.back else _near_it(seat, one)
	one.go_on = _passing(seat, one) if not one.back and near >= ENOUGH * foes else []
	var able := _able(seat, one) + (_at_allies(seat, one) if one.mine else [])
	# Those who only wait at the base don't defend it before they are told to: they would leave with their squad.
	var idle := 0
	for lent: Dictionary in able:
		idle += lent.men.filter(func(man: Variant) -> bool: return _off(man, one.at) <= HOME).size()
	# Nor do those who go on with their attack.
	for sq: Variant in one.go_on:
		idle += others.filter(func(body: Variant) -> bool:
			return sq.alive().any(func(man: Variant) -> bool: return is_same(man.body, body))).size()
	var ours: int = others.size() - idle + one.men.size()
	var lack := ceili(EDGE * (maxi(foes, TAKERS) if one.back else foes)) - ours
	if one.back:
		lack = maxi(lack, LEAST_BACK - one.men.size())
	lack = mini(lack, MOST - one.men.size())
	if lack <= 0:
		return
	for sq: Variant in one.go_on:
		if not one.said.has(sq.get_instance_id()):
			one.said[sq.get_instance_id()] = true
			var attack := _attack(seat, sq)
			var gathers: bool = attack.phase == load(FORCE).Phase.FORM
			var count := "stayed" if gathers else "went_on"
			seat.rescue[count] = seat.rescue.get(count, 0) + 1
			_say(seat, now, "%s is raided: a squad of %d %s attack %s, %.0f m off. %d others within %.0f m, %d enemies" % [
				one.name, sq.alive().size(), "stays with the gathering" if gathers else "goes on with", _name_of(attack),
				_apart(sq.centre(), one.at), near, PASSING, foes])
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
			if lent.has("was"):
				_let_go(lent.was, man.get_instance_id())
			one.men[man.get_instance_id()] = man
			man.set_meta(MARK, one.id)
		squads += 1
		var attack := _attack(seat, lent.sq)
		if not attack.is_empty():
			from += ", %d men from attack %s" % [lent.men.size(), _name_of(attack)]
		sent += lent.men.size()
		last = lent.off
	if sent == 0:
		return
	if one.went == 0:
		seat.rescue["tries" if one.back else "times"] += 1
		seat.rescue.allies += int(not one.mine)
		if one.back:
			one.since = now
	one.went += sent
	seat.rescue.went += sent
	_say(seat, now, "%s %s: %d men of %d squads go there, from %.0f to %.0f m off. %d of his are there, %d enemies%s" % [
		one.name, "has fallen" if one.back else "is raided", sent, squads, able[0].off, last, _within(others, one.at, HOME), foes,
		from])


## "in": to their places around the base. To take one back they wait for each other first ("gather"), and in the end some
## stand on it ("onto").
func _choose_stage(seat: Dictionary, one: Dictionary, foes: int, others: Array, now: float) -> void:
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
	elif not one.back:
		one.stage = "in"
	else:
		if one.stage != "gather":
			one.stage = "gather"
			one.rally = _rally(seat, one)
			one.near = _near_enough(seat, one, foes)
		var here: int = one.men.values().filter(func(man: Variant) -> bool:
			return _apart(man.body.global_position, one.rally) <= THERE_M or _off(man, one.at) <= HOME).size()
		if _within(others, one.at, GATHER_M + THERE_M) + here >= maxf(EDGE * foes, LEAST_BACK):
			one.stage = "in"
			_say(seat, now, "%d men go in at %s together, against %d" % [here, one.name, foes])


## Those who don't go back to gather, by number: they are nearer than that when they begin, and with everybody of his side
## who is, whatever his orders, they are enough. At one of the two bases he took back in seven tries, 25 were that near when it
## fell, and he knew of 11 enemies.
func _near_enough(seat: Dictionary, one: Dictionary, foes: int) -> Dictionary:
	var out := {}
	if _within(_fighters(seat), one.at, GATHER_M) >= EDGE * maxi(foes, TAKERS):
		for id: int in one.men:
			if _off(one.men[id], one.at) <= GATHER_M:
				out[id] = true
	return out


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


## Those whom he has sent to an ally's base, for one of his own when nobody else is left.
func _at_allies(seat: Dictionary, one: Dictionary) -> Array:
	var out := []
	for other: Dictionary in seat.rescue.on.values():
		var by := {}
		for man: Variant in other.men.values():
			if not other.mine and not one.cant.has(man.get_instance_id()):
				by.get_or_add(man.squad, []).append(man)
		for sq: Variant in by:
			var off := _off(by[sq][0], one.at)
			if off <= (FAR_BACK if one.back else FAR):
				out.append({"sq": sq, "men": by[sq], "off": off, "was": other})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.off < b.off)
	return out


func _to_lend(seat: Dictionary, one: Dictionary, sq: Variant) -> Array:
	var cmd: Variant = seat.cmd
	if not _hold._may_send(seat, sq) or sq.in_contact() or _is_out(seat, one, sq) \
			or [&"recon", &"wreck_crew", &"howitzer_crew"].any(func(what: StringName) -> bool: return sq.has_meta(what)) \
			or (cmd.mounted != null and cmd.mounted.held(seat.team).has(sq)):
		return []
	var men: Array = sq.alive()
	if cmd.war.is_picket(seat.team, sq) or cmd.war.is_scout(seat.team, sq) or _post(seat, sq).get("kept", false):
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


## The flag this squad guards, or null. For the game only its own guards do. Those whom fubarfor_posts.gd keeps at a
## flag in front have the same job.
func _guards(seat: Dictionary, sq: Variant) -> Variant:
	var pickets: Dictionary = seat.cmd.war._pickets.get(seat.team, {})
	var its: Variant = pickets.find_key(sq.get_instance_id())
	if its == null:
		its = _post(seat, sq).get("flag")
	if its == null:
		return null
	for flag: Variant in seat.cmd.net.points.points:
		if is_same(flag.index, its):
			return flag
	return null


## Its place at a flag, from fubarfor_posts.gd, or {}. That part keeps the squad there only while `kept` is true.
func _post(seat: Dictionary, sq: Variant) -> Dictionary:
	return seat.get("posts", {}).get("squads", {}).get(sq.get_instance_id(), {})


## It waits, digs, gathers for an attack or has hardly set off for one, or guards a base with no enemy near.
func _can_wait(seat: Dictionary, one: Dictionary, sq: Variant) -> bool:
	var cmd: Variant = seat.cmd
	var g := _attack(seat, sq)
	if not g.is_empty():
		return not _keeps_its_squads(g) or (_apart(sq.centre(), one.at) <= PASSING and not one.go_on.has(sq))
	var tasks: Dictionary = load(COMMANDER).Task
	var job: Dictionary = cmd._plan.get(sq.get_instance_id(), {})
	if job.get("tunnel", false):
		return false
	if job.get("task", -1) == tasks.GARRISON:
		return _foes(seat, sq.centre(), QUIET_R, SEEN_S) == 0
	return job.get("task", -1) in [tasks.SCREEN, tasks.DIG]


## An attack that has set off keeps its squads, and so does the army's while it gathers: the game marks that one with
## "claim", so that nothing else takes them. Few come back to an attack that gathers either: 4 of 63 lent men came half
## the way to its target.
func _keeps_its_squads(g: Dictionary) -> bool:
	return g.phase != load(FORCE).Phase.FORM or g.get("claim", false)


## The squads of those attacks.
func _attackers(seat: Dictionary) -> Array:
	var out := []
	var force: Variant = seat.cmd.war.force
	for g: Dictionary in force._groups.get(force._k(seat.team), []):
		if _keeps_its_squads(g):
			out.append_array(g.get("secs", []).filter(func(sq: Variant) -> bool:
				return is_instance_valid(sq) and not sq.alive().is_empty()))
	return out


## Those of them that are near this base and could stay: in no fight, and not sent to a base already.
func _passing(seat: Dictionary, one: Dictionary) -> Array:
	return _attackers(seat).filter(func(sq: Variant) -> bool:
		return _apart(sq.centre(), one.at) <= PASSING and not sq.in_contact() \
			and not sq.alive().any(func(man: Variant) -> bool: return man.has_meta(MARK)))


## How many of his side's fighting men are near this base. Those of attacks that keep their squads leave again and don't
## count, unless they are here to help.
func _near_it(seat: Dictionary, one: Dictionary) -> int:
	var leave := {}
	for sq: Variant in _attackers(seat):
		for man: Variant in sq.alive():
			if not one.men.has(man.get_instance_id()):
				leave[man.body] = true
	return _within(_fighters(seat).filter(func(body: Variant) -> bool: return not leave.has(body)), one.at, PASSING)


func _name_of(attack: Dictionary) -> String:
	return "C%d" % attack.op if attack.get("op", 0) != 0 else "F%d" % attack.id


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
	# Those who are at the base already don't go back to gather.
	var where := "onto" if one.onto.has(id) \
		else "rally" if one.stage == "gather" and _off(man, one.at) > HOME and not one.near.has(id) else "ring"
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


## The fighting men of his side who are there, or whom another FUBAR has sent, without those whom he has sent himself.
func _others(seat: Dictionary, one: Dictionary) -> Array:
	return _fighters(seat).filter(func(body: Variant) -> bool:
		return (_apart(body.global_position, one.at) <= HOME or _is_sent(body, one.id)) \
			and not one.men.values().any(func(man: Variant) -> bool: return is_instance_valid(man) and is_same(man.body, body)))


## Everybody of his side who can fight, on the map.
func _fighters(seat: Dictionary) -> Array:
	var kinds: Dictionary = load(SOLDIER).Kind
	return seat.cmd.game.soldiers.filter(func(body: Variant) -> bool:
		return is_instance_valid(body) and body.team == seat.team and not body.dead and not body.downed \
			and not body.surrendered and load(ASSAULT)._fights(kinds, body))


## In a match saved before 23 December 2026 the mark is only `true`.
func _is_sent(body: Variant, id: int) -> bool:
	return is_instance_valid(body.brain) and is_same(body.brain.get_meta(MARK, 0), id)


func _within(bodies: Array, at: Vector3, r: float) -> int:
	return bodies.filter(func(body: Variant) -> bool: return _apart(body.global_position, at) <= r).size()


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])


func _off(man: Variant, at: Vector3) -> float:
	return _apart(man.body.global_position, at)


func _apart(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
