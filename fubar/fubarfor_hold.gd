extends RefCounted
## No base or flag of FUBAR's side falls while his men stand a few steps away. fubarfor.gd, beside this file, runs it
## every second of the match, inside his own turn. What it remembers is in seat.hold.
##
## An enemy on a base takes it in 30 s, but not while one soldier of its owner is within 46 m. A flag falls in about
## 41 s when only enemies stand on it. The game sends squads that are free. Men who are in a fight there, or have
## something else to do, stay where they are. In 20 recorded matches 11 bases were taken over, and in four of those
## cases the owner had men 46 to 100 m away and few enemies against him. Bots lost 16 flags to enemies who stood on
## them alone. In 8 of those cases they had fighters within 100 m, mostly as many as there were enemies.
##
## So while an enemy's clock runs, his nearest men go in, each with an order of his own. They run there and don't stop
## to fight. When one falls, the next one goes. Once the clock has stood still for a while, all go back to their squads.
##
## At a base a few are enough, and they stay in cover well inside those 46 m. They go whatever the odds: in the same
## matches 23 of 32 bases held while anybody was that near, and 11 of 16 with more than two enemies for each man. On a
## flag they have to stand among the enemies, where a man lived for some ten seconds, and with more than two enemies for
## each man none of three was held. So there goes one more than the enemies he knows of, or nobody.
##
## The game gives men in a trench their posts again every 3 s, and other parts clear orders too. So this looks every
## second whether each man still has his. The mark on a man is for a saved match: it has his order, but not this
## part's memory.

const BOTS := "res://scripts/logistics/rts_seat.gd"
const OPS := "res://scripts/logistics/rts_ops.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"
const BRAIN := "res://scripts/ai/soldier_brain.gd"
const SQUAD := "res://scripts/ai/squad.gd"
const RETREAT := "res://scripts/ai/tactical_retreat.gd"
const ASSAULT := "user://mods/fubar/fubarfor_assault.gd"
const HUNT := "user://mods/fubar/fubarfor_hunt.gd"

const MARK := &"fubar_hold"
## The game's own, on the crew of an outpost.
const CREW := &"op_garrison"

## So many men hold a base, and they stand this far from its middle. Cover counts within COVER_M of there. When the
## place is taken, the next one is TURN_DEG further round.
const AT_BASE := 3
const INSIDE_M := 36.0
const COVER_M := 7.0
const TURN_DEG := 10.0
const TRIES := 9
## At a flag it is one more than the enemies he knows of this near, but at least FLAG_LEAST and at most FLAG_MOST.
const ON_IT_M := 30.0
const FLAG_LEAST := 2
const FLAG_MOST := 6
## A soldier within this many metres of a base counts as a defender.
const DEFENDS_M := 46.0

## A man runs 4.5 m a second, so from this far off he still comes in time.
const NEAR_M := 120.0
## Nobody goes to a flag with more enemies than this many for each man of his side near it. No more than MOST go to one
## place, flag or base.
const WORST := 2.0
const MOST := 10
## An enemy counts as on the flag when he was seen there this lately.
const FRESH_S := 15.0

## He may move this far from his place. One who has stopped on the way is sent again after AGAIN_S, and after AGAIN
## times somebody else goes.
const ROOM_M := 3.0
const AGAIN_S := 3.0
const AGAIN := 3
## They go back once no clock has run there for this long.
const CALM_S := 5.0

const TOO_MANY := "too many enemies"
const NOBODY := "nobody near"


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("hold"):
		seat.hold = {"men": {}, "on": {}, "times": 0, "went": 0, "held": 0, "fell": 0, "lost": 0, "why": {}}
		_free_left_behind(seat)
	var his: Dictionary = seat.hold
	his.men.clear()
	var places := _places(seat)
	for id: int in places:
		if places[id].runs and not his.on.has(id):
			his.on[id] = {"name": places[id].name, "since": now, "heard": now, "men": {}, "orders": {}, "cant": {}, "went": 0,
				"lost": 0, "why": ""}
	for id: int in his.on.keys():
		if not _lead(seat, id, his.on[id], places.get(id, {}), now):
			his.on.erase(id)
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("hold", {})
	if his.get("times", 0) == 0 and his.get("why", {}).is_empty():
		return ""
	var out := "sent the nearest men in: %d times, %d men, held %d, fell %d, men lost %d" % [his.times, his.went, his.held,
		his.fell, his.lost]
	for why: String in his.why:
		out += ", nobody sent %d times: %s" % [his.why[why], why]
	return out


## The men go back to their squads when the seat isn't his any more.
func give_back(seat: Dictionary) -> void:
	for one: Dictionary in seat.get("hold", {}).get("on", {}).values():
		for id: int in one.men.keys():
			_let_go(one, id)
	seat.erase("hold")


## The bases and flags of his side: each with its own number. `runs` is what the game tells an owner on the screen: a
## base says so by itself, a flag only when somebody of his side sees it.
func _places(seat: Dictionary) -> Dictionary:
	var net: Variant = seat.cmd.net
	var team: int = seat.team
	var out := {}
	for base: Variant in net.fobs:
		if is_instance_valid(base) and base.team == team and base.built and base.hp > 0.0:
			var at: Vector3 = base.global_position
			out[base.get_instance_id()] = {"at": at, "flag": null, "counts": DEFENDS_M, "there": base.defenders,
				"runs": base.contested or (base.capture_t > 0.0 and base.capture_team != team),
				"name": "the base at %.0f,%.0f" % [at.x, at.z]}
	if net.points != null:
		for flag: Variant in net.points.points:
			if flag.holder == team:
				out[flag.index] = {"at": flag.at, "flag": flag, "counts": flag.reach, "there": flag.present.get(team, 0),
					"runs": flag.being_taken() and flag.sees(team), "name": "flag %s" % flag.letter}
	return out


## False when it is over. Without a place, it has fallen.
func _lead(seat: Dictionary, id: int, one: Dictionary, place: Dictionary, now: float) -> bool:
	for who: int in one.men.keys():
		var man: Variant = one.men[who]
		if _is_down(man):
			one.lost += 1
			_let_go(one, who)
		elif not _stays(seat, man):
			_let_go(one, who)
	if not place.is_empty() and place.runs:
		one.heard = now
	if place.is_empty() or now - one.heard > CALM_S:
		_finish(seat, one, place.is_empty(), now)
		return false
	for who: int in one.men.keys():
		_keep_going(one, place, who, now)
	if place.runs:
		_send_more(seat, one, place, now)
	for who: int in one.men:
		seat.hold.men[who] = id
		_dont_call_back(one.men[who].squad)
	return true


func _finish(seat: Dictionary, one: Dictionary, fell: bool, now: float) -> void:
	var his: Dictionary = seat.hold
	for who: int in one.men.keys():
		_let_go(one, who)
	if one.went == 0:
		# Somebody of his side was there in time, or he had nobody to send.
		if one.why != "":
			his.why[one.why] = his.why.get(one.why, 0) + 1
		return
	his.held += int(not fell)
	his.fell += int(fell)
	his.lost += one.lost
	_say(seat, now, "%s %s %.0f s after the enemy came, %d of the %d men who went in lost" % [one.name,
		"has fallen" if fell else "is safe", now - one.since, one.lost, one.went])


# --- Who goes ---

func _send_more(seat: Dictionary, one: Dictionary, place: Dictionary, now: float) -> void:
	var there: int = one.men.values().filter(func(man: Variant) -> bool: return _is_in(man, place)).size()
	# The game counts less often than this, so the last of them may still be missing in its number.
	var others: int = maxi(place.there - there, 0)
	var more: int = mini(_wanted(seat, place) - others - one.men.size(), MOST - one.went)
	if more <= 0:
		return
	var men := _nearest(seat, one, place)
	var theirs: int = load(ASSAULT).foes_known(seat, place.at)
	var ours: int = load(ASSAULT).men_near(seat, place.at)
	one.why = NOBODY if men.is_empty() else TOO_MANY if place.flag != null and theirs > WORST * ours else ""
	if one.why != "":
		return
	var sent := []
	for man: Variant in men:
		if sent.size() == more:
			break
		var spot := _spot(seat, one, place, man)
		if spot[0] != Vector3.INF:
			_give(one, man, spot, now)
			sent.append(man)
	if sent.is_empty():
		return
	seat.hold.times += int(one.went == 0)
	seat.hold.went += sent.size()
	one.went += sent.size()
	_say(seat, now, "the enemy is taking %s: %d men go in, the nearest from %.0f m. %d of his side near, %d enemies" % [
		one.name, sent.size(), _apart(sent[0].body.global_position, place.at), ours, theirs])


func _wanted(seat: Dictionary, place: Dictionary) -> int:
	return AT_BASE if place.flag == null else clampi(_foes_on(seat, place.at) + 1, FLAG_LEAST, FLAG_MOST)


## How many enemies on foot he knows of on a flag.
func _foes_on(seat: Dictionary, at: Vector3) -> int:
	var known: Dictionary = seat.cmd.brain.intel._rec.get(seat.team, {})
	var on_it := 0
	for id: int in known:
		var foe: Variant = instance_from_id(id) if is_instance_id_valid(id) else null
		var seen: Dictionary = known[id]
		on_it += int(foe != null and seen.kind not in ["hull", "work"] and not foe.dead and not foe.downed \
			and seat.cmd._now() - seen.t <= FRESH_S and _apart(seen.pos, at) <= ON_IT_M)
	return on_it


## His men who don't count there yet, the nearest first. The game's general leaves out the crews of his outposts, but
## those are often the only ones near a base. There anybody counts, so a medic or a drone operator goes when there are
## no fighters.
func _nearest(seat: Dictionary, one: Dictionary, place: Dictionary) -> Array:
	var kinds: Dictionary = load(SOLDIER).Kind
	var others := [kinds.MEDIC, kinds.DRONE] if place.flag == null else []
	var squads: Array = seat.cmd._my_squads(seat.team) + seat.cmd.game.squads.filter(func(sq: Variant) -> bool:
		return _is_his(seat, sq) and sq.has_meta(CREW))
	var out := []
	for sq: Variant in squads:
		if _may_send(seat, sq):
			out += _to_spare(seat, sq, place.at).filter(func(man: Variant) -> bool:
				return not man.has_meta(MARK) and not one.cant.has(man.get_instance_id()) and _can_go(seat, man) \
					and (man.body.cls.kind in others or load(ASSAULT)._fights(kinds, man.body)) \
					and not _is_in(man, place) and _apart(man.body.global_position, place.at) <= NEAR_M)
	out.sort_custom(func(a: Variant, b: Variant) -> bool:
		if (a.body.cls.kind in others) != (b.body.cls.kind in others):
			return b.body.cls.kind in others
		return _apart(a.body.global_position, place.at) < _apart(b.body.global_position, place.at))
	return out


## A squad that takes or guards another flag leaves one man there. With an enemy on that flag, all of them stay.
func _to_spare(seat: Dictionary, sq: Variant, at: Vector3) -> Array:
	var men: Array = sq.alive()
	if sq.cmd != load(SQUAD).Cmd.CAPTURE or _apart(sq.cmd_at, at) <= ROOM_M:
		return men
	if _foes_on(seat, sq.cmd_at) > 0:
		return []
	men.sort_custom(func(a: Variant, b: Variant) -> bool:
		return _apart(a.body.global_position, sq.cmd_at) < _apart(b.body.global_position, sq.cmd_at))
	return men.slice(1)


## Not a squad of the player's, or one that is out for something else: a raid, an ambush, a base to found. Those of a
## counter-attack may: that is what they came for. A squad on its way to an open flag gets its places from
## fubarfor_flags.gd.
func _may_send(seat: Dictionary, sq: Variant) -> bool:
	var cmd: Variant = seat.cmd
	var away: bool = cmd.ops._ops.get(cmd.ops._k(seat.team), []).any(func(op: Dictionary) -> bool:
		return op.kind != load(OPS).Kind.COUNTER and op.get("squads", []).has(sq))
	return not away and not sq.player and not sq.medical \
		and not cmd.war._pad_crew.values().has(sq) and sq != cmd.war._work_party.get(seat.team) \
		and sq != cmd._stakes.get(seat.team, {}).get("sq") \
		and not seat.get("flags", {}).get("open", {}).get("walks", {}).values().any(func(walk: Dictionary) -> bool:
			return walk.sq == sq)


func _can_go(seat: Dictionary, man: Variant) -> bool:
	return _stays(seat, man) and not man.suspended \
		and not man.build_ordered and not man.direct_on and not load(ASSAULT).is_busy(man)


## When he gets something else to do that needs him, he does that. So does one whose squad falls back.
func _stays(seat: Dictionary, man: Variant) -> bool:
	return man.body.carrier == null and man.body.on_gun == null and man.order_house == null \
		and not (is_instance_valid(man.gun_walk) and is_same(man.gun_walk.walker, man.body)) \
		and not load(HUNT).is_hunting(seat, man) and not load(RETREAT).retreating(man.squad)


# --- Each man's order ---

## [where, its cover or null]. Without a place, [Vector3.INF, null].
func _spot(seat: Dictionary, one: Dictionary, place: Dictionary, man: Variant) -> Array:
	var search: Script = load(ASSAULT)
	if place.flag != null:
		return search.on_flag(seat, place.flag, one.orders, man)
	var out: Vector3 = man.body.global_position - place.at
	out.y = 0.0
	for i in TRIES:
		var turn := ceili(i / 2.0) * (1 if i % 2 == 1 else -1)
		var spot: Vector3 = place.at + out.normalized().rotated(Vector3.UP, deg_to_rad(TURN_DEG * turn)) * INSIDE_M
		var found: Array = search.near(seat, one.orders, man, spot, COVER_M, place.at)
		if found[0] != Vector3.INF:
			return found
	return [Vector3.INF, null]


func _give(one: Dictionary, man: Variant, spot: Array, now: float) -> void:
	var id: int = man.get_instance_id()
	one.men[id] = man
	one.orders[id] = {"at": spot[0], "cover": spot[1], "when": now, "times": 1}
	man.set_meta(MARK, true)
	_tell(man, one.orders[id])


func _tell(man: Variant, order: Dictionary) -> void:
	var brain: Script = load(BRAIN)
	var cover: Variant = order.cover
	if cover != null and not (cover.is_valid() and cover.is_free(man.body)):
		cover = null
	man.take_order(order.at, cover, ROOM_M, true, brain.OrderKind.MOVE)
	# In an ambush he would hold his fire.
	man.set_stance(brain.Stance.DEFEND)


## An order that the game or another part has changed is given again at once.
func _keep_going(one: Dictionary, place: Dictionary, id: int, now: float) -> void:
	var man: Variant = one.men[id]
	var order: Dictionary = one.orders[id]
	if _apart(man.order_at, order.at) >= 1.0:
		_tell(man, order)
		return
	if man.order_direct or _is_in(man, place) or now - order.when < AGAIN_S:
		return
	if order.times >= AGAIN:
		one.cant[id] = true
		_let_go(one, id)
		return
	order.when = now
	order.times += 1
	_tell(man, order)


## A squad on a flag gives everybody whose order leads elsewhere a place there every 2.5 s. He would turn back for up to
## a second each time, and not come in time. So this puts that off, second by second. Whoever stays has his place.
func _dont_call_back(sq: Variant) -> void:
	if is_instance_valid(sq) and sq._posted:
		sq._post_t = sq._now()


## Back to his squad, unless he has got another order meanwhile. The wounded, too: one in four gets up again, and would
## go there by himself.
func _let_go(one: Dictionary, id: int) -> void:
	var man: Variant = one.men[id]
	var at: Vector3 = one.orders[id].at
	one.men.erase(id)
	one.orders.erase(id)
	if is_instance_valid(man):
		man.remove_meta(MARK)
		if is_instance_valid(man.body) and not man.body.dead and _apart(man.order_at, at) < 1.0:
			_free(man)


func _free(man: Variant) -> void:
	var brain: Script = load(BRAIN)
	if brain.posts(man.stance):
		man.set_stance(brain.Stance.ATTACK_MOVE)
	man.clear_order()


## A saved match has their orders, but not this part's memory.
func _free_left_behind(seat: Dictionary) -> void:
	for sq: Variant in seat.cmd.game.squads:
		if _is_his(seat, sq):
			for man: Variant in sq.alive():
				if man.has_meta(MARK):
					man.remove_meta(MARK)
					_free(man)


# --- Small things ---

## Whether he counts there.
func _is_in(man: Variant, place: Dictionary) -> bool:
	return _apart(man.body.global_position, place.at) <= place.counts


## Or a prisoner. The game removes the dead after a while.
func _is_down(man: Variant) -> bool:
	return not is_instance_valid(man) or not is_instance_valid(man.body) or man.body.dead or man.body.downed \
		or man.body.surrendered


func _is_his(seat: Dictionary, o: Variant) -> bool:
	return is_instance_valid(o) and o.team == seat.team and (seat.force < 0 or load(BOTS).seat_of(o) == seat.force)


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])


static func _apart(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
