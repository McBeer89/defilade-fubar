extends "res://scripts/logistics/gambit_home.gd"
## Who stands in FUBAR's bases, and who comes when one is attacked: GAMBIT's own rule for that, and more on top.
## fubarfor_bases.gd, beside this file, puts it in the place of GAMBIT's for his seat, and says why.
##
## GAMBIT's rule runs first each time, and what it has decided stays. Its book `homes` is shared: for each base the squads
## that were called there (sqs) and the one that stands in it (watch). GAMBIT's other rules look into it for squads that
## are not to be sent elsewhere. So his own go into it as well.
##
## A base that has fallen is taken back. That takes one man on it for 30 s with no enemy within 46 m. GAMBIT sends only men
## who are near it already. So here his nearest free squads walk to WAIT_M from it, go in together once they are as many as
## the enemies he knows of there, and stay until it is his.
##
## Many of GAMBIT's rules look for squads before this one has its turn. In a simulated match they called a squad off 3 s after
## it had set out, and one out of a base. So whoever has a job here gets HELD, the game's own mark for squads that no general
## orders about, until the job is done: also those whom GAMBIT's rule itself has picked for a base. GAMBIT's rule for a base
## that is being taken doesn't see them then, so what it does is done here.

## One base more gets a squad for so many men he has.
const MEN_A_BASE := 15
## So far off a squad may be that is to help. GAMBIT calls one from 420 m at most.
const HELP_M := 700.0
## So far from a base that has fallen they gather. Farther off fewer fall while they wait, but from here they shoot those who
## stand round it before they go in, and that is what brings it back: in staged matches 4 of 5 from 100 m, 3 of 5 from 210 m.
const WAIT_M := 100.0
## A squad whose way leads this near past another base he has lost isn't sent: ten men ran into one like that, in two tries.
const PAST_M := 150.0
## So many men go back for each enemy he has seen there, and so many at least: the ones he knows of are seldom all. In the
## night of 27 December 2026 one to seven men went, in seven tries of the lab's matches and a player's. None was taken back.
const ODDS := 1.5
const LEAST := 5
## Against so few the nearest squad goes at once, and the others come after: sometimes the base is empty by then.
const FEW := 2
## Against more it takes an attack.
const MOST_THERE := 8
## So many of his men may be out for that, one in so many.
const ONE_IN := 4
## So long they wait near it for who is still on his way. Then as many as he has seen there will do.
const GATHER_S := 45.0
## So long he goes by the most he has seen there, for they don't all show themselves, and nobody of his is there to look.
## Unless a free squad of his is so near: then what he knows of now counts. In a player's match of 27 December, 01:08, a man of
## his stood in the empty base for 55 s before the order came.
const MOST_SEEN_S := 120.0
const LOOKS_M := 30.0
## They have this long, and a second more for every 2 m of their way.
const TRY_S := 120.0
## Between two tries, and before he goes back for one that he had just taken back.
const PAUSE_S := 180.0
const TRIES := 3
const NEAR_IT_M := 130.0
## A vehicle comes along when they are so near: it has other things to do until then.
const HULL_WITH_M := 250.0
## While the enemy is taking a base they go in to him, unless he is more than so many times as many, and for so long after.
const IN_ODDS := 3
const AFTER_S := 9.0
const HELD := &"stage_hold"
## So many men are a guard, if there is such a squad. A man gives himself up when he is badly hurt or out of ammunition and has
## at most one other beside him, and whoever has done so counts for nobody. In ten matches of 27 December 2026 that happened in
## 12 of the 28 bases that fell, and of his 86 guards 34 were one man.
const WHOLE := 3
## So near a base is at the flag for which his men gather: against more than a few there, their attack is the help.
const AT_FLAG_M := 120.0
## Whoever was called from farther off goes back there afterwards.
const BACK_M := 150.0
## At a base that is his with nobody known within so far, and a man of his in it, nobody else needs to arrive. In eleven
## matches that was right 59 times of 63, and none of those bases was taken in the minute after.
const QUIET_M := 120.0
## Squads with a job of their own that not all of GAMBIT's lists show.
const MARKS := [&"gambit_ambush", &"recon", &"wreck_crew", &"gambit_visit", HELD]
## With an order as a squad they stop again and again on the way, also when nobody is near. So each man runs by himself, to
## places so far from each other, until he is so near.
const APART_M := 3.0
const RUN_TO_M := 12.0
const BRAIN := "res://scripts/ai/soldier_brain.gd"
const OPEN_BASE := "res://scripts/logistics/gambit_open_base.gd"
const LAST_MEN := "res://scripts/logistics/gambit_last_men.gd"
## Whoever goes back to a base that the enemy stands in goes as in any attack.
const GO_IN := "user://mods/fubar/fubarfor_go_in.gd"
## Those who go in as squads go on so for this long after he knows of nobody there. GAMBIT's rule brings them onto the base.
const LULL_S := 10.0
## Beside this file: the vehicles that come.
const HULLS := "user://mods/fubar/fubarfor_hulls.gd"
## And the enemy in his headquarters.
const SIEGE := "user://mods/fubar/fubarfor_siege.gd"
## And the guard of the bases in front.
const FRONT := "user://mods/fubar/fubarfor_front.gd"
const COMMANDER := "res://scripts/logistics/rts_commander.gd"
## The log says at most once in this time that a base gets a squad.
const SAYS_S := 60.0

## The squad that stands in a base because of this script, by the numbers of both.
var posts := {}
## The squads that this script has called to help, by their base.
var helpers := {}
## The squads with the mark.
var marked := {}
## The bases for which GAMBIT's rule has just been asked who is to help.
var asked := {}
## The bases that the enemy is taking: who of his has which place in it, which places are left, and when that was last so.
var storms := {}
## Since when a base has enough others.
var relieved := {}
## The bases with an enemy at them: since when, where, how many he knew of at most, and who was called.
var alarms := {}
## When the log last named a base.
var named := {}
## What the log is to say.
var words: Array[String] = []
## Whether GAMBIT's rule for the last enemies round a base is there.
var last_men := true
## Off if an update has changed GAMBIT's rule for attacks. Then each man runs into a lost base by an order of his own.
var goes_in_as_squads := false
## The bases that have nobody, and for which nobody is free.
var bare := 0
## The bases that were taken from him: where, since when, by how many, and who goes back there.
var fallen := {}
## When he took one back.
var retaken := {}
## How many of them are left to an attack.
var too_many := 0
## Those who are called to a base: where they were, and what they had to do.
var came := {}
## What fubarfor_first_attack.gd remembers of the attack on the middle flag.
var attack := {}
## The new squads that wait for his transport helicopter, as fubarfor_lift.gd remembers them.
var waiting := []
var hulls: Object = load(HULLS).new()
var siege: Object = load(SIEGE).new()
var front: Object = load(FRONT).new()


func keep(war: Variant, team: int, free: Array, plan: Variant) -> int:
	var now: float = war.cmd._now()
	var were := homes.keys()
	asked.clear()
	siege.step(self, war, team, free, now, plan)
	front.step(self, war, team, free, now)
	var n: int = super(war, team, free, plan)
	for id: int in helpers.keys():
		if not asked.has(id):
			helpers.erase(id)
	for id: int in were:
		if not homes.has(id):
			_falls(war, team, id, now)
	_note_ends(now)
	n += _take_back(war, team, free, now, plan)
	_clears(war, team, now)
	hulls.clears(war, team, plan, now)
	return n


## Whoever has no job here any more is free, and a base that is safe again needs nobody at a certain place.
func _clears(war: Variant, team: int, now: float) -> void:
	var busy := held()
	for id: int in marked.keys():
		if not id in busy:
			_is_free(war, id)
	for id: int in storms.keys():
		var f: Variant = instance_from_id(id) if is_instance_id_valid(id) else null
		if f == null or f.team != team or now - storms[id].last > AFTER_S:
			load(OPEN_BASE)._clear(storms[id])
			storms.erase(id)


## So that no other rule of GAMBIT's takes it. The mark goes out at a pause: a save has nothing of it. A man who still has an
## order of his own from before would stay where that says.
func _holds(squad: Variant) -> void:
	squad.set_meta(HELD, true)
	marked[squad.get_instance_id()] = true
	_without_orders(squad)


## Also a man who is down: a medic may get him up again.
static func _without_orders(squad: Variant) -> void:
	for man: Variant in squad.members:
		if is_instance_valid(man) and not man.body.dead and man.has_order():
			man.clear_order(true)


## Whoever has an enemy in sight fights from where he is.
func _runs(squad: Variant, to: Vector3) -> void:
	var men: Array = squad.alive()
	var fights: bool = squad.in_contact()
	for i: int in men.size():
		var man: Variant = men[i]
		var at := to + Vector3(APART_M * (i % 3 - 1), 0, APART_M * (i / 3))
		if not fights and _can_go(man) and OPEN._d(man.body.global_position, at) > RUN_TO_M:
			if not man.has_order() or OPEN._d(man.order_at, at) > 1.0:
				man.take_order(at, null, APART_M, true, load(BRAIN).OrderKind.MOVE)
		elif man.has_order() and OPEN._d(man.order_at, at) <= 1.0:
			man.clear_order(true)


func _is_free(war: Variant, id: int) -> void:
	marked.erase(id)
	var was: Dictionary = came.get(id, {})
	came.erase(id)
	var squad: Variant = _even_down(id)
	if squad != null:
		squad.remove_meta(HELD)
		_without_orders(squad)
		_let(war, squad)
		if not was.is_empty() and not squad.alive().is_empty():
			_goes_back(war, squad, was)


## Before it gets its mark: where it is called from, and what GAMBIT has it do there.
func _remembers(war: Variant, squad: Variant, to: Vector3) -> void:
	var job: Dictionary = war.cmd._plan.get(squad.get_instance_id(), {})
	came[squad.get_instance_id()] = {"from": squad.centre(), "task": job.get("task", -1), "at": job.get("at", Vector3.INF), "to": to}


## Without a job a squad stands where it is let go until GAMBIT has one for it. In a player's second match of 27 December 2026
## some stood in the headquarters for 40 s and longer. So it gets back the job it had, or it goes back to where it was.
## Whoever was near anyway is left to GAMBIT.
func _goes_back(war: Variant, squad: Variant, was: Dictionary) -> void:
	var tasks: Dictionary = load(COMMANDER).Task
	if was.task in [tasks.CAPTURE, tasks.GARRISON, tasks.SCREEN, tasks.SCOUT] and OPEN._d(was.at, was.to) > BACK_M:
		war.cmd._assign(squad, {"at": was.at, "task": was.task, "score": 1.0, "ref": null})
	elif OPEN._d(was.from, was.to) > BACK_M:
		war.cmd._assign(squad, {"at": was.from, "task": tasks.SCREEN, "score": 1.0, "ref": null})


## GAMBIT's _squad knows none that has everybody down. But a medic may get them up again.
static func _even_down(id: int) -> Variant:
	return instance_from_id(id) if is_instance_id_valid(id) else null


func held() -> Array:
	var out: Array = posts.values()
	for ids: Array in helpers.values():
		out.append_array(ids)
	for book: Dictionary in fallen.values():
		out.append_array(book.sqs)
	return out + siege.held() + front.held()


## Puts the marks on, or takes them off with the orders of the men: after a load nobody would clear those.
func marks(on_them: bool) -> void:
	for book: Dictionary in fallen.values():
		if not on_them:
			book.go_in.rests()
	for id: int in held():
		var squad: Variant = _even_down(id)
		if squad != null and on_them:
			squad.set_meta(HELD, true)
		elif squad != null:
			squad.remove_meta(HELD)
			_without_orders(squad)


func _falls(war: Variant, team: int, id: int, now: float) -> void:
	var f: Variant = instance_from_id(id) if is_instance_id_valid(id) else null
	if f == null or f.hp <= 0.0 or f.team < 0 or f.team == team or id == siege.book.get("id", 0):
		return
	var seen: int = alarms[id].theirs if alarms.has(id) else 0
	fallen[id] = {"at": f.global_position, "since": now, "seen": maxi(seen, _known_at(war, team, f.global_position, now)), "seen_at": now,
		"sqs": [], "tries": 0, "called": 0, "until": INF, "rest": retaken.get(id, -INF) + PAUSE_S, "goes": false, "near": INF, "to": {}, "men": {}, "left": [], "go_in": load(GO_IN).new(), "none_at": INF}


## GAMBIT's own count, by which he decides whether to go in.
static func _known_at(war: Variant, team: int, at: Vector3, now: float) -> int:
	return ceili(load(OPEN_BASE).theirs(war.cmd, team, at, war.cmd._pic(team), now))


func _take_back(war: Variant, team: int, free: Array, now: float, plan: Variant) -> int:
	too_many = 0
	for id: int in fallen.keys():
		var book: Dictionary = fallen[id]
		var f: Variant = instance_from_id(id) if is_instance_id_valid(id) else null
		if f == null or f.hp <= 0.0 or f.team == team:
			_is_over(war, id, f, now)
			continue
		book.sqs = book.sqs.filter(func(one: int) -> bool: return _squad(one) != null)
		var known: int = _known_at(war, team, book.at, now)
		var looks := _looks(free + book.sqs.map(_squad), book.at)
		if known >= book.seen or now - book.seen_at >= MOST_SEEN_S or looks:
			book.seen = known
			book.seen_at = now
		var theirs: int = book.seen
		var need: int = 1 if theirs == 0 and looks else maxi(LEAST, ceili(theirs * ODDS))
		# Whoever is in it stays, whatever comes.
		var are_in: bool = book.sqs.any(func(one: int) -> bool: return _is_on(_squad(one), f)) or _is_out(book)
		if book.goes and book.sqs.is_empty():
			_tried(war, book, now, "those who went have fallen")
		elif book.goes and not are_in and theirs > MOST_THERE:
			_tried(war, book, now, "he knows of %d there now, that is for an attack" % theirs)
		elif not are_in and now >= book.until:
			_tried(war, book, now, "it took too long")
		if theirs > MOST_THERE:
			too_many += 1
		elif now >= book.rest and book.tries < TRIES:
			_send_back(war, team, free, book, theirs, need, now)
		if book.sqs.any(func(one: int) -> bool: return OPEN._d(_squad(one).centre(), book.at) <= HULL_WITH_M):
			_calls_hull(war, team, plan, f, now, true)
		var men := 0
		var all := 0
		for one: int in book.sqs:
			men += _men_near(_squad(one), book.at)
			all += _squad(one).alive().size()
		book.near = minf(book.near, now) if men > 0 else INF
		var go: bool = are_in or men >= need \
			or men >= theirs and (men == all or now - book.near >= GATHER_S)
		var going: Array = book.sqs.filter(func(one: int) -> bool: return go and _men_near(_squad(one), book.at) > 0).map(_squad)
		for one: int in book.sqs:
			if not _squad(one) in going:
				_walks_back(war, _squad(one), book)
		book.none_at = INF if theirs > 0 else minf(book.none_at, now)
		if goes_in_as_squads and not going.is_empty() and (now - book.none_at < LULL_S if book.go_in.is_led() else theirs > 0 and not are_in):
			var more: int = load(GO_IN).dug_in(war.cmd, team, book.at) * (load(GO_IN).DUG_IN_COUNTS - 1)
			var waited: float = book.go_in.waited
			book.go_in.step(war.cmd, team, going, load(GO_IN).at_base(f), theirs + more, now)
			book.until += book.go_in.waited - waited
			continue
		book.go_in.ends()
		_storms(war, team, going, f, book, now)
	return on_way()


## Whether men of his see for themselves who is in it.
static func _looks(free: Array, at: Vector3) -> bool:
	return free.any(func(squad: Variant) -> bool: return not squad.alive().is_empty() and OPEN._d(squad.centre(), at) <= LOOKS_M)


func _send_back(war: Variant, team: int, free: Array, book: Dictionary, theirs: int, need: int, now: float) -> void:
	var men: int = book.sqs.reduce(func(sum: int, one: int) -> int: return sum + _squad(one).alive().size(), 0)
	if men >= need or book.called >= need * 2 or _men_out() + need - men > _most(war, team):
		return
	var at: Vector3 = book.at
	var able := (_free_ones(war, team, free) + _gathering(at, theirs)).filter(func(squad: Variant) -> bool:
		return _way_is_clear(squad.centre(), at) and not load(GO_IN).has_a_fight(war.cmd, team, squad, at, theirs))
	var go: Array = []
	while men < need:
		var next: Variant = _pick(war, team, able, at, HELP_M)
		if next == null:
			break
		able.erase(next)
		go.append(next)
		men += next.alive().size()
	# Against more than a few all of them or none. Later whoever there is, for the ones who have fallen.
	if men < need and theirs > FEW and not book.goes:
		return
	for squad: Variant in go:
		var way: Vector3 = (squad.centre() - at) * Vector3(1, 0, 1)
		var until: float = now + TRY_S + way.length() / 2.0
		book.until = maxf(book.until, until) if book.goes else until
		book.goes = true
		book.called += squad.alive().size()
		book.sqs.append(squad.get_instance_id())
		var from := _leaves_attack(squad)
		_holds(squad)
		book.to[squad.get_instance_id()] = war.force._free(at + way.limit_length(WAIT_M))
		free.erase(squad)
		GUARD.unlist(war, team, squad)
		words.append("a base of his at (%.0f, %.0f) was taken, he knows of %d there: %d men go to take it back, from %.0f m%s" % [
			at.x, at.z, theirs, squad.alive().size(), way.length(), from])


## Of the other bases he has lost. One where they stand already doesn't count, nor one beside the base they go to.
func _way_is_clear(from: Vector3, to: Vector3) -> bool:
	return not fallen.values().any(func(other: Dictionary) -> bool:
		var by := Geometry2D.get_closest_point_to_segment(Vector2(other.at.x, other.at.z), Vector2(from.x, from.z), Vector2(to.x, to.z))
		var off := Vector2(other.at.x, other.at.z).distance_to(by)
		return off < PAST_M and off < minf(OPEN._d(other.at, from), OPEN._d(other.at, to)) - 1.0)


static func _most(war: Variant, team: int) -> int:
	return maxi(LEAST, war.cmd._men(team) / ONE_IN)


func _men_out() -> int:
	return fallen.values().reduce(func(sum: int, book: Dictionary) -> int:
		return sum + book.sqs.reduce(func(men: int, one: int) -> int: return men + (_squad(one).alive().size() if _squad(one) != null else 0), 0), 0)


static func _men_near(squad: Variant, at: Vector3) -> int:
	return squad.alive().filter(func(man: Variant) -> bool: return man.body != null and OPEN._d(man.body.global_position, at) <= NEAR_IT_M).size()


## Whether one of them is where a base is taken.
static func _is_on(squad: Variant, f: Variant) -> bool:
	return squad.alive().any(func(man: Variant) -> bool: return man.body != null and f.in_capture_zone(man.body.global_position))


## To where they wait.
func _walks_back(war: Variant, squad: Variant, book: Dictionary) -> void:
	var place: Vector3 = book.to[squad.get_instance_id()]
	if OPEN._d(squad.centre(), place) <= WALK_IN:
		ASSAULT._halt(squad)
	else:
		ASSAULT._walk(squad, WALK_IN)
	_guards(war.cmd, squad, place)
	_runs(squad, place)


## Tells the commander that they guard this place. Only once: each time he hears it, they set out anew.
static func _guards(cmd: Variant, squad: Variant, place: Vector3) -> void:
	var job := {"task": load(COMMANDER).Task.GARRISON, "at": place, "score": 2.5, "ref": null}
	var last: Dictionary = cmd._plan.get(squad.get_instance_id(), {})
	var knows: bool = last.has("at") and last.get("task") == job.task and OPEN._d(last.at, place) <= 1.0
	if not knows:
		cmd._assign(squad, job)


## An enemy within 46 m of the base stops the clock, and most of them stand round it, not in it. GAMBIT sends a squad out to
## them, and so it is here. In a staged match four men sat in the base for a minute with four enemies round it, and fell.
func _storms(war: Variant, team: int, squads: Array, f: Variant, book: Dictionary, now: float) -> void:
	if book.left.is_empty() and book.men.is_empty():
		book.left = load(OPEN_BASE)._places(war.force, team, f)
	var out: Variant = null
	if last_men and f.team != team:
		var rows := squads.map(func(squad: Variant) -> Array: return [squad, load(OPEN_BASE)._on_foot(squad)])
		out = load(LAST_MEN).out(war.cmd, team, book, f, rows.filter(func(row: Array) -> bool: return not row[1].is_empty()), now)
	elif last_men and book.get("last", {}).get("sq", 0) != 0:
		# His again: whoever was out gets back the place he had in it.
		load(LAST_MEN)._back(book, book.last)
	for squad: Variant in squads:
		if not is_same(squad, out):
			_goes_into(war, squad, f, book)


static func _is_out(book: Dictionary) -> bool:
	return book.get("last", {}).get("sq", 0) in book.sqs


## The way GAMBIT sends men into a base: each has a place of his own on it, and stays.
func _goes_into(war: Variant, squad: Variant, f: Variant, book: Dictionary) -> void:
	var rule := load(OPEN_BASE)
	rule._order(war.cmd, squad, f)
	for man: Variant in rule._on_foot(squad):
		rule._send(book, f, man)


func _tried(war: Variant, book: Dictionary, now: float, how: String) -> void:
	words.append("the base he lost at (%.0f, %.0f) isn't taken back, try %d of %d: %s" % [book.at.x, book.at.z, book.tries + 1, TRIES, how])
	book.go_in.ends()
	load(OPEN_BASE)._clear(book)
	for one: int in book.sqs:
		_is_free(war, one)
	book.merge({"sqs": [], "to": {}, "men": {}, "left": [], "until": INF, "goes": false, "near": INF, "called": 0, "tries": book.tries + 1, "rest": now + PAUSE_S}, true)
	book.erase("last")


## The nearest of those who took it back stays in it.
func _is_over(war: Variant, id: int, f: Variant, now: float) -> void:
	var book: Dictionary = fallen[id]
	fallen.erase(id)
	retaken[id] = now
	words.append("the base he lost at (%.0f, %.0f) %s after %.0f s" % [book.at.x, book.at.z,
		"is gone" if f == null or f.hp <= 0.0 else "is his side's again", now - book.since])
	book.go_in.ends()
	load(OPEN_BASE)._clear(book)
	book.sqs.sort_custom(func(a: int, b: int) -> bool: return _off_from(a, book.at) < _off_from(b, book.at))
	for one: int in book.sqs:
		if homes.has(id) and homes[id].watch == 0 and not posts.has(id) and _squad(one) != null:
			posts[id] = one
			homes[id].watch = one
		else:
			_is_free(war, one)


func _off_from(id: int, at: Vector3) -> float:
	return OPEN.reach(_squad(id), at) if _squad(id) != null else INF


## How many squads are out to take a base back.
func on_way() -> int:
	return fallen.values().reduce(func(sum: int, book: Dictionary) -> int: return sum + book.sqs.size(), 0)


## Whoever GAMBIT's rule has called gets the mark as well. Then somebody from farther off, if it finds too few.
func _alarm(war: Variant, team: int, free: Array, f: Variant, foes: Array, now: float, plan: Variant) -> int:
	var id: int = f.get_instance_id()
	var his: Array = helpers.get(id, []).filter(func(one: int) -> bool: return _squad(one) != null)
	# They aren't on GAMBIT's list, and he lets go whom he doesn't find there.
	free.append_array(his.map(_squad))
	# GAMBIT's rule calls whom it finds in the list.
	var able := free
	if _is_the_attacks(f.global_position, _count_near(foes, f.global_position)):
		able = free.filter(func(squad: Variant) -> bool: return is_instance_valid(squad) and squad.get_instance_id() in homes[id].sqs)
	super(war, team, able, f, foes, now, plan)
	for one: int in homes[id].sqs:
		free.erase(_squad(one))
	asked[id] = true
	_once(homes[id])
	helpers[id] = []
	for one: int in his:
		free.erase(_squad(one))
	if _is_quiet(f, team, foes):
		_turn_back(war, f)
	for one: int in homes[id].sqs:
		if not one in his and _is_loose(war, team, _squad(one)):
			_remembers(war, _squad(one), f.global_position)
			_holds(_squad(one))
		if marked.has(one):
			helpers[id].append(one)
	for one: int in helpers[id]:
		_comes(war, team, _squad(one), f, now)
	_call_help(war, team, free, f, foes, now, plan)
	return homes[id].sqs.size()


func _is_quiet(f: Variant, team: int, foes: Array) -> bool:
	return f.defenders > 0 and not _is_taken(f, team) and not foes.any(func(spot: Vector3) -> bool: return OPEN._d(spot, f.global_position) <= QUIET_M)


## GAMBIT's rule holds all it has called until it has been quiet for 40 s. Whoever is in it by then may stay for so long.
func _turn_back(war: Variant, f: Variant) -> void:
	var sqs: Array = homes[f.get_instance_id()].sqs
	for id: int in sqs.duplicate():
		if _men_near(_squad(id), f.global_position) == 0:
			sqs.erase(id)
			_is_free(war, id)


## GAMBIT's rule finds a squad that it has called as the nearest free one again at its next look, and counts it twice: then
## the base has two squads on paper, and no second one comes. Here each counts once.
static func _once(book: Dictionary) -> void:
	var each := []
	for id: int in book.sqs:
		if not id in each:
			each.append(id)
	book.sqs = each


func _call_help(war: Variant, team: int, free: Array, f: Variant, foes: Array, now: float, plan: Variant) -> void:
	var at: Vector3 = f.global_position
	var id: int = f.get_instance_id()
	var theirs := _count_near(foes, at)
	var called: Array = homes[id].sqs
	var men := 0
	var inside_now := 0
	for one: int in called:
		men += _squad(one).alive().size()
		inside_now += inside(_squad(one), at)
	var need := needed(theirs, f.defenders - inside_now, _is_taken(f, team))
	if need == 0:
		return
	var alarm: Dictionary = alarms.get_or_add(id, {"since": now, "at": at, "theirs": 0, "who": {}, "had": f.defenders})
	alarm.last = now
	alarm.theirs = maxi(alarm.theirs, theirs)
	for one: int in called:
		alarm.who[one] = true
	_calls_hull(war, team, plan, f, now, false)
	if called.size() >= SQUADS or men >= need or _is_the_attacks(at, theirs):
		return
	var able := (_free_ones(war, team, free) + _gathering(at, theirs)).filter(func(one: Variant) -> bool: return not load(GO_IN).has_a_fight(war.cmd, team, one, at, theirs))
	var squad: Variant = _pick(war, team, able, at, HELP_M)
	if squad == null:
		return
	var from := _leaves_attack(squad)
	_remembers(war, squad, at)
	called.append(squad.get_instance_id())
	helpers[id].append(squad.get_instance_id())
	_holds(squad)
	alarm.who[squad.get_instance_id()] = true
	free.erase(squad)
	GUARD.unlist(war, team, squad)
	words.append("his base at (%.0f, %.0f) is attacked, he knows of %d there: %d men come to help, %.0f m off%s" % [
		at.x, at.z, theirs, squad.alive().size(), OPEN.reach(squad, at), from])
	_go_in(war, squad, f, true)
	_comes(war, team, squad, f, now)


static func _count_near(foes: Array, at: Vector3) -> int:
	return foes.filter(func(spot: Vector3) -> bool: return OPEN._d(spot, at) <= NEAR_R).size()


## Whether a base is left to the men who gather for the flag beside it: fubarfor_first_attack.gd sends them there, all together.
## Nobody else is called while they gather, for he would come alone, and new squads join them. In a player's match of 27 December
## 2026, 11:04, five gunners went from the barracks to his base in the middle, against six, while eleven men stood where they
## gathered. The five had fallen after 30 s. Once the others go in, the alarm sends whoever is free after them.
func _is_the_attacks(at: Vector3, theirs: int) -> bool:
	return attack.get("step", "") == "gathers" and not attack.squads.is_empty() and theirs > FEW and OPEN._d(attack.flag.at, at) <= AT_FLAG_M


func _calls_hull(war: Variant, team: int, plan: Variant, f: Variant, now: float, lost: bool) -> void:
	var word: String = hulls.calls(war, team, plan, f, now, lost)
	if word != "":
		words.append(word)


static func _is_taken(f: Variant, team: int) -> bool:
	return f.contested or (f.capture_team >= 0 and f.capture_team != team and f.capture_t > 0.0)


## Nobody from an attack or with a job of its own, nobody who was sent to a flag, as his first men are, nobody who digs or
## has a man at a gun, and nobody who guards another base or was called to one.
func _free_ones(war: Variant, team: int, free: Array) -> Array:
	var kept: Array = GUARD._digs(war, team)
	for one: Dictionary in homes.values():
		kept.append_array(one.sqs.map(_squad))
		kept.append(_squad(one.watch))
	return ungrouped(war, war._loose(free)).filter(func(squad: Variant) -> bool: return not squad in kept and _is_loose(war, team, squad))


## The squads that gather for the middle flag have the mark, so they are on no list of free ones. In a player's match of 27 December
## 2026, 09:44, two riflemen took his base in the middle of the map in two minutes. Sixteen of his men came out of the
## barracks 270 to 290 m from it in that time and went away from it, to where they gathered. The nearest comes, and only so
## many as the base needs. The others go on gathering, and so do all once the attack has gone in. New squads that wait for
## his helicopter have the mark too, and come the same way.
func _gathering(at: Vector3, theirs: int) -> Array:
	var all: Array = waiting.filter(func(one: Dictionary) -> bool: return one.held).map(func(one: Dictionary) -> Variant: return one.squad)
	if attack.get("step", "") in ["gathers", "goes back", "stays"] and not (theirs > FEW and OPEN._d(attack.flag.at, at) <= AT_FLAG_M):
		all.append_array(attack.squads)
	# One of them may be on the lookout by the flag, away from his squad.
	var away: Variant = attack.get("lookout", {}).get("man")
	return all.filter(func(squad: Variant) -> bool:
		return is_instance_valid(squad) and not squad.alive().is_empty() and squad.alive().all(_can_go) \
			and (away == null or not squad.alive().any(func(man: Variant) -> bool: return is_same(man, away))))


## Then the attack no longer leads it, or the helicopter no longer fetches it. It keeps the mark: from now on it is the base's.
func _leaves_attack(squad: Variant) -> String:
	for one: Dictionary in waiting:
		if one.held and is_same(one.squad, squad):
			one.merge({"held": false, "over": true}, true)
			return ". They were waiting for his helicopter"
	if not squad in attack.get("squads", []):
		return ""
	attack.squads.erase(squad)
	return ". They were gathering for flag %s" % attack.flag.letter


static func _is_loose(war: Variant, team: int, squad: Variant) -> bool:
	return not war.is_picket(team, squad) and not MARKS.any(squad.has_meta) and squad.alive().all(_can_go)


## At no gun, in no vehicle and at no building site.
static func _can_go(man: Variant) -> bool:
	return man.body != null and man.body.on_gun == null and man.body.carrier == null and not man.suspended and not man.build_ordered


## The gun knows who is on his way to it, and nobody else goes there meanwhile.
static func _goes_to_gun(man: Variant) -> bool:
	return is_instance_valid(man.gun_walk) and is_same(man.gun_walk.walker, man.body)


## GAMBIT has a squad stand in two of his bases at most, and only where the enemy is near. Here every other forward base
## gets one as well that has nobody. Whoever stands in one stays, so GAMBIT's rule is only asked about the others, and whom
## it picks stays too.
func _watch(war: Variant, team: int, free: Array, bases: Array, foes: Array, now: float) -> int:
	# Those in front have a guard of their own.
	bases = bases.filter(func(f: Variant) -> bool: return not front.has(f))
	var standing := {}
	for id: int in posts.keys():
		var squad: Variant = _squad(posts[id])
		if homes.has(id):
			homes[id].watch = 0
		if squad == null:
			posts.erase(id)
		elif not homes.has(id):
			_leaves(war, id)
		else:
			standing[id] = squad
			homes[id].empty = -1.0
	var others := bases.filter(func(f: Variant) -> bool: return not standing.has(f.get_instance_id()))
	var men: int = war.cmd._men(team)
	var most: int = men / MEN_A_BASE
	var may: bool = war.game._round_t >= FROM_S and men >= WATCH_MEN
	# GAMBIT's rule likes the smallest squad best. While there may be one more from below, it is only shown whole ones.
	var small := free.filter(func(squad: Variant) -> bool: return may and posts.size() < most and not _is_whole(squad) \
		and not others.any(func(f: Variant) -> bool: return homes[f.get_instance_id()].watch == squad.get_instance_id()))
	for squad: Variant in small:
		free.erase(squad)
	var n: int = super(war, team, free, others, foes, now)
	free.append_array(small)
	var empty := []
	for f: Variant in bases:
		var id: int = f.get_instance_id()
		var book: Dictionary = homes[id]
		if standing.has(id):
			if not may or _is_relieved(f, standing[id], now):
				_leaves(war, id)
			else:
				book.watch = posts[id]
				_go_in(war, standing[id], f, _is_taken(f, team))
				_comes(war, team, standing[id], f, now)
				n += 1
		elif book.watch != 0:
			if may and not war.net.is_main_fob(f) and posts.size() < most and _is_loose(war, team, _squad(book.watch)):
				_stays(war, team, _squad(book.watch), f, now)
		elif may and book.sqs.is_empty() and book.empty >= 0.0 and now - book.empty >= EMPTY_S \
				and not war.net.is_main_fob(f):
			empty.append(f)
	bare = 0
	var gate: Vector3 = war.cmd._gate_of(1 - team)
	empty.sort_custom(func(a: Variant, b: Variant) -> bool: return OPEN._d(a.global_position, gate) < OPEN._d(b.global_position, gate))
	for f: Variant in empty:
		var at: Vector3 = f.global_position
		var able := _free_ones(war, team, free).filter(func(one: Variant) -> bool: return not load(GO_IN).has_a_fight(war.cmd, team, one, at, 0.0)) if posts.size() < most else []
		var squad: Variant = _small(war, team, able.filter(_is_whole), at, LONE_R)
		if squad == null:
			squad = _small(war, team, able, at, LONE_R)
		if squad == null:
			bare += 1
			continue
		free.erase(squad)
		GUARD.unlist(war, team, squad)
		_go_in(war, squad, f, false)
		_stays(war, team, squad, f, now)
		n += 1
	return n


static func _is_whole(squad: Variant) -> bool:
	return is_instance_valid(squad) and squad.alive().size() >= WHOLE


func _stays(war: Variant, team: int, squad: Variant, f: Variant, now: float) -> void:
	var id: int = f.get_instance_id()
	posts[id] = squad.get_instance_id()
	homes[id].watch = posts[id]
	relieved.erase(id)
	_holds(squad)
	if now - named.get(id, -INF) >= SAYS_S:
		named[id] = now
		words.append("his base at (%.0f, %.0f) has nobody: %d men go to stay in it, %.0f m off" % [f.global_position.x, f.global_position.z,
			squad.alive().size(), OPEN.reach(squad, f.global_position)])
	_comes(war, team, squad, f, now)


## To where GAMBIT's rule has them stand. With an enemy near the base each has a place of his own inside its walls, before the
## enemy is there. In 32 real matches of 26 and 27 December 2026 whoever stood inside with nobody coming in fell at 0.1 a minute,
## whoever was outside at 1.2 to 2.5. With a man of the owner's inside he lost 1.8 men a raid for 3.5, and 5 of 35 bases. With all
## outside it was 5.2 for 4.2, and 25 of 92. While the enemy is taking the base they go in as well: whoever shoots at him from
## farther off than 46 m doesn't stop the clock.
func _comes(war: Variant, team: int, squad: Variant, f: Variant, now: float) -> void:
	var id: int = f.get_instance_id()
	var at: Vector3 = f.global_position
	var is_taken := _is_taken(f, team)
	# Beside a flag of the enemy's they are inside from the start: he forgets in 26 s whom nobody sees there.
	if is_taken or _is_threatened(war, team, f, now) or f.built and front.is_shot_at(war, team, at):
		if not storms.has(id):
			storms[id] = {"men": {}, "left": load(OPEN_BASE)._places(war.force, team, f)}
		storms[id].last = now
	if storms.has(id) and _men_near(squad, at) > 0:
		var his := 0
		for one: int in helpers.get(id, []) + front.posts.get(id, []) + [posts.get(id, 0)]:
			his += _men_near(_squad(one), at) if _squad(one) != null else 0
		if his * IN_ODDS >= _known_at(war, team, at, now):
			for man: Variant in load(OPEN_BASE)._on_foot(squad):
				# Whoever has a gun or a building site, or is on his way to a gun, goes on with it until the enemy is in the base.
				if not is_taken and (not _can_go(man) or _goes_to_gun(man)):
					continue
				load(OPEN_BASE)._send(storms[id], f, man)
				# GAMBIT tells only those who are outside. Whoever is inside without an order would follow his squad out again.
				if storms[id].men.has(man.get_instance_id()):
					load(OPEN_BASE)._tell(man, storms[id].men[man.get_instance_id()])
			return
	_runs(squad, war.force._free(war.cmd._plan.get(squad.get_instance_id(), {}).get("at", f.global_position)))


## Whether he knows of an enemy within 120 m, or a vehicle within 60 m. A base that isn't built has no walls yet.
static func _is_threatened(war: Variant, team: int, f: Variant, now: float) -> bool:
	return f.built and _known_at(war, team, f.global_position, now) > 0


## Whether others have been in it for as long as GAMBIT waits.
func _is_relieved(f: Variant, squad: Variant, now: float) -> bool:
	var id: int = f.get_instance_id()
	if f.defenders - inside(squad, f.global_position) < RELIEVED:
		relieved.erase(id)
		return false
	return now - relieved.get_or_add(id, now) >= RELIEVED_S


func _leaves(war: Variant, id: int) -> void:
	_is_free(war, posts[id])
	posts.erase(id)
	relieved.erase(id)


## GAMBIT's rule lets the squads go when it has been quiet for a while. A base that is lost is no longer in its book.
func _note_ends(now: float) -> void:
	for id: int in alarms.keys():
		var alarm: Dictionary = alarms[id]
		var is_his := homes.has(id)
		if is_his and (now - alarm.last <= CALM_S or not homes[id].sqs.is_empty()):
			continue
		alarms.erase(id)
		words.append("his base at (%.0f, %.0f) %s after %.0f s: %d of his were in it at first, %d squads called, he knew of up to %d there" % [
			alarm.at.x, alarm.at.z, "is held" if is_his else "is lost", now - alarm.since, alarm.had, alarm.who.size(), alarm.theirs])


## For the minute line: the squads of this script's that are to stay in a base, how many of them are in it, his forward bases
## without anybody, those that were taken from him, the squads on their way back to one, how many are left to an attack, and the vehicles
## that are sent to one.
func counts() -> Array:
	var there := posts.keys().filter(func(id: int) -> bool:
		return is_instance_id_valid(id) and _squad(posts[id]) != null and inside(_squad(posts[id]), instance_from_id(id).global_position) > 0)
	return [posts.size(), there.size(), bare, fallen.size(), on_way(), too_many, hulls.sent.size(), siege.sieges, siege.waves]
