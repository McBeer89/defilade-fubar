extends RefCounted
## FUBAR's assaults on flags. fubarfor.gd, beside this file, runs it every second of the match, inside his
## own turn. What it remembers is in seat.assaults.
##
## The game walks the squads of an attack towards a flag, and they shoot from where they first meet the
## enemy. Nobody goes on from there: a bot's order to assault sends a man no further than the next cover. In 20
## recorded matches 6% of the bots' men who came within 150 m of a held flag got to within 40 m of it, and 32%
## of a person's. Bots took 6 of the 75 held flags they tried for, people 12 of 28.
##
## People do it in two steps, and from the moment an attack goes in, so does this. First everybody closes in
## to about LINE_M and shoots from there, in cover. In the recordings the side with one and a half times as
## many men won such a fight, and one with fewer men than the defenders lost it. Once the defenders are few
## enough, some of his men go onto the flag, and the others keep shooting. Each man gets an order of his
## own for this, as the game does it for a person's squads: he goes on from cover to cover, and stops neither
## for the wounded nor for his squad. If the defenders are too many, he calls it off, and his squads fall back
## with the game's own retreat.
##
## The game's general doesn't lead a squad that has the mark HELD, so his squads have it during an assault. It
## is saved with a match, but this part's memory isn't. So a second mark says when he last led the squad, and
## one that he doesn't lead any more goes back to the game.

const BOTS := "res://scripts/logistics/rts_seat.gd"
const FORCE := "res://scripts/logistics/rts_force.gd"
const HULL_WALK := "res://scripts/logistics/rts_hull_walk.gd"
const ODDS := "res://scripts/logistics/rts_estimator.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"
const BRAIN := "res://scripts/ai/soldier_brain.gd"
const SQUAD := "res://scripts/ai/squad.gd"
const RETREAT := "res://scripts/ai/tactical_retreat.gd"
const STUCK := "user://mods/fubar/fubarfor_stuck.gd"
const MASS := "user://mods/fubar/fubarfor_mass.gd"
const HUNT := "user://mods/fubar/fubarfor_hunt.gd"

const HELD := &"stage_hold"
const LED_AT := &"fubar_assault"
## A squad that he hasn't led for this long was left behind.
const LEFT_BEHIND_S := 5.0

## The squads of an attack take part when they are this near the flag, and it takes this many fighting men.
const REACH_M := 300.0
const LEAST := 4
## Where they shoot from: two rows round the flag, with room for this many men in a full circle, 3 m each.
## Whoever is nearer than STAY_M stays where he is.
const LINE_M := 70.0
const ROW_M := 4.0
const PLACES := 146
const STAY_M := 90.0
## Crews with mortars, drones or missiles stay where they are, or this far off. A mortar reaches 250 m.
const CREWS_M := 200.0
## Cover counts for a place this near it, if it protects this well from the side of the flag. Two men are
## at least APART_M from each other.
const COVER_M := 7.0
const COVERS := 0.5
const APART_M := 2.0
## How many free places he tries for one man.
const TRIES := 12

## The defenders are the enemies he has seen this near the flag in the last minute. In the recordings those
## were about as many as there really were, and three quarters of them where there were ten or more. His own
## men count from further off.
const DEFENDS_M := 100.0
const SEEN_S := 60.0
const FIGHTS_M := 150.0

## The middle man is this near: they are there.
const THERE_M := 95.0
## They go onto the flag with this many men for each defender after a look of LOOK_S, or with EDGE men after
## EDGE_S. On the way there, with fewer than WORSE and still further off than TOO_LATE_M, they stop again.
const WON := 2.5
const LOOK_S := 15.0
const EDGE := 1.5
const EDGE_S := 120.0
const WORSE := 1.2
const TOO_LATE_M := 40.0
## This many go onto the flag. The game counts men within 9 m of it.
const ON_FLAG := 8
const RING_M := 6.0
const RING_ROOM_M := 3.0
const GOLDEN := 0.618
## Machine gunners and marksmen only go when there are fewer others than this.
const ENOUGH_OTHERS := 4

## He calls it off with fewer men than this for each defender, for LOSING_S, or with this share of his men
## left while the fight isn't won, or when it takes too long.
const LOSING := 0.8
const LOSING_S := 20.0
const LEFT := 0.4
## Too long is when they haven't got NEARER_M nearer for WALK_S, or shoot at each other for FIGHT_S, or haven't
## taken the flag after TAKE_S. With EDGE men for each defender they stay for LONGEST_S: before that rule he left
## two of 34 simulated assaults to the enemy with 8 men against 4 and 10 against 2.
const NEARER_M := 10.0
const WALK_S := 180.0
const FIGHT_S := 240.0
const TAKE_S := 150.0
const LONGEST_S := 480.0

## A squad goes to its place on the line, but the game may move that a little.
const POST_M := 4.0
## A man who has lost his order or his way gets it again, but not every second. After a few times he gets
## another place.
const AGAIN_S := 5.0
const AGAIN := 3
## His mortars stop shooting at the flag when one of his men is this near it, as in the game's own assaults.
const LIFT_M := 48.0
const MORTARS_AT_M := 40.0

const TAKEN := "taken"
const NOBODY_LEFT := "nobody left"
const OUTNUMBERED := "outnumbered"
const TOO_MANY_LOST := "too many lost"
const TOO_LONG := "it took too long"
const ENDED := "the game ended the attack"


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("assaults"):
		seat.assaults = {"on": {}, "begun": 0, "went": 0, "taken": 0, "off": {}, "lost": 0}
	var on: Dictionary = seat.assaults.on
	# With this, fubarfor_army_goes.gd doesn't let the game break these attacks off.
	seat.assaults.at = seat.cmd.war.force._sim()
	_take_over(seat, now)
	for index: int in on.keys():
		if not _lead(seat, on[index], now):
			on.erase(index)
	_free_left_behind(seat, now)
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("assaults", {})
	if his.get("begun", 0) == 0:
		return ""
	var out := "assaults on flags: %d, went onto the flag %d times, took %d, men lost %d" % [his.begun, his.went,
		his.taken, his.lost]
	if not his.off.is_empty():
		out += ", called off: %s" % ", ".join(his.off.keys().map(func(why: String) -> String:
			return "%s %d" % [why, his.off[why]]))
	for a: Dictionary in his.on.values():
		out += ", now %s with %d men against %d, the middle one %.0f m away, %s" % [a.flag.letter, a.men, a.theirs,
			a.middle, "going onto it" if a.goes_in else "closing in"]
	return out


## The game's general gets his squads back when the seat isn't his any more.
func give_back(seat: Dictionary) -> void:
	var on: Dictionary = seat.get("assaults", {}).get("on", {})
	for a: Dictionary in on.values():
		for sq: Variant in a.squads:
			if is_instance_valid(sq):
				_let_go(seat, sq)
	# His other parts leave the squads in there alone.
	on.clear()


# --- Who takes part ---

## The squads of attacks that have gone in, as they come near their flag.
func _take_over(seat: Dictionary, now: float) -> void:
	var his: Dictionary = seat.assaults
	var force: Variant = seat.cmd.war.force
	for g: Dictionary in force._groups.get(force._k(seat.team), []):
		var flag: Variant = _flag_of(seat, g)
		if flag == null:
			continue
		# The game may send a squad in behind a tank, up to 34 m from the flag, and until then its men hear no orders.
		# This says that it has done so.
		g.walk_done = load(HULL_WALK)._key(g.target.at)
		if not _has_gone_in(force, g):
			continue
		var squads: Array = g.get("secs", []).filter(func(sq: Variant) -> bool: return _can_go(seat, flag, sq))
		if squads.is_empty():
			continue
		if not his.on.has(flag.index):
			var men := _fighters(squads).size()
			var theirs := foes_known(seat, flag.at)
			if men < LEAST or men + _vehicles(seat, flag.at) < theirs:
				continue
			his.on[flag.index] = {"flag": flag, "squads": [], "posts": {}, "groups": {}, "orders": {}, "places": {},
				"ever": {}, "most": 0, "sent": 0, "men": men, "theirs": theirs, "seen": theirs, "middle": 0.0,
				"nearest": INF, "began": now, "goes_in": false, "since": now, "there": -1.0, "losing": -1.0}
			his.begun += 1
			_say(seat, now, "assault on %s: %d men against %d he knows of" % [flag.letter, men, theirs])
		var a: Dictionary = his.on[flag.index]
		a.groups[g.id] = g
		for sq: Variant in squads:
			a.squads.append(sq)
			a.posts[sq.get_instance_id()] = _post(force, flag.at, sq)
			# Or the squad takes his men's orders for its own posts on the flag, and cancels them.
			sq._posted = false
		# A carrier on its way to fetch a squad calls the men in every round. The game ends that after a while.
		for ride: Dictionary in seat.cmd.armour._lift.values():
			if squads.has(ride.squad):
				ride.since = -INF


## The flag an attack is for, or null if it is for something else or the flag is his side's.
func _flag_of(seat: Dictionary, g: Dictionary) -> Variant:
	var points: Variant = seat.cmd.net.points
	if points == null or g.target.get("kind") != "point":
		return null
	for flag: Variant in points.points:
		if flag.index == g.target.get("point") and flag.holder != seat.team:
			return flag
	return null


## Not a look at the enemy, nor men who arrive by air or in carriers: the game leads those in its own way. If the
## attack waits for its smoke, so does he.
func _has_gone_in(force: Variant, g: Dictionary) -> bool:
	var kinds: Script = load(FORCE)
	return g.phase == kinds.Phase.ATTACK and g.get("hhour", false) and not g.has("answer") and not g.has("rush") \
		and g.plan not in [kinds.Plan.PROBE, kinds.Plan.AIRBORNE] and force._sim() >= g.get("smoke_hold_until", -INF)


func _can_go(seat: Dictionary, flag: Variant, sq: Variant) -> bool:
	return _is_his(seat, sq) and not sq.player and not sq.medical and _apart(sq.centre(), flag.at) <= REACH_M \
		and sq.ammo_state() >= seat.cmd.effective(seat.team).attack_ammo \
		and not sq.alive().any(func(man: Variant) -> bool: return man.body.carrier != null) \
		and not load(RETREAT).retreating(sq) \
		and not seat.assaults.on.values().any(func(a: Dictionary) -> bool: return a.squads.has(sq))


## The men of these squads who fight on foot: no crews, no medics.
func _fighters(squads: Array) -> Array:
	var kinds: Dictionary = load(SOLDIER).Kind
	var out := []
	for sq: Variant in squads:
		out += sq.alive().filter(func(man: Variant) -> bool:
			return _fights(kinds, man.body) and man.body.on_gun == null and not man.suspended and not man.build_ordered)
	return out


static func _fights(kinds: Dictionary, body: Variant) -> bool:
	return body.cls.kind in [kinds.RIFLEMAN, kinds.LMG, kinds.MARKSMAN, kinds.SUPPORT, kinds.ROCKET, kinds.ENGINEER]


# --- One assault ---

## False when it is over.
func _lead(seat: Dictionary, a: Dictionary, now: float) -> bool:
	_drop_others(seat, a)
	a.squads = a.squads.filter(func(sq: Variant) -> bool:
		return is_instance_valid(sq) and not sq.alive().is_empty() and not load(RETREAT).retreating(sq))
	var men := _fighters(a.squads)
	for man: Variant in men:
		a.ever[man.get_instance_id()] = man
	# Or the places of those who have fallen, or whose squad has gone, would stay taken. One who gets up again gets
	# another.
	var here := {}
	for sq: Variant in a.squads:
		for man: Variant in sq.alive():
			here[man.get_instance_id()] = true
	for id: int in a.orders.keys():
		if not here.has(id):
			a.orders.erase(id)
	a.men = men.size()
	a.most = maxi(a.most, a.men)
	a.sent = maxi(a.sent, a.groups.values().reduce(func(n: int, g: Dictionary) -> int:
		return n + load(MASS).worth(g.secs, g.hulls), 0))
	a.theirs = foes_known(seat, a.flag.at)
	a.seen = maxi(a.seen, a.theirs)
	var why := _why_over(seat, a, men, now)
	if why != "":
		_finish(seat, a, why, now)
		return false
	_decide(seat, a, men, now)
	if a.goes_in:
		_send_onto_flag(seat, a, men, now)
	for man: Variant in men:
		_keep_going(seat, a, man, now)
	_lift_mortars(seat, a, men)
	for sq: Variant in a.squads:
		_hold(a, sq, now)
	# The game ends an attack that gets nowhere for a while, or loses three in ten. This part decides that itself.
	for g: Dictionary in a.groups.values():
		g.hp_t = seat.cmd.war.force._sim()
		g.peak_eq = 0.0
	return true


## When the game gives an attack another target meanwhile, that one gets its squads back.
func _drop_others(seat: Dictionary, a: Dictionary) -> void:
	for id: int in a.groups.keys():
		var g: Dictionary = a.groups[id]
		if g.target.get("point", -1) == a.flag.index:
			continue
		a.groups.erase(id)
		for sq: Variant in g.secs:
			if is_instance_valid(sq) and a.squads.has(sq):
				a.squads.erase(sq)
				_let_go(seat, sq)


## Why it is over, or "".
func _why_over(seat: Dictionary, a: Dictionary, men: Array, now: float) -> String:
	if a.flag.holder == seat.team:
		return TAKEN
	if a.groups.is_empty() or not (a.goes_in or men.is_empty() or _is_on(seat, a)):
		return ENDED
	if men.is_empty():
		return NOBODY_LEFT
	var ours := men_near(seat, a.flag.at) + men.filter(func(man: Variant) -> bool:
		return _apart(man.body.global_position, a.flag.at) > FIGHTS_M).size()
	if ours >= LOSING * a.theirs:
		a.losing = -1.0
	elif a.losing < 0.0:
		a.losing = now
	elif now - a.losing >= LOSING_S:
		return OUTNUMBERED
	if a.men < LEFT * a.most and ours < WON * a.theirs:
		return TOO_MANY_LOST
	var longest := WALK_S if a.there < 0.0 else FIGHT_S
	if a.goes_in:
		# A single enemy near the flag stops the clock, even one nobody has seen.
		longest = TAKE_S * (2.0 if a.flag.capture_team == seat.team else 1.0)
		if a.theirs > 0 and ours >= EDGE * a.theirs:
			longest = LONGEST_S
	return TOO_LONG if now - a.since > longest else ""


## Whether the game still has the attack. When it hasn't, its vehicles drive home, and no mortar fires for him.
func _is_on(seat: Dictionary, a: Dictionary) -> bool:
	var force: Variant = seat.cmd.war.force
	return force._groups.get(force._k(seat.team), []).any(func(g: Dictionary) -> bool: return a.groups.has(g.id))


## Onto the flag, or not yet.
func _decide(seat: Dictionary, a: Dictionary, men: Array, now: float) -> void:
	var off := men.map(func(man: Variant) -> float: return _apart(man.body.global_position, a.flag.at))
	off.sort()
	a.middle = off[off.size() / 2]
	if a.there < 0.0 and (a.middle <= THERE_M or a.middle < a.nearest - NEARER_M):
		a.there = now if a.middle <= THERE_M else -1.0
		a.nearest = a.middle
		a.since = now
	var ours := men_near(seat, a.flag.at)
	if a.goes_in:
		var enough := WON if off[0] > LINE_M + ROW_M else WORSE
		if off[0] > TOO_LATE_M and ours < enough * a.theirs:
			a.merge({"goes_in": false, "since": now, "there": now if a.middle <= THERE_M else -1.0, "orders": {},
				"places": {}}, true)
			_say(seat, now, "assault on %s: not onto the flag yet, %d men against %d" % [a.flag.letter, ours, a.theirs])
		return
	var looked: float = now - a.there if a.there >= 0.0 else -1.0
	if a.seen == 0 or (looked >= LOOK_S and ours >= WON * a.theirs) or (looked >= EDGE_S and ours >= EDGE * a.theirs):
		a.merge({"goes_in": true, "since": now}, true)
		seat.assaults.went += 1
		_say(seat, now, "assault on %s: onto the flag, %d men against %d" % [a.flag.letter, a.men, a.theirs])


func _finish(seat: Dictionary, a: Dictionary, why: String, now: float) -> void:
	var his: Dictionary = seat.assaults
	var lost: int = a.ever.values().filter(_is_down).size()
	his.lost += lost
	if why == TAKEN:
		his.taken += 1
	else:
		his.off[why] = his.off.get(why, 0) + 1
		for g: Dictionary in a.groups.values() if why != ENDED else []:
			if a.theirs > 0 and seat.has("mass"):
				load(MASS).leave(seat, g.target.id, a.sent, a.theirs)
			# With these words the game waits a while before it attacks the flag again.
			load(MASS).end(seat, g, "pulled back: %s" % why)
	_say(seat, now, "assault on %s: %s after %.0f s, %d men left against %d, %d lost" % [a.flag.letter, why,
		now - a.began, a.men, a.theirs, lost])
	for sq: Variant in a.squads:
		_let_go(seat, sq)
		# Until the game has something else for them.
		_send(sq, a.flag.at if why == TAKEN and not _fighters([sq]).is_empty() else sq.centre())
		if why not in [TAKEN, ENDED] and a.theirs > 0 and _apart(sq.centre(), a.flag.at) <= FIGHTS_M:
			load(RETREAT).general_take(seat.cmd.game, sq)


## The enemies he has seen near a place lately. A tank or carrier counts as HULL_MEN men, except this one.
static func foes_known(seat: Dictionary, at: Vector3, but := 0) -> int:
	var cmd: Variant = seat.cmd
	var roles: Dictionary = load(ODDS).Role
	var known: Dictionary = cmd.brain.intel._rec.get(seat.team, {})
	var n := 0
	for id: int in known:
		var foe: Variant = instance_from_id(id) if is_instance_id_valid(id) else null
		var seen: Dictionary = known[id]
		if foe == null or id == but or seen.kind == "work" or foe.dead or cmd._now() - seen.t > SEEN_S \
				or _apart(seen.pos, at) > DEFENDS_M:
			continue
		if seen.kind == "hull":
			n += load(FORCE).HULL_MEN * int(seen.role in [roles.TANK, roles.IFV, roles.TECH])
		else:
			n += int(seen.role != roles.NONE and not foe.downed)
	return n


## The fighting men of his side near a place, with his allies', and what their tanks and carriers count for.
static func men_near(seat: Dictionary, at: Vector3) -> int:
	var kinds: Dictionary = load(SOLDIER).Kind
	return seat.cmd.game.soldiers.filter(func(body: Variant) -> bool:
		return is_instance_valid(body) and body.team == seat.team and not body.dead and not body.downed \
			and not body.surrendered and _fights(kinds, body) and _apart(body.global_position, at) <= FIGHTS_M).size() \
		+ _vehicles(seat, at)


## In men, as the game reckons it.
static func _vehicles(seat: Dictionary, at: Vector3) -> int:
	var odds: Script = load(ODDS)
	return load(FORCE).HULL_MEN * seat.cmd.game.vehicles.filter(func(v: Variant) -> bool:
		return is_instance_valid(v) and v.team == seat.team and not v.dead and _apart(v.global_position, at) <= FIGHTS_M \
			and odds.role_of_hull(v.kind) in [odds.Role.TANK, odds.Role.IFV, odds.Role.TECH]).size()


## The game removes the dead after a while.
func _is_down(man: Variant) -> bool:
	return not is_instance_valid(man) or not is_instance_valid(man.body) or man.body.dead or man.body.downed


# --- Each man's order ---

## The nearest ones go, until enough are on it or on their way. When one falls, the next one goes.
func _send_onto_flag(seat: Dictionary, a: Dictionary, men: Array, now: float) -> void:
	var kinds: Dictionary = load(SOLDIER).Kind
	var going := men.filter(func(man: Variant) -> bool:
		return a.orders.get(man.get_instance_id(), {}).get("onto", false))
	var stay := men.filter(func(man: Variant) -> bool: return man.body.cls.kind in [kinds.LMG, kinds.MARKSMAN])
	if men.size() - stay.size() < ENOUGH_OTHERS:
		stay = []
	var rest := men.filter(func(man: Variant) -> bool:
		return not going.has(man) and not stay.has(man) and not is_busy(man) and not load(HUNT).is_hunting(seat, man))
	rest.sort_custom(func(one: Variant, other: Variant) -> bool:
		return _apart(one.body.global_position, a.flag.at) < _apart(other.body.global_position, a.flag.at))
	for man: Variant in rest.slice(0, maxi(ON_FLAG - going.size(), 0)):
		_give(a, man, on_flag(seat, a.flag, a.orders, man), true, now)


## Everybody else who is too far off gets a place to shoot from. One who lost his order gets it again.
func _keep_going(seat: Dictionary, a: Dictionary, man: Variant, now: float) -> void:
	var id: int = man.get_instance_id()
	# He has orders of his own until the hunt is over. Then he gets a place again.
	if load(HUNT).is_hunting(seat, man):
		a.orders.erase(id)
		return
	if is_busy(man) and not a.orders.get(id, {}).get("onto", false):
		return
	if not a.orders.has(id):
		if _apart(man.body.global_position, a.flag.at) > STAY_M:
			_give(a, man, _to_shoot_from(seat, a, man), false, now)
		elif man.order_direct:
			# He was on his way onto the flag, or the game had sent him somewhere.
			_give(a, man, [man.body.global_position, null], false, now)
		return
	var order: Dictionary = a.orders[id]
	if order.at == Vector3.INF or now - order.when < AGAIN_S:
		return
	var has_it: bool = _apart(man.order_at, order.at) < 1.0
	if has_it and (man.order_direct or _apart(man.body.global_position, order.at) <= order.room + APART_M):
		return
	if order.times >= AGAIN:
		a.orders.erase(id)
		return
	order.when = now
	order.times += 1
	_tell(man, order)


## A man goes for rounds by himself when he has few left, or helps a wounded one.
static func is_busy(man: Variant) -> bool:
	var states: Dictionary = load(BRAIN).State
	return man.state in [states.FETCH_CRATE, states.RESUPPLY, states.DRAW_AMMO, states.RESCUE_GO, states.RESCUE_DRAG,
		states.RESCUE_HEAL]


## A place is [where, its cover or null]. Without one, the man stays with his squad.
func _give(a: Dictionary, man: Variant, place: Array, onto: bool, now: float) -> void:
	var order := {"at": place[0], "cover": place[1], "onto": onto, "when": now, "times": 1,
		"room": RING_ROOM_M if onto else COVER_M}
	a.orders[man.get_instance_id()] = order
	if order.at != Vector3.INF:
		_tell(man, order)


func _tell(man: Variant, order: Dictionary) -> void:
	var cover: Variant = order.cover
	if cover != null and not (cover.is_valid() and cover.is_free(man.body)):
		cover = null
	man.take_order(order.at, cover, order.room, true, load(BRAIN).OrderKind.ATTACK)
	man.push_order()


## On the side he comes from, in one of two rows, with nobody else there.
func _to_shoot_from(seat: Dictionary, a: Dictionary, man: Variant) -> Array:
	var from: Vector3 = man.body.global_position
	var first := roundi(atan2(from.z - a.flag.at.z, from.x - a.flag.at.x) / TAU * PLACES)
	var tried := 0
	for i in PLACES:
		var n := posmod(first + (ceili(i / 2.0) if i % 2 == 1 else -i / 2), PLACES)
		if a.places.has(n):
			continue
		if tried == TRIES:
			break
		tried += 1
		a.places[n] = true
		var row := ROW_M if n % 2 == 1 else -ROW_M
		var spot: Vector3 = a.flag.at + Vector3(LINE_M + row, 0, 0).rotated(Vector3.DOWN, TAU * n / PLACES)
		var place := near(seat, a.orders, man, spot, COVER_M, a.flag.at)
		if place[0] != Vector3.INF:
			return place
	return [Vector3.INF, null]


## A place for one man on a flag: in cover if there is any, or else spread out round it. `orders` are those of the
## others. fubarfor_hold.gd asks for this too, and for the next one.
static func on_flag(seat: Dictionary, flag: Variant, orders: Dictionary, man: Variant) -> Array:
	var place := near(seat, orders, man, flag.at, RING_M)
	if place[0] != Vector3.INF:
		return place
	for i in TRIES:
		var out := Vector3(minf(APART_M * sqrt(i), RING_M), 0, 0).rotated(Vector3.UP, TAU * i * GOLDEN)
		var open: Vector3 = seat.cmd.war.force._free(flag.at + out)
		if _apart(open, flag.at) <= RING_M + 1.0 and _is_open(orders, open):
			return [open, null]
	return [flag.at, null]


## The cover this near a spot that he can walk to, or else the open ground there. With `foe` it is the nearest one to
## the spot that protects from there, and without it the nearest one to him.
static func near(seat: Dictionary, orders: Dictionary, man: Variant, spot: Vector3, within: float,
		foe := Vector3.INF) -> Array:
	var game: Variant = seat.cmd.game
	var shoots := foe != Vector3.INF
	var stuck: Script = load(STUCK)
	var here: int = stuck.ground(game.map, man.body.global_position)
	var best := [Vector3.INF, null]
	var least := INF
	for cover: Variant in game.cover.near(spot, within, seat.team) if game.cover != null else []:
		var off := _apart(cover.position, spot if shoots else man.body.global_position)
		if off < least and _apart(cover.position, spot) <= within and not cover.upper and cover.is_valid() \
				and cover.is_free(man.body) and (not shoots or cover.protection_from(foe) >= COVERS) \
				and _is_open(orders, cover.position) and stuck.ground(game.map, cover.position) == here:
			least = off
			best = [cover.position, cover]
	if best[1] == null:
		var open: Vector3 = seat.cmd.war.force._free(spot)
		if _apart(open, spot) <= within and _is_open(orders, open) and stuck.ground(game.map, open) == here:
			best = [open, null]
	return best


static func _is_open(orders: Dictionary, at: Vector3) -> bool:
	return orders.values().all(func(order: Dictionary) -> bool: return _apart(order.at, at) >= APART_M)


## Where the squad's middle goes, for those without an order of their own.
func _post(force: Variant, flag_at: Vector3, sq: Variant) -> Vector3:
	var crew := _fighters([sq]).is_empty()
	var from: Vector3 = sq.centre()
	if _apart(from, flag_at) <= (CREWS_M if crew else STAY_M):
		return from
	return force._free(flag_at + (from - flag_at).normalized() * (CREWS_M if crew else LINE_M))


# --- The game's hands off ---

func _hold(a: Dictionary, sq: Variant, now: float) -> void:
	var orders: Dictionary = load(SQUAD).Cmd
	var post: Vector3 = a.posts[sq.get_instance_id()]
	sq.set_meta(HELD, true)
	sq.set_meta(LED_AT, now)
	# The game itself turns the walk into a halt when they are there.
	if sq.cmd not in [orders.MOVE, orders.HOLD] or _apart(sq.cmd_at, post) > POST_M:
		_send(sq, post)


func _send(sq: Variant, to: Vector3) -> void:
	sq.cmd = load(SQUAD).Cmd.MOVE
	sq.cmd_at = to
	sq.objective = to


func _let_go(seat: Dictionary, sq: Variant) -> void:
	sq.remove_meta(HELD)
	sq.remove_meta(LED_AT)
	# The wounded, too: one in four gets up again, and would go there by himself.
	for man: Variant in sq.members:
		if is_instance_valid(man) and is_instance_valid(man.body) and not man.body.dead and man.has_order() \
				and not load(HUNT).is_hunting(seat, man):
			man.clear_order()


func _free_left_behind(seat: Dictionary, now: float) -> void:
	for sq: Variant in seat.cmd.game.squads:
		if _is_his(seat, sq) and sq.has_meta(LED_AT) and absf(now - sq.get_meta(LED_AT)) > LEFT_BEHIND_S:
			_let_go(seat, sq)


## The game's attacks fire mortars at the flag without asking who is there.
func _lift_mortars(seat: Dictionary, a: Dictionary, men: Array) -> void:
	if not men.any(func(man: Variant) -> bool: return _apart(man.body.global_position, a.flag.at) <= LIFT_M):
		return
	for mortar: Variant in seat.cmd.game.mortars:
		if is_instance_valid(mortar) and _is_his(seat, mortar.no1) and mortar.busy() and mortar.ceasable() \
				and not mortar.standing() and _apart(mortar.target, a.flag.at) <= MORTARS_AT_M:
			mortar.cease()


func _is_his(seat: Dictionary, o: Variant) -> bool:
	return is_instance_valid(o) and o.team == seat.team and (seat.force < 0 or load(BOTS).seat_of(o) == seat.force)


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])


static func _apart(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
