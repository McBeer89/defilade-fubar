extends RefCounted
## FUBAR's raids on bases behind the enemy's lines. fubarfor.gd, beside this file, runs it every second of the match,
## inside his own turn. What it remembers is in seat.raid.
##
## A base that is taken costs the enemy 25 tickets, as many as 25 men, and the price of a new one. In 19 recorded
## matches three men or fewer guarded a headquarters more than half of the time, and nobody at all a person's half of
## the time. The game's bots only go there while somebody sees that a base is empty: with their army they never do,
## because the long way counts so much against it.
##
## So once in a while some 15 of his men go to one, from squads that guard his quiet bases or have nothing to do. They
## go round the enemies he knows of and the ways the enemy's men take to the front, and they run. Every man has his own
## orders for that, because a squad on the march goes from cover to cover and takes twice as long. Near the base they
## wait for each other. Then they all run into it, and fight there until it's theirs. The nearest flag of the enemy's is
## next, if enough of them are left.
##
## A base that they have taken they blow up, as the game lets anybody do with one of his own. It is too far off to
## supply and to guard, and he would lose 25 tickets if the enemy took it back.
##
## The game's general doesn't lead a squad with the mark HELD. When this part ends without letting them go,
## fubarfor_assault.gd does it: LED_AT says when somebody last led them.

const BOTS := "res://scripts/logistics/rts_seat.gd"
const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const FORCE := "res://scripts/logistics/rts_force.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"
const BRAIN := "res://scripts/ai/soldier_brain.gd"
const SQUAD := "res://scripts/ai/squad.gd"
const RETREAT := "res://scripts/ai/tactical_retreat.gd"
const LAYER := "res://scripts/ui/command.gd"
const ASSAULT := "user://mods/fubar/fubarfor_assault.gd"
const AMBUSH := "user://mods/fubar/fubarfor_ambush.gd"
const POSTS := "user://mods/fubar/fubarfor_posts.gd"
const RELIEF := "user://mods/fubar/fubarfor_relief.gd"
const WAYS := "user://mods/fubar/fubarfor_ways.gd"

const HELD := &"stage_hold"
const LED_AT := &"fubar_assault"
## A man has one of these while fubarfor_hunt.gd or fubarfor_hold.gd leads him.
const LED_ELSEWHERE := [&"fubar_hunt", &"fubar_hold", &"fubar_rescue"]

## Not before this, not again so soon after one, and not where one failed.
const EARLIEST_S := 600.0
const LOOK_S := 10.0
const REST_S := 180.0
const FAILED_S := 900.0
## He reckons with this many men at a base, or as many as he knows of, and sends EACH men for one of them: in simulated
## matches 16 or more took all three headquarters they came to, and up to 13 took 5 of 12. But no more than SHARE of all
## his fighting men, and none from squads with fewer than IN_SQUAD.
const GUARDS := 3
const EACH := 5.0
const SHARE := 0.33
const IN_SQUAD := 3
## The squads are this near to each other when they set out.
const TOGETHER_M := 300.0
## A base this near to one of his side's is for his army: too many of the enemy's men are there.
const BEHIND_M := 400.0

## They keep away from enemies this many times as much as an attack does, and from the straight ways between the
## enemy's headquarters and his flags and bases. That counts ROAD up to ROAD_FULL_M from it, and less up to ROAD_NONE_M.
const SHY := 3.0
const ROAD := 0.6
const ROAD_FULL_M := 60.0
const ROAD_NONE_M := 160.0
const LONGEST_M := 2600.0
## They wait for each other at the last point of their way that is this far from the base.
const GATHER_M := 150.0

## A man goes for the next point when he is this near to the last one, but no more than one point ahead of the slowest.
## Nobody waits for one who has been on his way to a point for LATE_S.
const NEXT_M := 14.0
const LATE_S := 60.0
## A man who has lost his order gets it again, but not every second.
const LOST_S := 5.0
const ROOM_M := 3.0
## They go in when so many are there, or so long after the first one.
const THERE := 0.75
const WAIT_S := 45.0
## Enemies on foot who were seen this lately are near when one of his men is this near to them. If his men are fewer
## than ROUND times as many, they go round them, and with fewer than HOME times as many they go home. So they do with
## fewer than LEFT of them, or after LONGEST_S.
const FRESH_S := 5.0
const CLOSE_M := 70.0
const ROUND := 3.0
const ROUND_S := 10.0
const HOME := 1.5
const LEFT := 0.5
const LONGEST_S := 900.0

## This many go into the base, which takes it, and the others stand round it, ROUND_IT_M from its middle, in cover if there
## is any. A man runs until he is RUN_M from his place, and fights only from there on.
const ON_IT := 8
const ROUND_IT_M := 18.0
const RUN_M := 25.0
## One living man of the enemy's within DEFENDS_M keeps them from taking it, whoever he is. After HELD_UP_S of that, those
## round it go for the enemies he knows of there, or a TURN farther round to look for them, and again every AGAIN_S.
const DEFENDS_M := 46.0
const HELD_UP_S := 10.0
const AGAIN_S := 10.0
const TURN := 0.125
## They give up when there are fewer of them than LOSING for each enemy he knows of there for LOSING_S, or after STORM_S.
## With fewer than BEATEN of those who went in, they give up at once, unless there are still more of them than enemies.
const LOSING := 0.8
const LOSING_S := 20.0
const BEATEN := 0.4
const STORM_S := 480.0
## From a base they have taken they go on to one of the enemy's flags or to another base, no farther than this and if
## they are so many times as many as the men he reckons with there.
const ONWARD_M := 500.0
const ONWARD := 3.0

enum Phase {GOES, STORMS, RETURNS}


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("raid"):
		seat.raid = {"out": {}, "next": EARLIEST_S, "why": {}, "failed": {}, "sent": 0, "there": 0, "taken": 0, "men": 0,
			"lost": 0}
	var his: Dictionary = seat.raid
	if his.out.is_empty() and now >= his.next:
		his.next = now + LOOK_S
		var why := _set_out(seat, now)
		if why != "":
			his.why[why] = his.why.get(why, 0) + 1
	if not his.out.is_empty() and not _lead(seat, his.out, now):
		his.out = {}
		his.next = now + REST_S
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("raid", {})
	if his.is_empty() or (his.sent == 0 and his.why.is_empty()):
		return ""
	var out := "raids: %d, got there %d times, took %d, men lost %d of %d" % [his.sent, his.there, his.taken, his.lost, his.men]
	if not his.out.is_empty():
		out += ", now %d men %s" % [_men(his.out).size(),
			["on their way to %s", "in %s", "on their way back from %s"][his.out.phase] % his.out.name]
	var all := 0
	for n: int in his.why.values():
		all += n
	var whys: Array = his.why.keys()
	whys.sort_custom(func(a: String, b: String) -> bool: return his.why[a] > his.why[b])
	if all > 0:
		out += "; what stopped one: %s" % ", ".join(whys.slice(0, 4).map(func(why: String) -> String:
			return "%d%% %s" % [roundi(100.0 * his.why[why] / all), why]))
	return out


func give_back(seat: Dictionary) -> void:
	var his: Dictionary = seat.get("raid", {})
	if not his.is_empty() and not his.out.is_empty():
		_let_go(his.out)
		his.out = {}


# --- Setting out ---

## Sends a raid, or says what stops him.
func _set_out(seat: Dictionary, now: float) -> String:
	var cmd: Variant = seat.cmd
	if not seat.get("alarm", {}).get("on", {}).is_empty():
		return "an alarm"
	if cmd.war.points_short(seat.team) > 0:
		return "flags need men"
	if _attack_gathers(seat):
		return "an attack gathers"
	var targets := _targets(seat, now)
	if targets.is_empty():
		return "no base he can take"
	var able := _able(seat)
	var most := SHARE * _fighters(cmd.game.squads.filter(_owns.bind(seat))).size()
	var why := ""
	for target: Dictionary in targets:
		if target.need > most:
			why = "too few men in all"
			continue
		var squads := _who_goes(able, target)
		if squads.is_empty():
			why = "too few men with nothing to do"
			continue
		var way := _way(seat, _centre(_all(squads)), target.at)
		if way.is_empty():
			why = "no safe way"
			seat.raid.failed[target.what.get_instance_id()] = now + FAILED_S
			continue
		_send(seat, target, squads, way, now)
		return ""
	return why


func _attack_gathers(seat: Dictionary) -> bool:
	var force: Variant = seat.cmd.war.force
	return force._groups.get(force._k(seat.team), []).any(func(g: Dictionary) -> bool:
		return g.phase == load(FORCE).Phase.FORM and not g.has("answer"))


## The bases behind the enemy's lines that he knows of, the ones with the fewest guards first, and among them the
## nearest to his side's own. One in a house has no yard to run into.
func _targets(seat: Dictionary, now: float) -> Array:
	var bases: Dictionary = load(AMBUSH)._known_bases(seat)
	var out := []
	for id: int in bases:
		var base: Variant = instance_from_id(id)
		var far := _apart(_nearest_base(seat, bases[id]), bases[id])
		if base.built and not base.invulnerable and not base.post and base.house == null and far >= BEHIND_M \
				and now >= seat.raid.failed.get(id, 0.0):
			out.append({"what": base, "flag": false, "at": bases[id], "far": far, "need": EACH * _guards(seat, bases[id])})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.need < b.need or (a.need == b.need and a.far < b.far))
	return out


func _guards(seat: Dictionary, at: Vector3) -> int:
	return maxi(GUARDS, load(ASSAULT).foes_known(seat, at))


## Of his side's bases. INF if there is none.
func _nearest_base(seat: Dictionary, at: Vector3) -> Vector3:
	var best := Vector3.INF
	for base: Variant in seat.cmd.net.fobs:
		if is_instance_valid(base) and base.team == seat.team and base.built and base.hp > 0.0 \
				and _apart(base.global_position, at) < _apart(best, at):
			best = base.global_position
	return best


## His squads of riflemen that wait, dig or guard a base, and that nothing else needs, nor any of their men.
func _able(seat: Dictionary) -> Array:
	var cmd: Variant = seat.cmd
	var war: Variant = cmd.war
	var tasks: Dictionary = load(COMMANDER).Task
	var riding: Array = [] if cmd.mounted == null else cmd.mounted.held(seat.team)
	return war._loose(cmd._my_squads(seat.team)).filter(func(sq: Variant) -> bool:
		var job: Dictionary = cmd._plan.get(sq.get_instance_id(), {})
		return job.get("task", tasks.SCREEN) in [tasks.SCREEN, tasks.DIG, tasks.GARRISON] and not job.get("tunnel", false) \
			and not sq.player and not sq.medical and not sq.in_contact() and not war.is_picket(seat.team, sq) \
			and not war.force.holds_section(sq) and not cmd.ops.holds_squad(sq) and not riding.has(sq) \
			and not war._pad_crew.values().has(sq) and sq != war._work_party.get(seat.team) \
			and sq != cmd._stakes.get(seat.team, {}).get("sq") and not load(RETREAT).retreating(sq) \
			and not load(POSTS).is_in_front(seat, sq) and load(RELIEF)._is_infantry(sq) \
			and _fighters([sq]).size() >= IN_SQUAD and sq.ammo_state() >= cmd.effective(seat.team).attack_ammo \
			and not sq.alive().any(func(man: Variant) -> bool:
				return man.body.carrier != null or LED_ELSEWHERE.any(man.has_meta)))


## Enough squads that are near each other, and as near to the base as possible.
func _who_goes(able: Array, target: Dictionary) -> Array:
	var best := []
	var least := INF
	for first: Variant in able:
		var far := _apart(first.centre(), target.at)
		if far >= least:
			continue
		var near := able.filter(func(sq: Variant) -> bool: return _apart(sq.centre(), first.centre()) <= TOGETHER_M)
		near.sort_custom(func(a: Variant, b: Variant) -> bool:
			return _apart(a.centre(), first.centre()) < _apart(b.centre(), first.centre()))
		var go := []
		for sq: Variant in near:
			if _fighters(go).size() < target.need:
				go.append(sq)
		if _fighters(go).size() >= target.need:
			best = go
			least = far
	return best


func _send(seat: Dictionary, target: Dictionary, squads: Array, way: Array, now: float) -> void:
	# Some may stand in a trench, with orders to stay there.
	squads.map(seat.cmd._release_line)
	# A carrier on its way to fetch one calls its men in every round. The game ends that after a while.
	for ride: Dictionary in seat.cmd.armour._lift.values():
		if squads.has(ride.squad):
			ride.since = -INF
	var men := _all(squads)
	seat.raid.out = {"squads": squads, "men": men.size(), "ever": {}, "began": now}
	seat.raid.sent += 1
	seat.raid.men += men.size()
	_aim(seat, target, way, men, now)
	_say(seat, now, "raid: %d men in %d squads go to %s, %.0f m away, by %s" % [men.size(), squads.size(), seat.raid.out.name,
		_apart(_centre(men), target.at), " ".join(way.map(func(at: Vector3) -> String: return "(%.0f, %.0f)" % [at.x, at.z]))])


func _aim(seat: Dictionary, target: Dictionary, way: Array, men: Array, now: float) -> void:
	var name := "their base"
	if target.flag:
		name = "flag %s" % target.what.letter
	elif seat.cmd.net.is_main_fob(target.what):
		name = "their headquarters"
	seat.raid.out.merge({"what": target.what, "id": target.what.get_instance_id(), "flag": target.flag, "at": target.at,
		"name": "%s at (%.0f, %.0f)" % [name, target.at.x, target.at.z], "phase": Phase.GOES, "strong": men.size(),
		"way": way, "steps": {}, "there": -1.0, "round": -INF, "since": now}, true)


# --- Their way ---

## The points of the way with the fewest enemies, up to `stop` before its end. None if it is too long, or if there is
## water in between.
func _way(seat: Dictionary, from: Vector3, to: Vector3, stop := GATHER_M) -> Array:
	var ways: Variant = load(WAYS).new()
	var danger: Dictionary = ways._danger(seat, to)
	_add_roads(seat, ways, danger)
	for square: Vector2i in danger:
		danger[square] *= SHY
	var grid: AStarGrid2D = ways._grid(seat, from, to, danger)
	if grid == null:
		return []
	# A base on a bank may have the middle of its square in the water.
	var end: Vector2i = ways._inside(grid, to)
	grid.set_point_solid(end, false)
	var squares := grid.get_id_path(ways._inside(grid, from), end)
	if squares.is_empty():
		return []
	var out := []
	for square: Vector2i in squares.slice(1):
		var at: Vector3 = seat.cmd.war.force._free(ways._middle(square))
		if _apart(at, to) < stop:
			break
		out.append(at)
	if out.is_empty():
		return [from]
	return out if ways._measure([from] + out, {}).x <= LONGEST_M else []


## Where the enemy's men walk, as far as he can tell: from their headquarters to their other bases and to every flag
## that isn't his side's.
func _add_roads(seat: Dictionary, ways: Variant, danger: Dictionary) -> void:
	var net: Variant = seat.cmd.net
	var bases: Dictionary = load(AMBUSH)._known_bases(seat)
	var ends := bases.keys().filter(func(id: int) -> bool: return not net.is_main_fob(instance_from_id(id))).map(
		func(id: int) -> Vector3: return bases[id])
	if net.points != null:
		for flag: Variant in net.points.points:
			if flag.holder != seat.team:
				ends.append(flag.at)
	var edge := ceili(seat.cmd.game.arena.half / ways.SQUARE)
	for id: int in bases:
		if not net.is_main_fob(instance_from_id(id)):
			continue
		for x in range(-edge, edge + 1):
			for y in range(-edge, edge + 1):
				var square := Vector2i(x, y)
				var at: Vector3 = ways._middle(square)
				var off := INF
				for end: Vector3 in ends:
					off = minf(off, _apart(at, Geometry3D.get_closest_point_to_segment(at, bases[id], end)))
				if off < ROAD_NONE_M:
					danger[square] = danger.get(square, 0.0) \
						+ ROAD * minf((ROAD_NONE_M - off) / (ROAD_NONE_M - ROAD_FULL_M), 1.0)


# --- While they are out ---

## False when it is over.
func _lead(seat: Dictionary, out: Dictionary, now: float) -> bool:
	for sq: Variant in out.squads.duplicate():
		if not is_instance_valid(sq) or sq.alive().is_empty() or load(RETREAT).retreating(sq):
			out.squads.erase(sq)
			_free(sq)
	var men := _men(out)
	if men.is_empty():
		return _end(seat, out, "nobody left", now)
	for man: Variant in men:
		out.ever[man.get_instance_id()] = man
	var at := _centre(men)
	match out.phase:
		Phase.GOES:
			var why := _why_home(seat, out, men, now)
			if why != "":
				seat.raid.failed[out.id] = now + FAILED_S
				if not _turn_home(seat, out, men, why, now):
					return false
			elif _march(seat, out, men, now):
				seat.raid.there += 1
				_say(seat, now, "raid: they are at %s after %.0f s, %d of %d men" % [out.name, now - out.began, men.size(), out.men])
				out.merge({"phase": Phase.STORMS, "strong": men.size(), "since": now, "losing": -1.0, "orders": {},
					"held_up": INF, "turns": 0}, true)
			else:
				at = out.way[out.slowest]
		Phase.STORMS:
			if _is_his(seat, out):
				if not _is_taken(seat, out, men, now):
					return false
			else:
				var why := _why_beaten(seat, out, men, now)
				if why != "":
					seat.raid.failed[out.id] = now + FAILED_S
					if not _turn_home(seat, out, men, why, now):
						return false
				else:
					_storm(seat, out, men, now)
					at = out.at
		Phase.RETURNS:
			if _march(seat, out, men, now) or now - out.since > LONGEST_S:
				return _end(seat, out, "they are back", now)
			at = out.way[out.slowest]
	for sq: Variant in out.squads:
		_hold(sq, at, now)
	return true


## His helicopter leaves this base to them (fubarfor_strikes.gd).
static func is_going_to(seat: Dictionary, id: int) -> bool:
	var out: Dictionary = seat.get("raid", {}).get("out", {})
	return not out.is_empty() and out.id == id and out.phase != Phase.RETURNS


## Whether it's his side's by now.
func _is_his(seat: Dictionary, out: Dictionary) -> bool:
	return is_instance_valid(out.what) and (out.what.holder if out.flag else out.what.team) == seat.team


func _stands(out: Dictionary) -> bool:
	return is_instance_valid(out.what) and (out.flag or out.what.hp > 0.0)


## Why they turn back before they are there, or "". They go round enemies who are too many to run past.
func _why_home(seat: Dictionary, out: Dictionary, men: Array, now: float) -> String:
	if not _stands(out) or _is_his(seat, out):
		return "it is no longer the enemy's"
	if men.size() < LEFT * out.strong:
		return "too many lost"
	if now - out.since > LONGEST_S:
		return "it took too long"
	var near := _enemies_near(seat, men)
	if men.size() < HOME * near:
		return "%d enemies on the way" % near
	if men.size() < ROUND * near and now - out.round >= ROUND_S:
		out.round = now
		var way := _way(seat, _centre(men), out.at)
		if not way.is_empty():
			out.merge({"way": way, "steps": {}}, true)
	return ""


func _enemies_near(seat: Dictionary, men: Array) -> int:
	var cmd: Variant = seat.cmd
	return cmd.brain.intel._rec.get(seat.team, {}).values().filter(func(seen: Dictionary) -> bool:
		return seen.kind not in ["work", "hull"] and cmd._now() - seen.t <= FRESH_S and men.any(func(man: Variant) -> bool:
			return _apart(man.body.global_position, seen.pos) <= CLOSE_M)).size()


## Everybody runs from point to point, and nobody gets far ahead. Returns whether they are there.
func _march(seat: Dictionary, out: Dictionary, men: Array, now: float) -> bool:
	var last: int = out.way.size() - 1
	out.slowest = last
	for man: Variant in men:
		var id: int = man.get_instance_id()
		if not out.steps.has(id):
			out.steps[id] = {"n": out.steps.size(), "when": -INF}
			_go_for(seat, out, out.steps[id], _first(out.way, man.body.global_position), now)
		if now - out.steps[id].since <= LATE_S:
			out.slowest = mini(out.slowest, out.steps[id].i)
	var there := 0
	for man: Variant in men:
		var step: Dictionary = out.steps[man.get_instance_id()]
		if _apart(man.body.global_position, step.to) <= NEXT_M:
			if step.i == last:
				there += 1
				continue
			if step.i > out.slowest:
				continue
			_go_for(seat, out, step, step.i + 1, now)
		_run_to(man, step, now)
	if there > 0 and out.there < 0.0:
		out.there = now
	return there >= THERE * men.size() or (there > 0 and now - out.there > WAIT_S)


## The point he begins with: the nearest one.
func _first(way: Array, at: Vector3) -> int:
	return range(way.size()).reduce(func(best: int, i: int) -> int:
		return i if _apart(at, way[i]) < _apart(at, way[best]) else best)


## Each has his own place round the point.
func _go_for(seat: Dictionary, out: Dictionary, step: Dictionary, i: int, now: float) -> void:
	step.i = i
	step.since = now
	step.to = seat.cmd.war.force._free(out.way[i] + Vector3(2.5 * sqrt(step.n), 0, 0).rotated(Vector3.UP, step.n * 2.4))


## He stops for nobody. `when` is when he was told last: the game may send him elsewhere right after that.
func _run_to(man: Variant, step: Dictionary, now: float) -> void:
	var is_told := _apart(man.order_at, step.to) < 1.0
	if load(ASSAULT).is_busy(man) or (is_told and (man.order_direct or now - step.when < LOST_S)):
		return
	step.when = now
	man.take_order(step.to, null, ROOM_M, true, load(BRAIN).OrderKind.MOVE)


# --- In the base ---

## Everybody has a place of his own. When one falls who was in it, the nearest of the others takes his place.
func _storm(seat: Dictionary, out: Dictionary, men: Array, now: float) -> void:
	var here := men.map(func(man: Variant) -> int: return man.get_instance_id())
	for id: int in out.orders.keys():
		if not here.has(id):
			out.orders.erase(id)
	var goes_round := _is_held_up(out, now)
	var theirs := _defenders(seat, out.at) if goes_round else []
	var inside: int = out.orders.values().filter(func(order: Dictionary) -> bool: return order.inside).size()
	var beside := 0
	men.sort_custom(func(a: Variant, b: Variant) -> bool:
		return _apart(a.body.global_position, out.at) < _apart(b.body.global_position, out.at))
	for man: Variant in men:
		var id: int = man.get_instance_id()
		var was: Dictionary = out.orders.get(id, {})
		if was.is_empty() or (not was.inside and (goes_round or inside < ON_IT)):
			out.orders.erase(id)
			var goes_in := inside < ON_IT
			var place: Array
			if goes_in:
				inside += 1
				place = load(ASSAULT).on_flag(seat, out, out.orders, man)
			else:
				var turn: float = float(beside) / (men.size() - ON_IT) + TURN * out.turns
				place = _beside(seat, out, man, theirs[beside % theirs.size()] if not theirs.is_empty()
					else out.at + Vector3(ROUND_IT_M, 0, 0).rotated(Vector3.UP, TAU * turn))
				beside += 1
			out.orders[id] = {"at": place[0], "cover": place[1], "inside": goes_in, "runs": was.get("runs", true), "when": -INF}
		_fight(man, out.orders[id], now)
	load(ASSAULT).new()._lift_mortars(seat, {"flag": out}, men)


## Whether it's time to look for those who keep them from taking it.
func _is_held_up(out: Dictionary, now: float) -> bool:
	if not (out.what.contested() if out.flag else out.what.contested):
		out.held_up = INF
		return false
	if out.held_up == INF:
		out.held_up = now + HELD_UP_S
	if now < out.held_up:
		return false
	out.held_up = now + AGAIN_S
	out.turns += 1
	return true


## Where he last saw the enemy's men who are that near.
func _defenders(seat: Dictionary, at: Vector3) -> Array:
	var cmd: Variant = seat.cmd
	var known: Dictionary = cmd.brain.intel._rec.get(seat.team, {})
	var out := []
	for id: int in known:
		var foe: Variant = instance_from_id(id) if is_instance_id_valid(id) else null
		if foe != null and known[id].kind not in ["work", "hull"] and not foe.dead and not foe.downed \
				and cmd._now() - known[id].t <= load(ASSAULT).SEEN_S and _apart(known[id].pos, at) <= DEFENDS_M:
			out.append(known[id].pos)
	return out


func _beside(seat: Dictionary, out: Dictionary, man: Variant, spot: Vector3) -> Array:
	var place: Array = load(ASSAULT).near(seat, out.orders, man, spot, load(ASSAULT).COVER_M)
	return place if place[0] != Vector3.INF else [seat.cmd.war.force._free(spot), null]


func _fight(man: Variant, order: Dictionary, now: float) -> void:
	var off := _apart(man.body.global_position, order.at)
	if order.runs and off <= RUN_M:
		order.runs = false
		order.when = -INF
	var is_told: bool = order.when > -INF and _apart(man.order_at, order.at) < 1.0
	if load(ASSAULT).is_busy(man) or (is_told and (man.order_direct or off <= ROOM_M + 2.0 or now - order.when < LOST_S)):
		return
	order.when = now
	var cover: Variant = order.cover
	if cover != null and not (cover.is_valid() and cover.is_free(man.body)):
		cover = null
	var kinds: Dictionary = load(BRAIN).OrderKind
	man.take_order(order.at, cover, ROOM_M, true, kinds.MOVE if order.runs else kinds.ATTACK)
	if not order.runs:
		man.push_order()


func _why_beaten(seat: Dictionary, out: Dictionary, men: Array, now: float) -> String:
	if not _stands(out):
		return "it no longer stands"
	var theirs: int = load(ASSAULT).foes_known(seat, out.at)
	var odds := "%d men against %d" % [men.size(), theirs]
	if men.size() >= LOSING * theirs:
		out.losing = -1.0
	elif out.losing < 0.0:
		out.losing = now
	elif now - out.losing >= LOSING_S:
		return "outnumbered, " + odds
	if men.size() < BEATEN * out.strong and men.size() <= theirs:
		return "too many lost, " + odds
	return "it took too long, " + odds if now - out.since > STORM_S else ""


## False when they stay: at a flag.
func _is_taken(seat: Dictionary, out: Dictionary, men: Array, now: float) -> bool:
	seat.raid.taken += 1
	_say(seat, now, "raid: %s taken after %.0f s by %d men" % [out.name, now - out.since, men.size()])
	if out.flag:
		return _end(seat, out, "they stay there", now)
	# An ally's men may have been more in it. Then it's the ally's.
	if _owns(out.what, seat):
		_blow_up(seat, out, now)
	for target: Dictionary in _onward(seat, out.at, men.size(), now):
		var way := _way(seat, out.at, target.at)
		if not way.is_empty():
			_aim(seat, target, way, men, now)
			_say(seat, now, "raid: %d men go on to %s, %.0f m away" % [men.size(), out.name, target.far])
			return true
	return _turn_home(seat, out, men, "that was all", now)


## The game does the same for a general who moves his bases forward, and for a person. He needs a second base, and gets
## a part of the price back. If his own headquarters is gone, the enemy's is his now, and stays.
func _blow_up(seat: Dictionary, out: Dictionary, now: float) -> void:
	var net: Variant = seat.cmd.net
	if net.fob_count(seat.team) < 2 or net.is_main_fob(out.what):
		return
	var back: float = out.what.get_meta("paid", net.fob_cost()) * load(LAYER).DEMOLISH_BACK * out.what.integrity()
	net.on_fob_lost(out.what, true)
	net.credit(seat.team, back)
	_say(seat, now, "raid: they blow it up, %.0f supply back" % back)


## Where so many men can go from there, the nearest first.
func _onward(seat: Dictionary, from: Vector3, men: int, now: float) -> Array:
	var out := _targets(seat, now)
	if seat.cmd.net.points != null:
		for flag: Variant in seat.cmd.net.points.points:
			if flag.holder >= 0 and flag.holder != seat.team:
				out.append({"what": flag, "flag": true, "at": flag.at})
	for target: Dictionary in out:
		target.far = _apart(from, target.at)
	out = out.filter(func(target: Dictionary) -> bool:
		return target.far <= ONWARD_M and men >= ONWARD * _guards(seat, target.at))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.far < b.far)
	return out


# --- The end ---

## False if there is no way home: then the game's general has them again.
func _turn_home(seat: Dictionary, out: Dictionary, men: Array, why: String, now: float) -> bool:
	var home := _nearest_base(seat, _centre(men))
	var way := [] if home == Vector3.INF else _way(seat, _centre(men), home, 0.0)
	if way.is_empty():
		return _end(seat, out, why, now)
	_say(seat, now, "raid: they go back, %s" % why)
	out.merge({"phase": Phase.RETURNS, "way": way, "steps": {}, "there": -1.0, "since": now}, true)
	return true


## Always false.
func _end(seat: Dictionary, out: Dictionary, why: String, now: float) -> bool:
	var lost: int = out.ever.values().filter(func(man: Variant) -> bool:
		return not is_instance_valid(man) or not is_instance_valid(man.body) or man.body.dead or man.body.downed).size()
	seat.raid.lost += lost
	_say(seat, now, "raid: over after %.0f s, %s, %d of %d men lost" % [now - out.began, why, lost, out.men])
	_let_go(out)
	return false


func _hold(sq: Variant, at: Vector3, now: float) -> void:
	sq.set_meta(HELD, true)
	sq.set_meta(LED_AT, now)
	sq.cmd = load(SQUAD).Cmd.MOVE
	sq.cmd_at = at
	sq.objective = at


func _let_go(out: Dictionary) -> void:
	out.squads.map(_free)
	# The wounded, too: one in four gets up again, and would go there by himself.
	for man: Variant in out.ever.values():
		if is_instance_valid(man) and is_instance_valid(man.body) and not man.body.dead and man.has_order():
			man.clear_order()


func _free(sq: Variant) -> void:
	if is_instance_valid(sq):
		sq.remove_meta(HELD)
		sq.remove_meta(LED_AT)


# --- Small things ---

func _men(out: Dictionary) -> Array:
	return _all(out.squads.filter(func(sq: Variant) -> bool: return is_instance_valid(sq)))


## Without those who stay at a machine gun.
func _all(squads: Array) -> Array:
	return squads.reduce(func(men: Array, sq: Variant) -> Array: return men + sq.alive(), []).filter(
		func(man: Variant) -> bool: return not man.suspended and man.body.on_gun == null)


func _fighters(squads: Array) -> Array:
	var kinds: Dictionary = load(SOLDIER).Kind
	return _all(squads).filter(func(man: Variant) -> bool: return load(ASSAULT)._fights(kinds, man.body))


func _centre(men: Array) -> Vector3:
	return men.reduce(func(sum: Vector3, man: Variant) -> Vector3: return sum + man.body.global_position,
		Vector3.ZERO) / men.size()


func _owns(o: Variant, seat: Dictionary) -> bool:
	return is_instance_valid(o) and o.team == seat.team and (seat.force < 0 or load(BOTS).seat_of(o) == seat.force)


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])


func _apart(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
