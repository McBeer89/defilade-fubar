extends RefCounted
## At a quiet flag of FUBAR's two men stay, and the rest of the squad goes on the attack.
## fubarfor.gd, beside this file, runs it every second of the match, inside his own turn. What it
## remembers is in seat.relief.
##
## The game keeps a whole squad on every flag he holds, and his attacks get what is left. In one
## match none of his 18 attacks in eight minutes got a squad. Nearly all were for a flag with nobody
## or one man on it, while four or five of his men stood on each of two flags. The game can leave
## two men at a quiet flag, but not while the enemy holds one, and with DEM's switches never.
##
## So when an attack is short of a squad and no free one can come, this does the same at one flag. The
## two are already there, so the flag is never empty. It only does so when the men who leave are
## enough for that attack: a few men would only wait for a big one.
##
## Two men buy time, they don't hold. In the recordings, three or four enemies on foot wiped out 5 of
## 12 pairs, and none of 21 squads of four to six. So fubarfor_alarm.gd rings sooner at such a flag.
##
## To the game they are an ordinary guard. If this part ever stops, or after a saved match is loaded,
## they simply stay that.
##
## The middle flag is different: whoever took it first still had it ten minutes later in 11 of 12 cases,
## and on five flags it is worth a third of all tickets. So it never gives up its squad, and where only
## two men hold it, his nearest free squad of four or more takes over from them. When nobody is free,
## the squad on a quiet flag behind it goes and leaves one man there: whenever a side held the middle
## with two men or fewer between minutes 3 and 12, it had such a squad. One the enemy holds is for his
## attacks.
##
## While the flag is open, two men are on their way to take it (fubarfor_flags.gd), and the game leads
## only one squad to a flag. So the free squad follows them as a guard of the game's for a road, which
## leads just beside the flag. A squad that comes to two men who hold the flag already goes the same way.
## It takes over when the flag is his and it is nearly there, or when nobody is left there. In a match the
## two left as soon as a squad had set out from 525 m off, and the flag had nobody for minutes.
## The game would call in such a guard after 90 s without danger, so this says every second that there is
## some. If this part stops, or after a saved match is loaded, the squad comes home by itself.
##
## Until the flag is his, the squad stays with this part, also when the two have died and when the enemy takes the flag
## first. As the flag's guard it would be free again as soon as the game knows of about two enemies there: in six openings a
## squad of five or nine turned round like that, five times before two enemies. It goes in when there are enough men for
## each enemy he knows of. Otherwise it waits out of rifle range, and the next free squads come to it. When that takes
## too long, or two squads wouldn't be enough, the flag is his attacks' business.
##
## Any flag of his where nobody is left gets men again as soon as he has some. The game asks for them once
## every round, but after the attacks and the guards of his bases have had theirs. In one match a lone
## vehicle killed all seven men on a flag, and it had nobody for nine minutes, until it was lost: his whole
## squads were in one attack, which got every new one too, and then 24 men stood guard at his bases. So for
## a flag in front, a squad even comes back from an attack that can spare it.

const BOTS := "res://scripts/logistics/rts_seat.gd"
const FORCE := "res://scripts/logistics/rts_force.gd"
const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const OPS := "res://scripts/logistics/rts_ops.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"
const GENERAL := "res://scripts/logistics/exp_general.gd"
const ESTIMATOR := "res://scripts/logistics/rts_estimator.gd"
const HUNT := "user://mods/fubar/fubarfor_hunt.gd"

## This many stay.
const KEEP := 2
## A flag is quiet when he has known of no enemy within QUIET_R metres for QUIET_S. He knows of one
## as long as somebody has seen him in the last FRESH_S.
const QUIET_R := 200.0
const QUIET_S := 120.0
const FRESH_S := 15.0
## Whoever stays must already stand this near the flag, or man a gun this near.
const AT_FLAG := 15.0
const AT_GUN := 30.0
## The squad on the flag digs what is on order this near, so it stays until that is done.
const DIGS := 13.0
## With too few men there, leftovers from this far join them first.
const JOIN_R := 220.0
## The game lets an attack go with this share of the men it wants: a small one, and one of the whole
## army (rts_army_goes.gd). It decides in its next round, some 3 s later, which of the two a new attack
## is, and what it wants then. So a new attack is left alone for SETTLE_S.
const ENOUGH := 0.85
const ENOUGH_ARMY := 0.6
const SETTLE_S := 8.0
## A free squad that the attack hasn't taken after WAIT_S won't come. The game gives an attack without
## a squad up after some 20 s and plans the next one within GAP_S.
const WAIT_S := 15.0
const GAP_S := 30.0
## The pause after each time, and for how long the freed men are followed for the log.
const REST_S := 60.0
const FOLLOW_S := 300.0

## A squad for the middle flag has at least this many men. It doesn't set out when he knows of more
## enemies than TOO_MANY within THERE_M metres of the flag, and the next one goes after GUARD_REST_S.
const WHOLE := 4
const TOO_MANY := 3
const THERE_M := 130.0
const GUARD_REST_S := 60.0
## It takes over from two men only this near the flag. The game posts such a guard from 45 m on.
const AT_HAND := 60.0
## While the flag isn't his: so many men go in for each enemy whom somebody has seen within THERE_M of it in the last SEEN_S.
## The game's picture forgets a man after 26 s. In one match he knew of three enemies there, 5 s later of none, and 10 s after
## that they stood on the flag. In all of eight openings there were still enemies after three minutes.
## Those who are nearer than THERE_M already, or have gone in together, turn back only with fewer than EACH_BACK, and from AT_HAND on
## they don't. In the recordings 6 to 12 men took a flag from two to six enemies in 7 of 14 tries with two or more for each
## of them, and with fewer in 10 of 52. Where two men came within 40 m of the flag it fell in 15 of 22, otherwise in 2 of 44.
const EACH := 3
const EACH_BACK := 2
const SEEN_S := 180.0
## The others wait this far off, as fubarfor_mass.gd does, BESIDE_M apart. A squad within NEAR_M of the flag is there. Against
## more than MOST men can take on, two squads of nine, nobody waits.
const OUT_M := 210.0
const NEAR_M := 240.0
const BESIDE_M := 20.0
const MOST := 18
## A squad waits this long for another one to be free, and LEAD_S for all of them to be there. In eight openings nine new
## men had come out of his bases within 5 to 177 s, seven times within 100 s, and had 400 to 1,200 m to go. Each way,
## to the flag's surroundings and from there onto it, may take LEAD_S too.
const CALL_S := 120.0
const LEAD_S := 300.0
## Until then he takes a squad for it back from the game, unless it is within THERE_M metres of the flag it was sent to.
const OPENING_S := 180.0
## An ally's squad this near guards it already.
const PRESENT := 40.0
## No other flag gives up its guard for it in the first FRESHLY_S after it has become his. The squad that the game or
## fubarfor_posts.gd sends there decides that in its next round, some 3 s later.
const FRESHLY_S := 8.0

## A flag has nobody when no fighting man of his side is within BARE_M metres. A guard of one of his bases
## goes there only if BASE_MEN stay within BASE_M metres of that base. A vehicle counts for HULL_S after he
## last saw it. Men whom fubarfor_hold.gd has sent there for a moment don't count: they leave again when the enemy
## does.
const BARE_M := 46.0
## For a flag in front, a squad with a rocket man goes before one without that is up to this much nearer, in
## metres: one troop carrier killed seven men on a flag, none of whom had a rocket.
const ROCKET_M := 100.0
const BASE_M := 100.0
const BASE_MEN := 6
const HULL_S := 60.0
## When no whole squad is free, this many are enough for a flag in front if one has a rocket: he buys his
## rocket men in teams of three.
const TEAM := 3
## After ALONE_S with nobody there and nobody free, a squad leaves an attack for it, if two thirds of the
## men stay in that attack. Not more than one squad in CALL_REST_S.
const ALONE_S := 30.0
const CALL_REST_S := 60.0
## A squad counts as on its way to a flag while it comes NEARER_M nearer in STILL_S, whoever has sent it.
const NEARER_M := 10.0
const STILL_S := 30.0
## When it hasn't been on its way for so long, it begins anew: from where it is then, not from how near it once was.
const ANEW_S := 5.0
## fubarfor_assault.gd leads the squads with this mark.
const HELD := &"stage_hold"

## The squad that he has sent to guard a flag: [match, side, flag] -> its number. Two of him on a side don't
## both send one.
var _guards := {}


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("relief"):
		seat.relief = {"at": now, "quiet": {}, "free": {}, "short_at": -INF, "attack": -1, "planned": now, "rest": 0.0, "pairs": {},
			"freed": [], "times": 0, "men": 0, "went": 0, "lost": 0, "waiting": {}, "nobody": 0, "filled": 0,
			"middle": "", "sent": false, "guards": 0, "next_guard": 0.0, "ahead": {}, "middle_since": INF, "toward": {},
			"bare": {}, "bare_next": {}, "bare_sent": 0, "bare_lost": 0, "called": 0, "next_call": 0.0}
	var his: Dictionary = seat.relief
	his.at = now
	var flags := _flags(seat)
	_watch(seat, flags, now)
	_count_empty(seat)
	_follow(seat, now)
	his.middle = _guard_middle(seat, flags, now)
	_fill(seat, flags, now)
	var need := _need(seat, now)
	if need == 0 or now < his.rest:
		return true
	var best := _pick(seat, flags, need, now)
	if not best.is_empty():
		_relieve(seat, best, now)
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("relief", {})
	var out: Array[String] = []
	if his.get("nobody", 0) + his.get("filled", 0) > 0:
		out.append("attacks nobody was free for: %d (%d of them got men from a flag)" % [his.nobody + his.filled, his.filled])
	if his.get("times", 0) > 0:
		out.append("flags left to two men: %d (%d men freed, %d set off in an attack, %d of the flags lost)" % [
			his.times, his.men, his.went, his.lost])
	if his.get("middle", "") != "":
		out.append("middle flag: %s, %d squads sent" % [his.middle, his.guards])
	var bare: Array = his.get("bare", {}).values().map(func(one: Dictionary) -> String:
		return "%s for %s%s" % [one.letter, _clock(his.at - one.since), "" if one.how == "" else " (%s)" % one.how])
	if not bare.is_empty() or his.get("bare_sent", 0) + his.get("bare_lost", 0) > 0:
		out.append("flags with nobody there: %s, men sent %d times%s, %d lost like that" % [
			"none" if bare.is_empty() else ", ".join(bare), his.bare_sent,
			" (%d out of an attack)" % his.called if his.called > 0 else "", his.bare_lost])
	return ", ".join(out)


## The flags of his side.
func _flags(seat: Dictionary) -> Array:
	var points: Variant = seat.cmd.net.points
	return [] if points == null else points.points.filter(func(flag: Variant) -> bool: return flag.holder == seat.team)


## Since when each flag has been quiet, as far as he knows.
func _watch(seat: Dictionary, flags: Array, now: float) -> void:
	var picture: Variant = seat.cmd._pic(seat.team)
	var enemies := []
	for man: Dictionary in picture.contact_list():
		if man.age <= FRESH_S:
			enemies.append(man.pos)
	for hull: Dictionary in picture.hull_list():
		if picture._now() - hull.when <= FRESH_S:
			enemies.append(hull.at)
	var before: Dictionary = seat.relief.quiet
	seat.relief.quiet = {}
	for flag: Variant in flags:
		if not (flag.being_taken() and flag.sees(seat.team)) and _nearest(enemies, flag.at) > QUIET_R:
			seat.relief.quiet[flag.index] = before.get(flag.index, now)


## How many men his next attack is short of, or 0 when it needs nobody from a flag. The game gives
## a free squad to the first attack in the list. What the attacks lack comes from
## fubarfor_attacks.gd, which has looked in the same turn. But the game's general may have had a turn since then: an
## attack that has set off or ended needs nobody.
func _need(seat: Dictionary, now: float) -> int:
	var his: Dictionary = seat.relief
	var attacks: Dictionary = seat.get("attacks", {})
	if attacks.get("at", -INF) != now:
		return 0
	var free: Array = attacks.free
	for id: int in his.free.keys():
		if not free.has(id):
			his.free.erase(id)
	if attacks.short.is_empty():
		if now - his.short_at > GAP_S:
			his.free.clear()
		return 0
	his.short_at = now
	for id: int in free:
		his.free.get_or_add(id, now)
	var attack: Dictionary = attacks.short[0]
	var force: Variant = seat.cmd.war.force
	if attack.phase != load(FORCE).Phase.FORM or not force._groups.get(force._k(seat.team), []).any(
			func(g: Dictionary) -> bool: return is_same(g, attack)):
		return 0
	if his.attack != attack.id:
		his.attack = attack.id
		his.planned = now
	if now - his.planned < SETTLE_S or not attacks.presses or attack.plan == load(FORCE).Plan.PROBE \
			or his.free.values().any(func(since: float) -> bool: return now - since < WAIT_S):
		return 0
	var men := _men(attack.get("secs", []).filter(func(sq: Variant) -> bool: return is_instance_valid(sq)))
	var wants: int = attack.get("men_want", 0)
	var share := ENOUGH_ARMY if attack.get("push", "") == "main" else ENOUGH
	return 0 if men >= wants else maxi(ceili(share * wants) - men, 1)


# --- Which flag ---

## The flag nearest his headquarters that can spare its squad, one with a gun post before others.
## Never the middle one, nor the one nearest the enemy, and so never his last. Nor another in front: there the
## squad mans the gun posts.
func _pick(seat: Dictionary, flags: Array, need: int, now: float) -> Dictionary:
	var cmd: Variant = seat.cmd
	var front: Variant = _front(seat, flags)
	var home: Array = cmd.net.fobs.filter(func(base: Variant) -> bool:
		return _owns(seat, base) and cmd.net.is_main_fob(base))
	var best := {}
	for flag: Variant in flags:
		var guard: Variant = _guard(seat, flag.index)
		if front == null or flag == front or _in_front(seat, flag) or guard == null or _is_middle(flag, seat) \
				or now - seat.relief.quiet.get(flag.index, now) < QUIET_S \
				or not _can_go(seat, guard) or _digs(seat, flag.at):
			continue
		var stay := _who_stays(guard, flag.at)
		var join := _who_joins(seat, guard, flag.at)
		var go: int = guard.alive().size() + _men(join) - KEEP
		if stay.is_empty() or go < maxi(need, load(FORCE).SECTION_MIN_MEN):
			continue
		var way: float = 0.0 if home.is_empty() else _off(home[0].global_position, flag.at)
		var one := {"flag": flag, "guard": guard, "stay": stay, "join": join,
			"rank": [int(not _has_post(seat, flag.at)), way]}
		if best.is_empty() or one.rank < best.rank:
			best = one
	return best


## The flag of his side nearest to anything he knows of the enemy's: men, vehicles and bases, or
## else their flags. Without any of that he can't tell.
func _front(seat: Dictionary, flags: Array) -> Variant:
	var picture: Variant = seat.cmd._pic(seat.team)
	var theirs: Array = picture.contact_list().map(func(man: Dictionary) -> Vector3: return man.pos)
	theirs += picture.hull_list().map(func(hull: Dictionary) -> Vector3: return hull.at)
	theirs += picture.bases.values().map(func(base: Dictionary) -> Vector3: return base.at)
	if theirs.is_empty():
		for flag: Variant in seat.cmd.net.points.points:
			if flag.holder >= 0 and flag.holder != seat.team:
				theirs.append(flag.at)
	var front: Variant = null
	var nearest := INF
	for flag: Variant in flags:
		var off := _nearest(theirs, flag.at)
		if off < nearest:
			nearest = off
			front = flag
	return front


## His squad on that flag, or null.
func _guard(seat: Dictionary, index: int) -> Variant:
	var id: int = seat.cmd.war._pickets.get(seat.team, {}).get(index, 0)
	var guard: Variant = instance_from_id(id) if is_instance_id_valid(id) else null
	return guard if _owns(seat, guard) and not guard.alive().is_empty() else null


## Whether an attack would take the squad, by the game's own checks.
func _can_go(seat: Dictionary, sq: Variant) -> bool:
	var cmd: Variant = seat.cmd
	return not sq.player and not cmd.ops.holds_squad(sq) and not cmd.war.stuck_out(sq) \
		and sq.ammo_state() >= cmd.generals[seat.team].attack_ammo \
		and not (sq.in_contact() and cmd.war._held_by_contact(sq, sq.centre()))


func _digs(seat: Dictionary, at: Vector3) -> bool:
	var ground: Variant = seat.cmd.game.trench
	if ground == null:
		return false
	for cell: Variant in ground.works:
		if ground.works[cell].get("team", 0) == seat.team and _off(ground.centre_of(cell), at) <= DIGS:
			return true
	return false


func _has_post(seat: Dictionary, at: Vector3) -> bool:
	return seat.cmd.game.nests.any(func(gun: Variant) -> bool:
		return is_instance_valid(gun) and gun.team == seat.team and _off(gun.global_position, at) <= AT_FLAG)


# --- The change ---

## The two men nearest the flag, as the game picks them: not the leader, and nobody who is carried or
## busy with something else. If one of the squad mans a gun, he is one of the two and comes second: the
## first will lead them, and the game never sends a leader to a gun.
func _who_stays(guard: Variant, at: Vector3) -> Array:
	var gunners := []
	var others := []
	for man: Variant in guard.alive():
		if man.body == null:
			continue
		if man.body.on_gun != null:
			gunners.append(man)
		elif man != guard.leader and not man.suspended and not man.body.stowed():
			others.append(man)
	if gunners.size() > 1 or gunners.any(func(man: Variant) -> bool:
			return man == guard.leader or _off(man.body.global_position, at) > AT_GUN):
		return []
	others = others.filter(func(man: Variant) -> bool: return _off(man.body.global_position, at) <= AT_FLAG)
	others.sort_custom(func(a: Variant, b: Variant) -> bool:
		return _off(a.body.global_position, at) < _off(b.body.global_position, at))
	var stay: Array = others.slice(0, KEEP - gunners.size()) + gunners
	return stay if stay.size() == KEEP else []


## His squads of one or two that have to join before enough can leave, the nearest first.
func _who_joins(seat: Dictionary, guard: Variant, at: Vector3) -> Array:
	var lack: int = KEEP + load(FORCE).SECTION_MIN_MEN - guard.alive().size()
	var join := []
	if lack <= 0:
		return join
	var small: Array = seat.cmd._my_squads(seat.team).filter(func(sq: Variant) -> bool:
		return sq.alive().size() < load(FORCE).SECTION_MIN_MEN and _off(sq.centre(), at) <= JOIN_R and _is_spare(seat, sq))
	small.sort_custom(func(a: Variant, b: Variant) -> bool: return _off(a.centre(), at) < _off(b.centre(), at))
	for sq: Variant in small:
		if _men(join) < lack:
			join.append(sq)
	return join


## Riflemen and the like with nothing to do, or who may also be digging or having a look, left over from a larger squad
## or split off from one. A team bought with one or two men has its own work. So have the men whom
## fubarfor_flags.gd keeps back for his first buildings: the game doesn't know them as builders yet.
static func _is_spare(seat: Dictionary, sq: Variant, digs := false, looks := false, guards := false, engineers := false) -> bool:
	var cmd: Variant = seat.cmd
	var war: Variant = cmd.war
	var tasks: Dictionary = load(COMMANDER).Task
	var task: int = cmd._plan.get(sq.get_instance_id(), {}).get("task", tasks.SCREEN)
	var made: int = sq.get_meta(&"made_men", {}).size()
	if sq.player or sq.medical or sq.in_contact() or (made > 0 and made < load(FORCE).SECTION_MIN_MEN) \
			or [&"hq_guard", &"recon", &"wreck_crew", &"howitzer_crew"].any(func(what: StringName) -> bool: return sq.has_meta(what)) \
			or not (task == tasks.SCREEN or (digs and task == tasks.DIG) or (looks and task == tasks.SCOUT) \
				or (guards and task == tasks.GARRISON)) \
			or war.is_picket(seat.team, sq) or war.is_scout(seat.team, sq) or war.force.holds_section(sq) \
			or cmd.ops.holds_squad(sq) or (cmd.mounted != null and cmd.mounted.held(seat.team).has(sq)) \
			or sq == war._work_party.get(seat.team) or war._pad_crew.values().has(sq) \
			or sq == cmd._stakes.get(seat.team, {}).get("sq") or seat.get("flags", {}).get("crew", []).has(sq):
		return false
	return _is_infantry(sq, engineers)


## No crews, medics or builders among them, or with `engineers` no crews and medics.
static func _is_infantry(sq: Variant, engineers := false) -> bool:
	var kinds: Dictionary = load(SOLDIER).Kind
	var special := [kinds.MANPADS, kinds.MEDEVAC, kinds.PORTER, kinds.MORTAR, kinds.MORTAR_AMMO, kinds.DRONE,
		kinds.CREW, kinds.ATGM] + ([] if engineers else [kinds.ENGINEER])
	return sq.alive().all(func(man: Variant) -> bool: return man.body != null and man.body.cls.kind not in special)


## All in one turn, in the game's own order: the flag's guard is always somebody.
func _relieve(seat: Dictionary, best: Dictionary, now: float) -> void:
	var cmd: Variant = seat.cmd
	var his: Dictionary = seat.relief
	var flag: Variant = best.flag
	var joined := _men(best.join)
	for sq: Variant in best.join:
		for man: Variant in sq.alive():
			cmd.game.transfer_man(man, best.guard)
	var pair: Variant = cmd.war.party_of(seat.team, best.stay, flag.at, "two men stay on point %s, the rest attack" % flag.letter)
	cmd.war._pickets[seat.team][flag.index] = pair.get_instance_id()
	cmd._release_line(best.guard)
	var men: int = best.guard.alive().size()
	his.pairs[flag.index] = pair
	his.freed.append({"sq": best.guard, "at": now})
	his.times += 1
	his.men += men
	his.rest = now + REST_S
	print("[fubarfor] %d:%02d side %d: two men stay on flag %s, %d go to attack (%d joined them first)" % [
		int(now) / 60, int(now) % 60, seat.team, flag.letter, men, joined])


## For the log: attacks that ended without ever having had a squad, and those whose first squad was
## one freed here. A look at the enemy isn't counted: this never helps one.
func _count_empty(seat: Dictionary) -> void:
	var his: Dictionary = seat.relief
	var force: Variant = seat.cmd.war.force
	var kinds: Script = load(FORCE)
	var squads := {}
	for g: Dictionary in force._groups.get(force._k(seat.team), []):
		squads[g.id] = g.get("secs", [])
		if g.phase == kinds.Phase.FORM and g.plan != kinds.Plan.PROBE and not g.has("answer") and squads[g.id].is_empty():
			his.waiting[g.id] = true
	for id: int in his.waiting.keys():
		if not squads.has(id):
			his.nobody += 1
		elif squads[id].is_empty():
			continue
		elif his.freed.any(func(one: Dictionary) -> bool: return squads[id].has(one.sq)):
			his.filled += 1
		his.waiting.erase(id)


## For the log: whether the freed men set off, and whether the flag was lost before the game sent it
## another guard.
func _follow(seat: Dictionary, now: float) -> void:
	var his: Dictionary = seat.relief
	for one: Dictionary in his.freed.duplicate():
		var gone: bool = not is_instance_valid(one.sq) or one.sq.alive().is_empty() or now - one.at > FOLLOW_S
		if not gone and _set_off(seat, one.sq):
			his.went += one.sq.alive().size()
			gone = true
		if gone:
			his.freed.erase(one)
	for flag: Variant in [] if seat.cmd.net.points == null else seat.cmd.net.points.points:
		if not his.pairs.has(flag.index):
			continue
		var guard: Variant = _guard(seat, flag.index)
		if flag.holder != seat.team:
			his.lost += 1
			print("[fubarfor] %d:%02d side %d: lost flag %s, which two men had kept" % [int(now) / 60, int(now) % 60,
				seat.team, flag.letter])
			his.pairs.erase(flag.index)
		elif guard != null and not is_same(guard, his.pairs[flag.index]):
			his.pairs.erase(flag.index)


## The game itself counts a squad of the whole army's attack as out from the moment it joins.
func _set_off(seat: Dictionary, sq: Variant) -> bool:
	var force: Variant = seat.cmd.war.force
	return force._groups.get(force._k(seat.team), []).any(func(g: Dictionary) -> bool:
		return g.phase != load(FORCE).Phase.FORM and g.get("secs", []).has(sq))


# --- The middle flag ---

## A squad of his takes over there, and the two men are free again. Returns how it stands, for the log.
func _guard_middle(seat: Dictionary, held: Array, now: float) -> String:
	var cmd: Variant = seat.cmd
	var his: Dictionary = seat.relief
	var middle: Array = [] if cmd.net.points == null else cmd.net.points.points.filter(_is_middle.bind(seat))
	if middle.is_empty():
		return ""
	var flag: Variant = middle[0]
	if flag.holder != seat.team:
		his.middle_since = INF
	elif his.middle_since == INF:
		his.middle_since = now
		his.toward = {}
	var guard: Variant = _guard(seat, flag.index)
	var walking: bool = guard != null or seat.get("flags", {}).get("pairs", {}).has(flag.index) \
		or seat.get("flags", {}).get("open", {}).get("walks", {}).has(flag.index)
	his.sent = his.sent or walking
	var taken: bool = flag.holder >= 0 and flag.holder != seat.team
	var enemies := _enemies_near(seat, flag.at)
	var crowd := enemies > TOO_MANY
	if not his.ahead.is_empty():
		var led := _led(seat, flag, now)
		if not led.is_empty() and flag.holder != seat.team:
			var how := _lead(seat, flag, led, walking, now)
			if how != "":
				return how
			led = []
		var squad: Variant = null
		for one: Dictionary in led:
			if squad == null or _off(one.sq.centre(), flag.at) < _off(squad.centre(), flag.at):
				squad = one.sq
		var goes_on: bool = squad != null and (not crowd or _off(squad.centre(), flag.at) <= THERE_M
			or _men(_squads_of(led)) >= EACH_BACK * enemies)
		var two: bool = guard != null and guard.alive().size() <= KEEP
		if goes_on and two and _off(squad.centre(), flag.at) > AT_HAND:
			if his.ahead.has("wait"):
				_go_in(seat, flag, now)
			return "two men hold it, a squad comes"
		_end_way(seat)
		if goes_on and (guard == null or two):
			print("[fubarfor] %d:%02d side %d: the squad of %d takes over the middle flag %s, %.0f m off%s" % [int(now) / 60,
				int(now) % 60, seat.team, squad.alive().size(), flag.letter, _off(squad.centre(), flag.at),
				"" if two else ", with nobody there"])
			_enter(seat, flag, guard, squad)
			return "%d men" % squad.alive().size()
	if taken:
		return "the enemy has it"
	if guard != null and guard.alive().size() > KEEP:
		return "%d men" % guard.alive().size()
	if not his.sent and flag.holder != seat.team:
		return ""
	if _ally_guards(seat, flag):
		return "an ally guards it"
	if crowd or (flag.holder != seat.team and EACH * _seen_there(seat, flag.at, SEEN_S).men > MOST):
		return "too many enemies there"
	var first: bool = flag.holder != seat.team and walking
	var squad: Variant = null
	if now >= his.next_guard:
		squad = _whole_squad(seat, flag.at)
		if squad == null and first:
			squad = _back_from_game(seat, now)
		var freshly: bool = flag.holder == seat.team and now - his.middle_since < FRESHLY_S
		if squad == null and not first and not freshly:
			if _on_the_way(seat, flag).any(func(sq: Variant) -> bool: return _soldiers(sq) >= WHOLE):
				return "%s, a squad is on its way" % ("no guard" if guard == null else "two men")
			squad = _from_behind(seat, held, flag)
	if squad == null:
		return "two men are to take it" if first else "no guard, no squad free" if guard == null else "two men, no squad free"
	his.next_guard = now + GUARD_REST_S
	his.guards += 1
	_guards[_key(seat, flag)] = squad.get_instance_id()
	print("[fubarfor] %d:%02d side %d: a squad of %d goes to guard the middle flag %s, %.0f m off%s" % [int(now) / 60,
		int(now) % 60, seat.team, squad.alive().size(), flag.letter, _off(squad.centre(), flag.at),
		", behind the two men who take it" if first else "" if guard == null else ", and takes over from two men there"])
	if flag.holder != seat.team or (guard != null and _off(squad.centre(), flag.at) > AT_HAND):
		his.ahead = {"led": [_send(seat, squad, flag.at)]}
		return "two men are to take it, a squad follows" if first else "two men hold it, a squad comes" if guard != null \
			else "%d men go there" % squad.alive().size()
	_enter(seat, flag, guard, squad)
	return "%d men" % squad.alive().size()


## From now on the game leads this squad as the flag's guard.
func _enter(seat: Dictionary, flag: Variant, guard: Variant, squad: Variant) -> void:
	seat.cmd.war._pickets.get_or_add(seat.team, {})[flag.index] = squad.get_instance_id()
	if guard != null:
		seat.cmd._release_line(guard)


## The squads on their way to the middle flag, while it isn't his: they go in, or wait for more, or he gives it up, which
## returns "". Otherwise how it stands, for the log.
func _lead(seat: Dictionary, flag: Variant, led: Array, walking: bool, now: float) -> String:
	var ahead: Dictionary = seat.relief.ahead
	var squads := _squads_of(led)
	var near := squads.filter(func(sq: Variant) -> bool: return _off(sq.centre(), flag.at) <= NEAR_M)
	var men := _men(squads if near.is_empty() else near)
	var off := _nearest(squads.map(func(sq: Variant) -> Vector3: return sq.centre()), flag.at)
	# While they wait nobody may see the flag, so nobody there is forgotten.
	var seen := _seen_there(seat, flag.at, LEAD_S if ahead.has("wait") else SEEN_S)
	var enemies: int = seen.men
	var against := "against %d%s" % [enemies, ", last seen %d s ago" % seen.ago if enemies > 0 else ""]
	# Two of the enemy's were there first, say, with a squad behind them. In seven of eight simulated matches seven to nine
	# men went on like that, "against 0", and some five of them fell. Nearer than THERE_M they see for themselves.
	if enemies > 0:
		ahead.known = true
	elif flag.holder >= 0 and not walking and not ahead.has("known") and off > THERE_M:
		return _give_up(seat, flag, now, "the enemy has it, and nobody has seen who is there")
	if ahead.has("wait"):
		if enemies > 0 and (near.is_empty() or men < EACH * enemies):
			return _wait(seat, flag, led, men, enemies, against, now)
		_go_in(seat, flag, now)
		_say_middle(seat, now, "%d men go in at the middle flag %s, %s" % [men, flag.letter, against])
	elif off > AT_HAND and men < (EACH_BACK if off <= THERE_M or ahead.has("in") else EACH) * enemies:
		return _wait(seat, flag, led, men, enemies, against, now)
	# The game calls off a squad in contact that has lost half of its best strength, and this kind of operation with four
	# in ten left, wherever they are. In the simulator four men 3 m from the flag left it to the last enemy there.
	if men >= enemies:
		for one: Dictionary in led:
			if _off(one.sq.centre(), flag.at) <= AT_HAND:
				seat.cmd.ops._peak[one.sq.get_instance_id()] = one.sq.alive().size()
				one.op.peak = one.sq.alive().size()
	if walking and not ahead.has("goes"):
		return "two men are to take it, a squad follows"
	if not ahead.has("goes"):
		ahead.goes = now
		_say_middle(seat, now, "%d men go on to the middle flag %s without the two, %.0f m off, %s" % [men, flag.letter, off, against])
	if not near.is_empty() and not ahead.has("near"):
		ahead.near = true
		ahead.goes = now
	if now - ahead.goes > LEAD_S:
		return _give_up(seat, flag, now, "it isn't his after %d s" % LEAD_S)
	return "%d men go there, %s" % [men, against]


## Out of rifle range, on the side the first squad has come from, until there are enough.
func _wait(seat: Dictionary, flag: Variant, led: Array, men: int, enemies: int, against: String, now: float) -> String:
	var his: Dictionary = seat.relief
	var ahead: Dictionary = his.ahead
	var waited: float = now - ahead.get_or_add("waits", now)
	if EACH * enemies > MOST:
		return _give_up(seat, flag, now, "%d enemies there" % enemies)
	if waited > LEAD_S:
		return _give_up(seat, flag, now, "not enough men after %d s, %d against %d" % [LEAD_S, men, enemies])
	if not ahead.has("wait"):
		var way: Vector3 = led[0].sq.centre() - flag.at
		way.y = 0.0
		ahead.wait = way.normalized()
		for i in led.size():
			_end(seat, led[i].op)
			led[i].op = _send(seat, led[i].sq, _waits_at(seat, flag, i)).op
		_say_middle(seat, now, "%d men wait %.0f m from the middle flag %s, %s" % [men, OUT_M, flag.letter, against])
	if _men(_squads_of(led)) < EACH * enemies:
		var next: Variant = _whole_squad(seat, flag.at)
		if next != null:
			_say_middle(seat, now, "a squad of %d comes to those who wait at the middle flag %s, %.0f m off" % [next.alive().size(),
				flag.letter, _off(next.centre(), flag.at)])
			his.guards += 1
			ahead.led.append(_send(seat, next, _waits_at(seat, flag, ahead.led.size())))
		elif led.size() == 1 and waited > CALL_S:
			return _give_up(seat, flag, now, "nobody else free after %d s, %d against %d" % [waited, men, enemies])
	return "%d men wait for more, %s" % [men, against]


func _waits_at(seat: Dictionary, flag: Variant, i: int) -> Vector3:
	var way: Vector3 = seat.relief.ahead.wait
	return seat.cmd.war.force._free(flag.at + way * OUT_M + way.cross(Vector3.UP) * BESIDE_M * i)


## All of them, also those who are still on their way to the others.
func _go_in(seat: Dictionary, flag: Variant, now: float) -> void:
	var ahead: Dictionary = seat.relief.ahead
	for one: Dictionary in ahead.led:
		_end(seat, one.op)
		one.op = _send(seat, one.sq, flag.at).op
	ahead.erase("wait")
	ahead["in"] = true
	ahead.goes = now


func _give_up(seat: Dictionary, flag: Variant, now: float, why: String) -> String:
	_say_middle(seat, now, "gives up the middle flag %s for now: %s" % [flag.letter, why])
	seat.relief.next_guard = now + GUARD_REST_S
	return ""


func _say_middle(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %s side %d: %s" % [_clock(now), seat.team, what])


## A squad goes there in an operation of its own, so the game doesn't give it anything else to do: {"sq", "op"}.
func _send(seat: Dictionary, squad: Variant, at: Vector3) -> Dictionary:
	var cmd: Variant = seat.cmd
	# A saved match has this, so it is plain data.
	var op: Dictionary = cmd.ops._launch(seat.team, cmd.effective(seat.team), {"kind": load(OPS).Kind.ROAD_GUARD,
		"at": at, "watch": at, "squads": [squad], "why": "two men are alone at the middle flag",
		"note": "a section goes to two men at the middle flag"})
	# The game calls them all but those who dig: they would go on digging.
	for man: Variant in squad.alive():
		if man.has_order():
			man.clear_order()
	var key: int = cmd.ops._k(seat.team)
	cmd.ops._ops[key] = cmd.ops._ops.get(key, []) + [op]
	return {"sq": squad, "op": op}


## Those still on their way to the middle flag. Not when the game has ended that or only a few are left.
func _led(seat: Dictionary, flag: Variant, now: float) -> Array:
	var ops: Variant = seat.cmd.ops
	var out := []
	for one: Dictionary in seat.relief.ahead.led:
		if not is_instance_valid(one.sq) or one.sq.alive().size() <= KEEP \
				or not ops._ops.get(ops._k(seat.team), []).any(func(op: Dictionary) -> bool: return is_same(op, one.op)):
			_end(seat, one.op)
			_say_middle(seat, now, "a squad for the middle flag %s drops out, %s" % [flag.letter, "nobody is left"
				if not is_instance_valid(one.sq) or one.sq.alive().is_empty()
				else "%d men left, %.0f m off" % [one.sq.alive().size(), _off(one.sq.centre(), flag.at)]])
			continue
		one.op.hot_t = ops._now()
		# After four minutes the game posts them wherever they are.
		if one.op.phase == load(OPS).Phase.GO:
			one.op.since = ops._now()
		# Or they would stop for any enemy they know of, however far off. The mark lasts for 5 s, and the game doesn't
		# give it to a road guard.
		seat.cmd.war._far_mark(one.sq, one.op.at, _off(one.sq.centre(), one.op.at))
		out.append(one)
	seat.relief.ahead.led = out
	return out


func _squads_of(led: Array) -> Array:
	return led.map(func(one: Dictionary) -> Variant: return one.sq)


## All of them are free again.
func _end_way(seat: Dictionary) -> void:
	for one: Dictionary in seat.relief.ahead.get("led", []):
		_end(seat, one.op)
	seat.relief.ahead = {}


func _end(seat: Dictionary, op: Dictionary) -> void:
	var ops: Variant = seat.cmd.ops
	var key: int = ops._k(seat.team)
	var running: Array = ops._ops.get(key, [])
	if running.any(func(other: Dictionary) -> bool: return is_same(other, op)):
		ops._guard_unpost(ops._op_men(op))
		ops._ops[key] = running.filter(func(other: Dictionary) -> bool: return not is_same(other, op))


## The one flag nearest to halfway between the two sides, by the game's own count.
func _is_middle(flag: Variant, seat: Dictionary) -> bool:
	return load(GENERAL)._is_middle(seat.cmd.war, seat.team, flag)


## Whether somebody else on his side has a whole squad there, or he himself in another seat has sent one.
func _ally_guards(seat: Dictionary, flag: Variant) -> bool:
	var sent: int = _guards.get(_key(seat, flag), 0)
	return seat.cmd.game.squads.any(func(sq: Variant) -> bool:
		return is_instance_valid(sq) and sq.team == seat.team and not _owns(seat, sq) and sq.alive().size() >= WHOLE \
			and (sq.get_instance_id() == sent or _off(sq.centre(), flag.at) <= PRESENT))


func _enemies_near(seat: Dictionary, at: Vector3) -> int:
	return seat.cmd._pic(seat.team).contact_list().filter(func(man: Dictionary) -> bool:
		return _off(man.pos, at) <= THERE_M).size()


## The same for whoever goes to the middle flag: everybody seen in the last `lately` seconds, and a fighting vehicle for as
## many men as the game counts it. And how long ago somebody last saw one of the men. The game's longer memory holds a man
## for some four minutes, unless he has died or been seen elsewhere.
func _seen_there(seat: Dictionary, at: Vector3, lately: float) -> Dictionary:
	var cmd: Variant = seat.cmd
	var roles: Dictionary = load(ESTIMATOR).Role
	var known: Dictionary = cmd.brain.intel._rec.get(seat.team, {})
	var men := 0
	var ago := INF
	for id: int in known:
		var seen: Dictionary = known[id]
		# Vehicles, trenches and whole bases are in there too.
		if not seen.kind in ["man", "post"] or seen.role == roles.NONE or cmd._now() - seen.t > lately \
				or _off(seen.pos, at) > THERE_M or not is_instance_id_valid(id):
			continue
		var foe: Variant = instance_from_id(id)
		if not foe.dead and not foe.downed:
			men += 1
			ago = minf(ago, cmd._now() - seen.t)
	# He goes by whichever holds more. The longer memory takes them over from the picture, but not in the same second.
	var now_there := _enemies_near(seat, at)
	if now_there > men or ago == INF:
		ago = 0.0
	return {"men": maxi(men, now_there) + load(FORCE).HULL_MEN * _hulls_near(seat, at), "ago": ago}


func _whole_squad(seat: Dictionary, at: Vector3) -> Variant:
	var best: Variant = null
	for sq: Variant in seat.cmd.war._loose(seat.cmd._my_squads(seat.team)):
		if _soldiers(sq) >= WHOLE and (_is_spare(seat, sq, true) or _is_spare(seat, sq, false, false, false, true)) \
				and (best == null or _way(seat, sq, at, true) < _way(seat, best, at, true)):
			best = sq
	return best


func _soldiers(sq: Variant) -> int:
	var engineer: int = load(SOLDIER).Kind.ENGINEER
	return sq.alive().filter(func(man: Variant) -> bool: return man.body.cls.kind != engineer).size()


## His first squad comes out about a minute in, and is meant for the middle flag. When the game's own round comes first, it
## sends the nine to take some other flag. It doesn't count men on such a way, so it takes him for almost beaten and buys
## a squad at once, with the money for his second barracks. That happened in one of three matches against GAMBIT, where the
## nine then walked about for four minutes and reached no flag. Null when there is no such squad.
func _back_from_game(seat: Dictionary, now: float) -> Variant:
	var cmd: Variant = seat.cmd
	if now > OPENING_S:
		return null
	for flag: Variant in cmd.net.points.points:
		var squad: Variant = _guard(seat, flag.index)
		if flag.holder == seat.team or squad == null or _soldiers(squad) < WHOLE \
				or not _is_infantry(squad) or not _can_go(seat, squad) or _off(squad.centre(), flag.at) <= THERE_M:
			continue
		cmd.war._pickets[seat.team].erase(flag.index)
		cmd._release_line(squad)
		_say_middle(seat, now, "the game sent a squad of %d to flag %s, he takes it back" % [squad.alive().size(), flag.letter])
		return squad
	return null


## The squad on his nearest quiet flag, one in front only when there is no other, and never the one nearest the
## enemy. One of five or more leaves a man there. A squad of four goes whole, and the game sends that flag its
## next free one.
func _from_behind(seat: Dictionary, held: Array, middle: Variant) -> Variant:
	var cmd: Variant = seat.cmd
	var front: Variant = _front(seat, held)
	var from: Variant = null
	var best := []
	for flag: Variant in held:
		var guard: Variant = _guard(seat, flag.index)
		var rank := [int(_in_front(seat, flag)), _off(flag.at, middle.at)]
		if front == null or flag == front or guard == null or guard.alive().size() < WHOLE \
				or not seat.relief.quiet.has(flag.index) or not _can_go(seat, guard) or _digs(seat, flag.at) \
				or (_mans_gun(guard) and _one_stays(guard, flag.at).is_empty()) \
				or (from != null and rank >= best):
			continue
		from = flag
		best = rank
	if from == null:
		return null
	var squad: Variant = _guard(seat, from.index)
	cmd.war._pickets[seat.team].erase(from.index)
	var stay := _one_stays(squad, from.at)
	if not stay.is_empty():
		var one: Variant = cmd.war.party_of(seat.team, stay, from.at, "one man stays on point %s" % from.letter)
		cmd.war._pickets[seat.team][from.index] = one.get_instance_id()
	cmd._release_line(squad)
	return squad


## The man for that flag, the one at a gun first, or nobody.
func _one_stays(guard: Variant, at: Vector3) -> Array:
	return _who_stays(guard, at).slice(-1) if guard.alive().size() > WHOLE else []


func _mans_gun(guard: Variant) -> bool:
	return guard.alive().any(func(man: Variant) -> bool: return man.body != null and man.body.on_gun != null)


# --- A flag with nobody there ---

## Sends men to those, the ones in front first and then the one that has been empty longest. From then on
## they are the flag's guard to the game.
func _fill(seat: Dictionary, held: Array, now: float) -> void:
	var his: Dictionary = seat.relief
	var before: Dictionary = his.bare
	var there := {}
	his.bare = {}
	for flag: Variant in held:
		there[flag.index] = _fighters(seat, flag.at, BARE_M)
		if there[flag.index].is_empty():
			his.bare[flag.index] = before.get(flag.index, {"since": now, "letter": flag.letter, "how": "", "near": {}})
	for index: int in before:
		if not there.has(index):
			his.bare_lost += 1
			print("[fubarfor] %s side %d: lost flag %s, where nobody had been for %s" % [_clock(now), seat.team,
				before[index].letter, _clock(now - before[index].since)])
	var bare := held.filter(func(flag: Variant) -> bool: return his.bare.has(flag.index))
	bare.sort_custom(func(a: Variant, b: Variant) -> bool:
		return [int(not _in_front(seat, a)), his.bare[a.index].since] < [int(not _in_front(seat, b)), his.bare[b.index].since])
	for flag: Variant in bare:
		his.bare[flag.index].how = _man(seat, flag, there, now)


## In front it takes a whole squad, if possible one with a rocket man, or else a rocket team, or else a squad
## out of an attack. Elsewhere two men are enough. Never fewer than the enemies he knows of there: that would
## take an attack. Nobody goes to a fighting vehicle without a rocket. Returns how it stands, for the log.
func _man(seat: Dictionary, flag: Variant, there: Dictionary, now: float) -> String:
	var cmd: Variant = seat.cmd
	var his: Dictionary = seat.relief
	var coming := _coming(seat, flag)
	if coming > 0:
		return "%d men on the way" % coming
	if now < his.bare_next.get(flag.index, 0.0):
		return ""
	var enemies := _strength_near(seat, flag.at)
	var hulls := _hulls_near(seat, flag.at)
	var front := _in_front(seat, flag)
	var least := maxi(WHOLE if front else KEEP, enemies)
	var squad: Variant = _free_squad(seat, flag, there, least, hulls > 0)
	if squad == null:
		squad = _free_squad(seat, flag, there, maxi(TEAM, enemies), true)
	var called: bool = squad == null and front and now - his.bare[flag.index].since >= ALONE_S and now >= his.next_call
	if called:
		squad = _call_back(seat, flag, least, hulls > 0)
	if squad == null:
		if hulls > 0:
			return "nobody with a rocket is free, fighting vehicles there: %d" % hulls
		return ("all in an attack" if _attacks(seat, least) else "nobody is free") \
			+ (", %d enemies there" % enemies if enemies > 0 else "")
	if called:
		his.called += 1
		his.next_call = now + CALL_REST_S
	var off := _off(squad.centre(), flag.at)
	if least == KEEP and enemies == 0:
		# None from a squad of four or fewer: that one goes whole.
		var pair: Variant = cmd.war._detach_party(seat.team, [squad], flag.at,
			"two men sent to point %s, where nobody is" % flag.letter, WHOLE, false, true)
		squad = squad if pair == null else pair
	cmd.war._pickets.get_or_add(seat.team, {})[flag.index] = squad.get_instance_id()
	_guards[_key(seat, flag)] = squad.get_instance_id()
	his.bare_next[flag.index] = now + GUARD_REST_S
	his.bare_sent += 1
	print("[fubarfor] %s side %d: %d men %s to flag %s, %.0f m off, where nobody has been for %s" % [_clock(now),
		seat.team, squad.alive().size(), "leave an attack and go" if called else "go", flag.letter, off,
		_clock(now - his.bare[flag.index].since)])
	return "%d men on the way" % squad.alive().size()


## His nearest squad of that many men or more that nothing else needs, or null.
func _free_squad(seat: Dictionary, flag: Variant, there: Dictionary, least: int, rocket: bool) -> Variant:
	var cmd: Variant = seat.cmd
	var front := _in_front(seat, flag)
	var best: Variant = null
	for sq: Variant in cmd.war._loose(cmd._my_squads(seat.team)):
		if sq.alive().size() >= least and (not rocket or _has_rocket(sq, seat)) \
				and (best == null or _way(seat, sq, flag.at, front) < _way(seat, best, flag.at, front)) \
				and _is_spare(seat, sq, true, false, true) and _base_spares(seat, sq) and not _needed(seat, flag, there, sq):
			best = sq
	return best


## The nearest squad of an attack that can do without it, or null. It leaves the attack in the game's own way,
## which doesn't count its men as lost. A look at the enemy, an answer to an attack of theirs, and men who ride
## or fly in are left alone.
func _call_back(seat: Dictionary, flag: Variant, least: int, rocket: bool) -> Variant:
	var force: Variant = seat.cmd.war.force
	var plans: Dictionary = load(FORCE).Plan
	var attacks: Array = force._groups.get(force._k(seat.team), [])
	var best: Variant = null
	for g: Dictionary in attacks:
		if g.plan in [plans.PROBE, plans.AIRBORNE] \
				or ["answer", "mounted", "rush"].any(func(key: String) -> bool: return g.has(key)):
			continue
		var men := _attackers(attacks, g)
		for sq: Variant in g.get("secs", []):
			if is_instance_valid(sq) and sq.alive().size() >= least and 3 * (men - sq.alive().size()) >= 2 * men \
					and (not rocket or _has_rocket(sq, seat)) and _may_leave(seat, sq) \
					and (best == null or _way(seat, sq, flag.at, true) < _way(seat, best, flag.at, true)):
				best = sq
	if best != null:
		force.drop_section(seat.team, best, "it goes to flag %s, where nobody is" % flag.letter)
	return best


## The men on foot of that attack. The groups of one operation are one attack.
func _attackers(attacks: Array, g: Dictionary) -> int:
	var men := 0
	for other: Dictionary in attacks:
		if is_same(other, g) or (g.get("op", 0) != 0 and other.get("op", 0) == g.op):
			men += _men(other.get("secs", []).filter(func(sq: Variant) -> bool: return is_instance_valid(sq)))
	return men


func _may_leave(seat: Dictionary, sq: Variant) -> bool:
	return not sq.player and not sq.medical and not sq.in_contact() and not sq.has_meta(HELD) \
		and not seat.cmd.ops.holds_squad(sq) and _is_infantry(sq) \
		and sq.alive().all(func(man: Variant) -> bool: return man.body.carrier == null)


## Whether a squad of his that is large enough is in one.
func _attacks(seat: Dictionary, least: int) -> bool:
	var force: Variant = seat.cmd.war.force
	return force._groups.get(force._k(seat.team), []).any(func(g: Dictionary) -> bool:
		return g.get("secs", []).any(func(sq: Variant) -> bool: return is_instance_valid(sq) and sq.alive().size() >= least))


## How many men are on their way to that flag.
func _coming(seat: Dictionary, flag: Variant) -> int:
	return _men(_on_the_way(seat, flag))


## The squads that are on their way to that flag: in an operation of the game's or his that leads there, such as an
## answer to an alarm. Or its guard, or a squad that fubarfor_posts.gd has given a post there and keeps for it,
## unless something else has taken them since. Or those he has sent from another seat of his side. Only those that are
## there or come nearer: in real matches, "men on the way" to an empty flag brought somebody within a minute in 19 of
## 139 cases, and meanwhile he sent nobody else.
func _on_the_way(seat: Dictionary, flag: Variant) -> Array:
	var cmd: Variant = seat.cmd
	var screen: int = load(COMMANDER).Task.SCREEN
	var posts: Dictionary = seat.get("posts", {}).get("squads", {})
	var guard: Variant = _guard(seat, flag.index)
	var sent := []
	for op: Dictionary in cmd.ops._ops.get(cmd.ops._k(seat.team), []):
		if _off(op.get("at", Vector3.INF), flag.at) <= BARE_M:
			sent += op.get("squads", [])
	var out := []
	for sq: Variant in cmd.game.squads:
		if not is_instance_valid(sq) or sq.team != seat.team:
			continue
		var id: int = sq.get_instance_id()
		var posted: bool = posts.get(id, {}).get("flag", -1) == flag.index and posts[id].get("kept", false) \
			and cmd._plan.get(id, {}).get("task", screen) == screen and _comes_nearer(seat, flag, sq)
		if sent.has(sq) or (not _owns(seat, sq) and id == _guards.get(_key(seat, flag), 0)) \
				or ((posted or is_same(sq, guard)) and not cmd.war.force.holds_section(sq) and not cmd.ops.holds_squad(sq)):
			if posted or _off(sq.centre(), flag.at) <= BARE_M or _comes_nearer(seat, flag, sq):
				out.append(sq)
	return out


## The middle flag has a list of its own, because it may have men.
func _comes_nearer(seat: Dictionary, flag: Variant, sq: Variant) -> bool:
	var now: float = seat.relief.at
	var off := _off(sq.centre(), flag.at)
	var near: Dictionary = seat.relief.bare[flag.index].near if seat.relief.bare.has(flag.index) else seat.relief.toward
	var best: Dictionary = near.get_or_add(sq.get_instance_id(), {"off": off, "at": now, "asked": now})
	if off <= best.off - NEARER_M or now - best.asked > ANEW_S:
		best.merge({"off": off, "at": now}, true)
	best.asked = now
	return now - best.at < STILL_S


## Whether the squad has no base to guard, or one that is quiet and has enough men without it.
func _base_spares(seat: Dictionary, sq: Variant) -> bool:
	var plan: Dictionary = seat.cmd._plan.get(sq.get_instance_id(), {})
	if plan.get("task", -1) != load(COMMANDER).Task.GARRISON:
		return true
	var men: Array = sq.alive()
	var bases: Array = seat.cmd.net.fobs.filter(func(base: Variant) -> bool:
		return _owns(seat, base) and _off(base.global_position, plan.at) <= BASE_M)
	return not bases.is_empty() and bases.all(func(base: Variant) -> bool:
		return _strength_near(seat, base.global_position) == 0 and _fighters(seat, base.global_position, BASE_M).filter(
			func(man: Variant) -> bool: return not men.has(man)).size() >= BASE_MEN)


## Whether another flag of his would have nobody without this squad: only it stands there, or it is on its way
## to one that has nobody.
func _needed(seat: Dictionary, flag: Variant, there: Dictionary, sq: Variant) -> bool:
	var men: Array = sq.alive()
	var post: int = seat.get("posts", {}).get("squads", {}).get(sq.get_instance_id(), {}).get("flag", -1)
	return there.keys().any(func(index: int) -> bool:
		return index != flag.index and (post == index if there[index].is_empty() \
			else there[index].all(func(man: Variant) -> bool: return men.has(man))))


## The men of his side near there who can fight, without those who are there only for a moment.
func _fighters(seat: Dictionary, at: Vector3, within: float) -> Array:
	var kinds: Dictionary = load(SOLDIER).Kind
	var others := [kinds.MEDEVAC, kinds.PORTER, kinds.MORTAR, kinds.MORTAR_AMMO, kinds.DRONE, kinds.ENGINEER, kinds.CREW, kinds.MANPADS]
	var for_now: Dictionary = seat.get("hold", {}).get("men", {}).merged(seat.get("rescue", {}).get("men", {}))
	var out := []
	for sq: Variant in seat.cmd.game.squads:
		if is_instance_valid(sq) and sq.team == seat.team:
			out += sq.alive().filter(func(man: Variant) -> bool:
				return not for_now.has(man.get_instance_id()) and man.body.cls.kind not in others \
					and _off(man.body.global_position, at) <= within)
	return out


## The enemies he knows of near there, a fighting vehicle for as many men as the game counts it.
func _strength_near(seat: Dictionary, at: Vector3) -> int:
	return _enemies_near(seat, at) + load(FORCE).HULL_MEN * _hulls_near(seat, at)


func _hulls_near(seat: Dictionary, at: Vector3) -> int:
	var picture: Variant = seat.cmd._pic(seat.team)
	var roles: Dictionary = load(ESTIMATOR).Role
	return picture.hull_list().filter(func(hull: Dictionary) -> bool:
		return picture._now() - hull.when <= HULL_S and _off(hull.at, at) <= THERE_M \
			and load(ESTIMATOR).role_of_hull(hull.kind) in [roles.TANK, roles.IFV, roles.TECH]).size()


# --- Small things ---

## How far that squad has to go. With `rockets`, one without a rocket man counts as ROCKET_M further off.
func _way(seat: Dictionary, sq: Variant, at: Vector3, rockets: bool) -> float:
	return _off(sq.centre(), at) + (ROCKET_M if rockets and not _has_rocket(sq, seat) else 0.0)


## With `seat`, a rocket man who is on a hunt (fubarfor_hunt.gd) doesn't count: he may be far from his squad, and an
## order for it would end the hunt for him.
static func _has_rocket(sq: Variant, seat := {}) -> bool:
	var rocket: int = load(SOLDIER).Kind.ROCKET
	return sq.alive().any(func(man: Variant) -> bool:
		return man.body.cls.kind == rocket and not load(HUNT).is_hunting(seat, man))


func _key(seat: Dictionary, flag: Variant) -> Array:
	return [seat.cmd.game.get_instance_id(), seat.team, flag.index]


func _clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


## Whether fubarfor_guns.gd counts the flag as in front. That part looks later in the same second, so in the first
## one there is nothing yet.
func _in_front(seat: Dictionary, flag: Variant) -> bool:
	return seat.get("guns", {}).get("flags", {}).get(flag.index, {}).get("front", false)


func _men(squads: Array) -> int:
	return squads.reduce(func(n: int, sq: Variant) -> int: return n + sq.alive().size(), 0)


func _nearest(spots: Array, at: Vector3) -> float:
	return spots.reduce(func(off: float, spot: Vector3) -> float: return minf(off, _off(spot, at)), INF)


## On the map, without the height.
func _off(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _owns(seat: Dictionary, o: Variant) -> bool:
	return is_instance_valid(o) and o.team == seat.team \
		and (seat.force < 0 or load(BOTS).seat_of(o) == seat.force)
