extends RefCounted
## The enemy in FUBAR's headquarters. fubarfor_home.gd, beside this file, asks it before GAMBIT's own rule for the bases.
##
## GAMBIT sends a party round the edge of the map into the enemy's headquarters. In the lab's first match of 27 December 2026
## eleven of them sat in FUBAR's from 13:00 on. GAMBIT's rule for that calls whoever can be there soon, and new men walk past
## on their way from the gate. So they came in twos and threes, and 55 of them fell within 63 m of it in seven minutes, while
## he had 24 men within 450 m. At 19:31 it was the enemy's, and with it his supply.
##
## So from MANY enemies on everybody near who is free, new squads too, waits outside until they are more than the enemy.
## Then they go in together, each to a place of his own. Once the enemy begins to take it they go at once: a man within 46 m
## stops that, and it takes 30 s. If it falls all the same, it is taken back the same way, from farther off and however long
## that takes: no other base brings in as much. In the lab's seventh match six men held it for 35 minutes, and he lost.

const MANY := 5
## From so few on the rest is left to GAMBIT's rule again.
const FEW := 2
const CALL_M := 700.0
## Whoever is so near comes in any case, new squads above all: they would walk into it one by one. From farther off only so
## many come that they are so many times the enemy together. In a player's match of 27 December 2026, 09:44, everybody within
## CALL_M was called against twelve. The middle of the map went from 16 men to 5, while 29 new ones came out beside it.
const NEAR_M := 350.0
const FAR_ODDS := 1.5
const WAIT_M := 100.0
## Whoever is so near is in it already.
const IN_M := 46.0
const ODDS := 1.3
## After so long as many as the enemy will do.
const PATIENCE_S := 90.0
## So long he goes by the most he has seen there, for they don't all show themselves.
const SEEN_S := 60.0
const OVER_S := 20.0
## When he knows of nobody there and one of his men is in it, it is over at once. That was so 15 times in eleven matches, and
## each time really nobody was within 100 m, nor came in the next 80 s. With one or two known and IN_IT of his men in it, it was
## right 13 times of 13. With three men it was wrong once, and that headquarters fell. In a player's second match of 27 December 2026 the last raider fell at 14:34. By the most he had seen there it was
## over at 15:37: until then 12 more men had walked in, and the middle of the map had 9 instead of 16.
const NOBODY_S := 2.0
const IN_IT := 4
## Once it has fallen: from so far they come, and so many of his men at most.
const LOST_M := 1200.0
const LOST_SHARE := 0.5
## Fewer never try it. In the lab's first nine matches three of 22 lost bases were taken back, each with three to six men at once.
const LEAST := 5
## Who is so near counts as there: a squad that has met the enemy stops before it is at its place.
const READY_M := 200.0
const OPEN := preload("res://scripts/logistics/gambit_open_flag.gd")
const OPEN_BASE := "res://scripts/logistics/gambit_open_base.gd"
const OWN_START := "res://scripts/logistics/gambit_own_start.gd"
const PLAY := "res://scripts/ai/assault_play.gd"

var on := true
## Whether squads can be taken out of GAMBIT's attacks: an update may change how.
var from_attacks := true
## Where it is, how many enemies there are, who waits (sqs) and who has gone in (went), and in the shape of GAMBIT's own books
## who has which place (men, left).
var book := {}
## How many there have been, and how many times they went in.
var sieges := 0
var waves := 0
## The number of his headquarters, also when somebody else has it now.
var main := 0


## Before GAMBIT's rule for the bases. `home` is fubarfor_home.gd.
func step(home: Variant, war: Variant, team: int, free: Array, now: float, plan: Variant) -> void:
	if not on:
		return
	if book.is_empty() and not _begins(home, war, team, now):
		return
	var f: Variant = instance_from_id(book.id) if is_instance_id_valid(book.id) else null
	if f == null or f.hp <= 0.0:
		_ends(home, war, now, "is gone")
		return
	# Then the lost one is a base like any other, and an enemy in the new one counts.
	if f.team != team and war.net.fobs.any(func(other: Variant) -> bool: return is_instance_valid(other) and other != f and other.team == team and other.built and other.hp > 0.0 and war.net.is_main_fob(other)):
		_ends(home, war, now, "is lost, and he has a new one,")
		home._falls(war, team, f.get_instance_id(), now)
		return
	var known: int = home._known_at(war, team, book.at, now)
	if known >= book.seen or now - book.seen_at >= SEEN_S:
		book.seen = known
		book.seen_at = now
	if book.seen > FEW:
		book.busy_at = now
	if not _is_enough(f, team, known):
		book.met_at = now
	if f.team == team:
		book.lost = INF
		if now - book.busy_at >= OVER_S or now - book.met_at >= NOBODY_S:
			_lets_go(home, war, team, book.at)
			_ends(home, war, now, "is free again")
			return
	elif book.lost == INF:
		book.lost = now
		home.words.append("his headquarters has fallen, he knows of %d there: men from %.0f m off come, too" % [book.seen, LOST_M])
	_calls(home, war, team, free, f)
	_goes(home, war, team, f, now)
	home._calls_hull(war, team, plan, f, now, f.team != team)


## GAMBIT's book of bases has only his own, not an ally's.
func _begins(home: Variant, war: Variant, team: int, now: float) -> bool:
	for f: Variant in war.net.fobs:
		if is_instance_valid(f) and f.team == team and f.built and f.hp > 0.0 and war.net.is_main_fob(f) and home.homes.has(f.get_instance_id()):
			main = f.get_instance_id()
			var known: int = home._known_at(war, team, f.global_position, now)
			if known >= MANY:
				_opens(f, known, now)
				home.words.append("%d enemies in his headquarters at (%.0f, %.0f): everybody near gathers outside, then goes in together" % [
					known, f.global_position.x, f.global_position.z])
			return known >= MANY
	# It may fall to a few, or to more than he knew of.
	var lost: Variant = instance_from_id(main) if is_instance_id_valid(main) else null
	if lost == null or lost.hp <= 0.0 or lost.team < 0 or lost.team == team:
		return false
	_opens(lost, home._known_at(war, team, lost.global_position, now), now)
	return true


## Whether those at that place would be called.
func reaches(at: Vector3) -> bool:
	return not book.is_empty() and OPEN._d(at, book.at) <= (LOST_M if book.lost != INF else CALL_M if book.short else NEAR_M)


func _opens(f: Variant, known: int, now: float) -> void:
	book = {"id": f.get_instance_id(), "at": f.global_position, "since": now, "busy_at": now, "met_at": now, "seen": known, "seen_at": now, "lost": INF,
		"wave_at": now, "waves": 0, "short": true, "sqs": [], "went": [], "busy": [], "to": {}, "men": {}, "left": []}
	sieges += 1


## Those too whom GAMBIT's own rule has called there already. The nearest first.
func _calls(home: Variant, war: Variant, team: int, free: Array, f: Variant) -> void:
	book.sqs = book.sqs.filter(func(id: int) -> bool: return home._squad(id) != null)
	book.went = book.went.filter(func(id: int) -> bool: return id in book.sqs)
	var able: Array = home._free_ones(war, team, war.cmd._my_squads(team))
	for id: int in load(OWN_START).squads(team):
		var squad: Variant = home._squad(id)
		if squad != null and not squad in able and squad.alive().all(home._can_go):
			able.append(squad)
	var is_lost: bool = book.lost != INF
	var men: int = book.sqs.reduce(func(sum: int, id: int) -> int: return sum + home._squad(id).alive().size(), 0)
	able.sort_custom(func(a: Variant, b: Variant) -> bool: return OPEN._d(a.centre(), book.at) < OPEN._d(b.centre(), book.at))
	# Whoever has a fight of his own comes last, but he comes: this is the headquarters.
	var busy := able.filter(func(squad: Variant) -> bool: return not squad.alive().is_empty() and load(home.GO_IN).has_a_fight(war.cmd, team, squad, book.at, book.seen))
	able = able.filter(func(squad: Variant) -> bool: return not squad in busy) + busy
	for squad: Variant in able:
		var id: int = squad.get_instance_id()
		book.short = men < ceili(book.seen * FAR_ODDS)
		if id in book.sqs or squad.alive().is_empty() or not reaches(squad.centre()):
			continue
		if is_lost and men >= war.cmd._men(team) * LOST_SHARE:
			break
		men += squad.alive().size()
		home._remembers(war, squad, book.at)
		home._holds(squad)
		book.sqs.append(id)
		if squad in busy:
			book.busy.append(id)
		if OPEN._d(squad.centre(), book.at) <= IN_M:
			book.went.append(id)
		var way: Vector3 = (squad.centre() - book.at) * Vector3(1, 0, 1)
		book.to[id] = war.force._free(book.at + way.normalized() * WAIT_M)
	if not is_lost:
		men = _spares(home, war, men)
	book.short = men < ceili(book.seen * FAR_ODDS)
	if is_lost and from_attacks and men < maxi(LEAST, ceili(book.seen * ODDS)):
		_from_attacks(home, war, team, f, men)
	for id: int in book.sqs:
		free.erase(home._squad(id))


## New men come out of the barracks beside it all the time. Whoever is still on the way from far off then turns back,
## first of all those who were called out of a fight of their own.
func _spares(home: Variant, war: Variant, men: int) -> int:
	var far: Array = book.sqs.filter(func(id: int) -> bool:
		return not id in book.went and OPEN._d(home._squad(id).centre(), book.at) > NEAR_M)
	far.sort_custom(func(a: int, b: int) -> bool:
		if (a in book.busy) != (b in book.busy):
			return a in book.busy
		return OPEN._d(home._squad(a).centre(), book.at) > OPEN._d(home._squad(b).centre(), book.at))
	for id: int in far:
		var fewer: int = men - home._squad(id).alive().size()
		if fewer < ceili(book.seen * FAR_ODDS):
			break
		men = fewer
		book.sqs.erase(id)
		book.to.erase(id)
		home._is_free(war, id)
	return men


## Whether those who are in it don't need anybody else.
static func _is_enough(f: Variant, team: int, known: int) -> bool:
	if f.team != team or _is_taken(f, team):
		return false
	return f.defenders > 0 and not f.contested if known == 0 else known <= FEW and f.defenders >= IN_IT


## GAMBIT's own rule would hold those it has called for another 40 s, the ones on the way too. The others it keeps while he
## knows of somebody near.
func _lets_go(home: Variant, war: Variant, team: int, at: Vector3) -> void:
	var rule := load(OWN_START)
	var his: Dictionary = rule._st.get(team, {})
	if his.get("why", "") == "":
		return
	for id: int in rule.squads(team):
		var squad: Variant = home._squad(id)
		if squad == null or home._men_near(squad, at) == 0:
			rule._drop(war.cmd, team, his, id, true)
	if rule.known(war.cmd, team, at).is_empty():
		rule._end(war.cmd, team, his, "nobody is there any more")


## GAMBIT's own rule for the headquarters takes squads out of his attacks, but only as long as it is his. Of 77 men 23 were
## in attacks when it fell in the lab's seventh match. So here they come as well, only as many as it takes, and those whom that
## rule would call.
func _from_attacks(home: Variant, war: Variant, team: int, f: Variant, men: int) -> void:
	var rule := load(OWN_START)
	var able: Array = war.cmd._my_squads(team).filter(func(squad: Variant) -> bool:
		return not squad.get_instance_id() in book.sqs and war.force.holds_section(squad) and OPEN._d(squad.centre(), book.at) <= LOST_M \
			and rule._may(war.cmd, team, squad, f, false) and squad.alive().all(home._can_go))
	able.sort_custom(func(a: Variant, b: Variant) -> bool: return OPEN._d(a.centre(), book.at) < OPEN._d(b.centre(), book.at))
	for squad: Variant in able:
		if men >= maxi(LEAST, ceili(book.seen * ODDS)) or men >= war.cmd._men(team) * LOST_SHARE:
			return
		var id: int = squad.get_instance_id()
		var way: Vector3 = (squad.centre() - book.at) * Vector3(1, 0, 1)
		war.force.drop_section(team, squad, "his headquarters is the enemy's")
		# An assault of its own that has begun would go on giving orders.
		if squad.assault != null and squad.assault.phase != load(PLAY).Phase.NONE:
			squad.assault._end(squad.alive(), "beaten")
		home.GUARD.unlist(war, team, squad)
		home._remembers(war, squad, book.at)
		home._holds(squad)
		book.sqs.append(id)
		book.to[id] = war.force._free(book.at + way.normalized() * WAIT_M)
		men += squad.alive().size()
		home.words.append("%d men leave an attack for his headquarters, %.0f m off" % [squad.alive().size(), way.length()])


func _goes(home: Variant, war: Variant, team: int, f: Variant, now: float) -> void:
	var inside := 0
	var ready := 0
	var next := []
	for id: int in book.sqs:
		var men: int = home._squad(id).alive().filter(func(man: Variant) -> bool:
			return man.body != null and OPEN._d(man.body.global_position, book.at) <= READY_M).size()
		if id in book.went:
			inside += men
		elif men > 0:
			ready += men
			next.append(id)
	var need: float = book.seen * (ODDS if now - book.wave_at < PATIENCE_S else 1.0)
	var is_taken: bool = f.team == team and _is_taken(f, team)
	if not next.is_empty() and (is_taken or inside + ready >= need):
		book.went.append_array(next)
		book.wave_at = now
		book.waves += 1
		waves += 1
		home.words.append("%d men in %d squads go into his headquarters together, he knows of %d there%s" % [ready, next.size(), book.seen,
			", for it is being taken" if is_taken else ""])
	if not book.went.is_empty() and book.left.is_empty():
		book.left = load(OPEN_BASE)._places(war.force, team, f)
	home._storms(war, team, book.went.map(home._squad), f, book, now)
	for id: int in book.sqs:
		if not id in book.went:
			home._walks_back(war, home._squad(id), book)


static func _is_taken(f: Variant, team: int) -> bool:
	return not f.contested and f.capture_team >= 0 and f.capture_team != team and f.capture_t > 0.0


func _ends(home: Variant, war: Variant, now: float, how: String) -> void:
	home.words.append("his headquarters %s after %.0f s, his men went in %d times" % [how, now - book.since, book.waves])
	load(OPEN_BASE)._clear(book)
	var ids: Array = book.sqs
	book = {}
	for id: int in ids:
		home._is_free(war, id)


func held() -> Array:
	return book.get("sqs", [])
