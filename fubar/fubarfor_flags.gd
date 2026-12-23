extends RefCounted
## FUBAR's race for the flags in the opening: two men to every open flag, from the first second.
## fubarfor.gd, beside this file, runs it every second of the match, inside his own turn. What it
## remembers is in seat.flags.
##
## An open flag falls to one man as fast as to a squad, in 41 seconds, and in 19 recorded matches
## whoever took a flag of his own half first still had it ten minutes later. But the game sends
## squads of four or more, one flag after the other, and they stay there. So the flags on a side's
## own half were first taken after 3:42, and those in the middle after 9:17.
##
## He starts with a squad of eight and the headquarters' guard, which stays. Two men go to the middle
## flag at once and two to the next, and the rest build. When the barracks stands, they go for a flag
## as well. The base's two men come out of the same squad (fubarfor_economy.gd).
##
## The game leads each pair as the guard of its flag, and sends nobody else there. When a flag has
## fallen, one man goes on to the next and one stays: while the enemy has a flag, the game sends its
## next whole squad to any flag of his without a guard. The middle one keeps both men until a squad
## takes over.
##
## The race ends in minute 12. After that he takes flags that stand open: no enemy near, and his side
## sees that. In the recorded matches such a flag stood open for 58 minutes in all, with men of the side
## within 150 m, and only 7 of 18 were taken. One reason is in the game: a DEM who holds fewer flags and
## bleeds "pushes", and from then on he leaves every flag of the enemy to his one big attack. The game
## would drop a pair posted there as well. So these go as an operation of the game's, which nothing else
## may take men from, and are the flag's guard once it's his.

const BOTS := "res://scripts/logistics/rts_seat.gd"
const ROSTER := "res://scripts/logistics/general_roster.gd"
const SWITCHES := "res://scripts/logistics/exp_general.gd"
const ESTIMATOR := "res://scripts/logistics/rts_estimator.gd"
const FACILITY := "res://scripts/logistics/facility.gd"
const OPS := "res://scripts/logistics/rts_ops.gd"
const BRAIN := "res://scripts/ai/soldier_brain.gd"
const RELIEF := "user://mods/fubar/fubarfor_relief.gd"
const POSTS := "user://mods/fubar/fubarfor_posts.gd"
const STUCK := "user://mods/fubar/fubarfor_stuck.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"

const HIS_ID := "experimental_fubarfor"

## He starts this no later in a match, and it ends at that minute.
const START_S := 20.0
const END_S := 720.0
## Two men leave a squad of more than this at the start, so that four are left to build. After that
## they leave a squad of four too.
const LEAVE_START := 5
const LEAVE_LATER := 3
## The builders go for a flag after this long, even if there is still no barracks.
const BUILT_BY_S := 90.0
## A flag is clearly nearer to the enemy when his own way is this much longer.
const FAR := 1.25
## More than any way on a map: it puts a flag first or last.
const LAST_M := 100000.0
## This many enemies known this near are too many for two men, and one is for a single man. The game
## calls a pair off at two this close to the flag, and puts it into another squad.
const CROWD := 3
const CROWD_M := 100.0
const CLOSE_CROWD := 2
const CLOSE_M := 40.0
const FRESH_S := 15.0
const HULL_S := 60.0
## The game counts men this near as on the flag: whoever comes then, they stay.
const ON_M := 30.0
## For the log: they are there.
const THERE_M := 14.0
## An ally's bot sends its first squad to the flag nearest its headquarters, by this time.
const ALLY_S := 180.0
## An ally's man this near to a flag, and this much nearer than his own men, takes it.
const ALLY_M := 150.0
const AHEAD_M := 50.0
## Where a pair was lost or called off, no other goes for so long.
const SHY_S := 90.0
## Men with no open flag left go to a flag of his without a guard, up to this far.
const GUARD_M := 400.0
## Men this near to the squad that takes over their flag join it.
const JOIN_M := 60.0

## After the race: how often he looks for an open flag, and how far off the men for it may be.
const LOOK_S := 5.0
const OPEN_M := 400.0
## It is open when he knows of no enemy this near, of no fighting vehicle within the other distance, and of fewer
## than this many men within 100 m. In five recordings that also say what the general knew, he'd have seen 85% of
## the time a flag beside his men was really empty, and he'd have been right nine times out of ten. With fewer than
## three it was 73%. In 19 recordings a man who reached such a flag took it in 12 cases of 12, with one to eight
## enemies 40 to 100 m off.
const EMPTY_M := 60.0
const HULL_M := 110.0
const OPEN_CROWD := 5
## A whole small squad goes rather than two men out of a larger one, unless those are this much nearer.
const SPLIT_M := 100.0
## Two men may also leave a squad that attacks this very flag, or one that has its place at a flag of his in front,
## where most of his idle squads stand. At least three stay: with fewer the game drops the squad from the attack,
## and fubarfor_posts.gd takes its place away.
const SQUAD_KEEPS := 3
## When none of those can go, two men of another flag's guard do, if as many stay and he knows of no enemy this near
## to the flag they leave.
const CALM_M := 150.0
## Where they stand while it falls. The game's own guards take cover up to 11 m off, and only men
## within 9 m of most flags count.
const STAND_M := 5.0
const STAND_R := 2.0
## If it isn't falling by then, they give up. Only one group goes at a time: while it's on its way, the
## game posts no guard on a road where he lost a truck, as it counts the group as one.
const LATE_S := 360.0


## Which seat goes for a flag: [match, side, flag] -> seat. Two of him on a side share them out.
var _claims := {}


func run(seat: Dictionary, now: float) -> bool:
	if seat.cmd.net.points == null:
		return true
	if not seat.has("flags"):
		# Not in a match saved later than that: the game goes on with the pairs as guards.
		seat.flags = {"started": false, "over": now > START_S, "pairs": {}, "walks": {}, "crew": [], "shy": {},
			"took": [], "men": {}, "lost": 0, "off": 0,
			"open": {"walks": {}, "next": 0.0, "took": [], "sent": 0, "guards": 0, "lost": 0, "off": 0, "nobody": 0.0}}
	var his: Dictionary = seat.flags
	if his.over:
		_open_flags(seat, now)
		return true
	if now >= END_S:
		his.over = true
		for index: int in his.pairs.keys():
			_forget(seat, index)
		# Those who still wait to build may guard a flag now (fubarfor_relief.gd).
		his.crew = []
		return true
	if not his.started:
		_set_out(seat, now)
	_follow(seat, now)
	_send_builders(seat, now)
	return true


func line(seat: Dictionary) -> String:
	return ", ".join([_race_line(seat), _open_line(seat)].filter(func(said: String) -> bool: return said != ""))


## His other parts leave the men alone who are off to a flag or still build. Those of the race stay guards.
func give_back(seat: Dictionary) -> void:
	if not seat.has("flags"):
		return
	var his: Dictionary = seat.flags
	for index: int in his.pairs.keys():
		_forget(seat, index)
	his.crew = []
	for index: int in his.open.walks.keys():
		var sq: Variant = his.open.walks[index].sq
		_end_open(seat, index)
		if is_instance_valid(sq):
			seat.cmd.ops._guard_unpost(sq.alive())


func _race_line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("flags", {})
	if his.is_empty() or his.men.is_empty():
		return ""
	var took: Array = his.took.map(func(one: Dictionary) -> String:
		return "%s %s (there %s)" % [one.letter, _clock(one.at), _clock(one.there) if one.there >= 0.0 else "-"])
	var on_the_way := []
	for index: int in his.pairs:
		var flag: Variant = _flag(seat, index)
		if flag.holder != seat.team and is_instance_valid(his.pairs[index]):
			on_the_way.append("%d to %s, %.0f m left" % [his.pairs[index].alive().size(), flag.letter,
				_apart(his.pairs[index].centre(), flag.at)])
	return "flags his pairs took: %s; men sent: %d, lost: %d, called off: %d%s" % [
		"none" if took.is_empty() else ", ".join(took), his.men.size(), his.lost, his.off,
		"" if on_the_way.is_empty() else "; on the way: " + ", ".join(on_the_way)]


func _open_line(seat: Dictionary) -> String:
	var open: Dictionary = seat.get("flags", {}).get("open", {})
	if open.is_empty() or (open.sent == 0 and open.nobody == 0.0):
		return ""
	return "open flags after the race: %d men sent%s, taken: %s, lost: %d, called off: %d, open with nobody free for it: %.0f s" % [
		open.sent, " (%d of them guards)" % open.guards if open.guards > 0 else "", "none" if open.took.is_empty() else ", ".join(open.took), open.lost, open.off, open.nobody]


# --- The start ---

## Two men for each open flag until four are left to build. If the game had its turn first, it has
## sent four to the nearest flag already: two of them go to the first flag here, and two to the next.
func _set_out(seat: Dictionary, now: float) -> void:
	var cmd: Variant = seat.cmd
	var his: Dictionary = seat.flags
	var squads: Array = cmd._my_squads(seat.team)
	if squads.is_empty():
		his.started = now > START_S
		return
	his.started = true
	while _send_two(seat, squads, LEAVE_START, now):
		pass
	if his.pairs.is_empty():
		for sq: Variant in squads:
			var index := _entry_of(seat, sq)
			if index < 0:
				continue
			_entries(seat).erase(index)
			_send_two(seat, [sq], LEAVE_LATER, now)
			if not _send_on(seat, sq, now):
				_entries(seat)[index] = sq.get_instance_id()
	his.crew = squads


## The game's own function picks the two: riflemen first, never the leader, and nobody out of a squad
## in contact or riding.
func _send_two(seat: Dictionary, squads: Array, leave: int, now: float) -> bool:
	if squads.is_empty():
		return false
	var flag: Variant = _next(seat, squads[0].centre(), false, now)
	if flag == null:
		return false
	var pair: Variant = seat.cmd.war._detach_party(seat.team, squads, flag.at,
		"two men sent to take point %s" % flag.letter, leave, false, true)
	if pair == null:
		return false
	_send(seat, pair, flag, now)
	return true


## The builders, when their work is done. While his first base still needs two men, two wait for it.
func _send_builders(seat: Dictionary, now: float) -> void:
	var his: Dictionary = seat.flags
	if his.crew.is_empty() or (now < BUILT_BY_S and not _has_built(seat)):
		return
	for sq: Variant in his.crew.duplicate():
		if not is_instance_valid(sq) or sq.alive().is_empty() or _entry_of(seat, sq) >= 0 \
				or seat.cmd._stakes.get(seat.team, {}).get("sq") == sq:
			his.crew.erase(sq)
		elif not _is_free(seat, sq):
			continue
		elif sq.alive().size() > LEAVE_LATER:
			_send_two(seat, [sq], LEAVE_LATER, now)
		elif not _base_waits(seat):
			_send_on(seat, sq, now)


func _has_built(seat: Dictionary) -> bool:
	var cmd: Variant = seat.cmd
	return cmd.net.facility_count(seat.team, load(FACILITY).Kind.BARRACKS) > 0


## Whether his first base still has to get its two men (fubarfor_economy.gd).
func _base_waits(seat: Dictionary) -> bool:
	var economy: Dictionary = seat.get("economy", {})
	return not economy.get("opened", true) and not economy.get("paired", true)


func _is_free(seat: Dictionary, sq: Variant) -> bool:
	var cmd: Variant = seat.cmd
	var pads: Dictionary = cmd.war._pad_crew
	return not sq.player and not sq.in_contact() and not cmd.ops.holds_squad(sq) and not cmd.war.force.holds_section(sq) \
		and not pads.keys().any(func(id: int) -> bool:
			return pads[id] == sq and is_instance_id_valid(id) and not instance_from_id(id).built)


# --- On the way, and there ---

func _follow(seat: Dictionary, now: float) -> void:
	var his: Dictionary = seat.flags
	for index: int in his.pairs.keys():
		var sq: Variant = his.pairs[index]
		var walk: Dictionary = his.walks[index]
		var flag: Variant = _flag(seat, index)
		his.lost += _dead(walk)
		if not is_instance_valid(sq) or sq.alive().is_empty():
			_gone(seat, index, now)
			continue
		var off := _apart(sq.centre(), flag.at)
		if walk.there < 0.0 and off <= THERE_M:
			walk.there = now
		if flag.holder == seat.team and not walk.taken:
			walk.taken = true
			if off > ON_M:
				_turn(seat, index, "his side has it", now)
				continue
			his.took.append({"letter": flag.letter, "there": walk.there, "at": now})
			_say(seat, now, "flags: %s is his, taken by %s" % [flag.letter, _men(sq.alive().size())])
		var guard: int = _entries(seat).get(index, 0)
		if guard == 0:
			his.off += sq.alive().size()
			his.shy[index] = now + SHY_S
			_turn(seat, index, "the game called them off", now)
		elif guard != sq.get_instance_id():
			_turn(seat, index, "a squad guards it now", now)
		elif flag.holder == seat.team:
			_one_goes_on(seat, sq, flag, now)
		elif off > ON_M:
			var why := _hopeless(seat, sq, flag)
			if why != "":
				_turn(seat, index, why, now)


## Why his men shouldn't walk on to that flag, or "".
func _hopeless(seat: Dictionary, sq: Variant, flag: Variant) -> String:
	if flag.holder >= 0:
		return "the enemy has it"
	if _too_many(seat, flag.at, sq.alive().size() == 1):
		return "enemies there"
	if _ally_first(seat, flag, sq.centre()):
		return "his ally is there first"
	return ""


## The leader stays, because the squad is his. The middle flag keeps both.
func _one_goes_on(seat: Dictionary, sq: Variant, flag: Variant, now: float) -> void:
	if sq.alive().size() < 2 or load(SWITCHES)._is_middle(seat.cmd.war, seat.team, flag):
		return
	var able: Array = sq.alive().filter(func(man: Variant) -> bool:
		return man != sq.leader and not man.suspended and not man.body.stowed())
	var next: Variant = _next(seat, sq.centre(), true, now)
	if able.is_empty() or next == null:
		return
	seat.flags.walks[flag.index].men.erase(able[0])
	_send(seat, seat.cmd.war.party_of(seat.team, [able[0]], next.at, "one man goes on to point %s" % next.letter), next, now)


## His men leave that flag to others. If no flag is open, they guard one of his that has nobody, or join
## the squad that has taken over. The rest is up to the game.
func _turn(seat: Dictionary, index: int, why: String, now: float) -> void:
	var cmd: Variant = seat.cmd
	var sq: Variant = seat.flags.pairs[index]
	var guard: int = _entries(seat).get(index, 0)
	if guard == sq.get_instance_id():
		_entries(seat).erase(index)
	_forget(seat, index)
	_say(seat, now, "flags: %s leave %s, %s" % [_men(sq.alive().size()), _flag(seat, index).letter, why])
	if _send_on(seat, sq, now):
		return
	var bare: Variant = _unguarded(seat, sq.centre())
	if bare != null:
		_send(seat, sq, bare, now)
		return
	cmd._release_line(sq)
	var squad: Variant = instance_from_id(guard) if is_instance_id_valid(guard) else null
	if squad != null and squad != sq and _apart(squad.centre(), sq.centre()) <= JOIN_M \
			and squad.alive().size() + sq.alive().size() <= cmd.game.cfg.units_per_squad:
		for man: Variant in sq.alive().duplicate():
			cmd.game.transfer_man(man, squad)


## They are dead, or the game has put them into another squad.
func _gone(seat: Dictionary, index: int, now: float) -> void:
	var his: Dictionary = seat.flags
	var elsewhere: int = his.walks[index].men.size()
	his.off += elsewhere
	his.shy[index] = now + SHY_S
	_say(seat, now, "flags: nobody is left of his men for %s%s" % [_flag(seat, index).letter,
		"" if elsewhere == 0 else ", the game put %s into another squad" % _men(elsewhere)])
	_forget(seat, index)


# --- Which flag ---

## The open flag to go for: the middle one, then the nearest, and those clearly nearer to the enemy
## last. A single man never goes to one of those.
func _next(seat: Dictionary, from: Vector3, alone: bool, now: float) -> Variant:
	var cmd: Variant = seat.cmd
	var home: Vector3 = cmd._gate_of(seat.team)
	var theirs: Vector3 = cmd._gate_of(cmd._enemy_of(seat.team))
	var taken := _entries(seat)
	var best: Variant = null
	var shortest := INF
	for flag: Variant in cmd.net.points.points:
		if flag.holder >= 0 or taken.has(flag.index) or seat.flags.shy.get(flag.index, 0.0) > now \
				or _claims.get(_claim(seat, flag.index), seat.force) != seat.force:
			continue
		var far := _apart(home, flag.at) > FAR * _apart(theirs, flag.at)
		if (alone and far) or _too_many(seat, flag.at, alone) or _ally_first(seat, flag, from) \
				or (now < ALLY_S and _is_an_allys(seat, flag)):
			continue
		var way := _apart(from, flag.at)
		if load(SWITCHES)._is_middle(cmd.war, seat.team, flag):
			way -= LAST_M
		elif far:
			way += LAST_M
		if way < shortest:
			shortest = way
			best = flag
	return best


## A flag of his side that nobody guards.
func _unguarded(seat: Dictionary, from: Vector3) -> Variant:
	var best: Variant = null
	for flag: Variant in seat.cmd.net.points.points:
		var off := _apart(from, flag.at)
		if flag.holder == seat.team and not _entries(seat).has(flag.index) and off <= GUARD_M \
				and _claims.get(_claim(seat, flag.index), seat.force) == seat.force \
				and not _ally_first(seat, flag, from) and (best == null or off < _apart(from, best.at)):
			best = flag
	return best


func _too_many(seat: Dictionary, at: Vector3, alone: bool) -> bool:
	return _enemies(seat, at, CROWD_M) >= (1 if alone else CROWD) or _enemies(seat, at, CLOSE_M) >= CLOSE_CROWD


## The enemies he knows of near a place. A fighting vehicle counts as a crowd.
func _enemies(seat: Dictionary, at: Vector3, within: float) -> int:
	return seat.cmd._pic(seat.team).contact_list().filter(func(man: Dictionary) -> bool:
		return man.age <= FRESH_S and _apart(man.pos, at) <= within).size() + CROWD * _hulls(seat, at, within)


func _hulls(seat: Dictionary, at: Vector3, within: float) -> int:
	var picture: Variant = seat.cmd._pic(seat.team)
	var roles: Dictionary = load(ESTIMATOR).Role
	var fighting := [roles.TANK, roles.IFV, roles.TECH]
	return picture.hull_list().filter(func(hull: Dictionary) -> bool:
		return picture._now() - hull.when <= HULL_S and _apart(hull.at, at) <= within \
			and load(ESTIMATOR).role_of_hull(hull.kind) in fighting).size()


func _ally_first(seat: Dictionary, flag: Variant, from: Vector3) -> bool:
	if seat.force < 0:
		return false
	var limit := minf(ALLY_M, _apart(from, flag.at) - AHEAD_M)
	return seat.cmd.game.soldiers.any(func(man: Variant) -> bool:
		return is_instance_valid(man) and man.team == seat.team and not man.dead \
			and _apart(man.global_position, flag.at) <= limit and load(BOTS).seat_of(man) != seat.force)


## Whether it is the flag nearest to the headquarters of an ally's bot. A player goes where they like,
## and FUBAR, he himself or another, does as he does here.
func _is_an_allys(seat: Dictionary, flag: Variant) -> bool:
	if seat.force < 0:
		return false
	var cmd: Variant = seat.cmd
	var bots: Script = load(BOTS)
	for base: Variant in cmd.net.fobs:
		if not is_instance_valid(base) or base.team != seat.team or not (base.og or cmd.net.is_main_fob(base)):
			continue
		var whose: int = bots.seat_of(base)
		if bots.person(cmd.game, seat.team, whose) \
				or load(ROSTER)._seated.get(bots.key(seat.team, whose), {}).get("id") == HIS_ID:
			continue
		var at: Vector3 = base.global_position
		if cmd.net.points.points.all(func(other: Variant) -> bool: return _apart(at, other.at) >= _apart(at, flag.at)):
			return true
	return false


# --- Flags that stand open after the race ---

func _open_flags(seat: Dictionary, now: float) -> void:
	var open: Dictionary = seat.flags.open
	for index: int in open.walks.keys():
		_follow_open(seat, index, now)
	if now < open.next or not open.walks.is_empty():
		return
	open.next = now + LOOK_S
	var flags: Array = seat.cmd.net.points.points.filter(_stands_open.bind(seat, now))
	for who: Callable in [_who_could, _guards_who_could]:
		var ways := []
		for flag: Variant in flags:
			ways.append_array(who.call(seat, flag))
		ways.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.way < b.way)
		for way: Dictionary in ways:
			if _send_open(seat, way, now):
				return
	open.nobody += LOOK_S * flags.size()


func _stands_open(flag: Variant, seat: Dictionary, now: float) -> bool:
	var ops: Variant = seat.cmd.ops
	if flag.holder == seat.team or not flag.sees(seat.team) or _guard(seat, flag.index) != null \
			or seat.flags.shy.get(flag.index, 0.0) > now or _claims.get(_claim(seat, flag.index), seat.force) != seat.force \
			or not _is_empty(seat, flag) or _ally_on(seat, flag):
		return false
	# Nor when others of his are on their way in an operation, such as the squad for the middle flag.
	return not ops._ops.get(ops._k(seat.team), []).any(func(op: Dictionary) -> bool: return _apart(op.at, flag.at) <= ON_M)


func _is_empty(seat: Dictionary, flag: Variant) -> bool:
	return _enemies(seat, flag.at, EMPTY_M) == 0 and _hulls(seat, flag.at, HULL_M) == 0 \
		and _enemies(seat, flag.at, CROWD_M) < OPEN_CROWD


## An ally is first only when a man of theirs stands where he counts for the flag. The player's squad may
## stand 40 m off for minutes and never take it.
func _ally_on(seat: Dictionary, flag: Variant) -> bool:
	return seat.force >= 0 and seat.cmd.game.soldiers.any(func(man: Variant) -> bool:
		return is_instance_valid(man) and man.team == seat.team and not man.dead and not man.downed \
			and _apart(man.global_position, flag.at) <= flag.reach and load(BOTS).seat_of(man) != seat.force)


## Everybody of his who could go there: small squads whole, two men of the others.
func _who_could(seat: Dictionary, flag: Variant) -> Array:
	var one_is_enough := not _too_many(seat, flag.at, true)
	var ways := []
	for sq: Variant in seat.cmd._my_squads(seat.team):
		if not is_instance_valid(sq) or sq.alive().is_empty():
			continue
		var men: int = sq.alive().size()
		var split: bool = men > LEAVE_LATER
		if (men > 1 or one_is_enough) and _can_walk(seat, sq, flag) and _may_go(seat, sq, flag):
			ways.append({"flag": flag, "sq": sq, "split": split, "way": _apart(sq.centre(), flag.at) + (SPLIT_M if split else 0.0)})
	return ways


func _can_walk(seat: Dictionary, sq: Variant, flag: Variant) -> bool:
	var stuck: Script = load(STUCK)
	var map: Variant = seat.cmd.game.get("map")
	var there: int = stuck.ground(map, flag.at)
	return _apart(sq.centre(), flag.at) <= OPEN_M and (there < 0 or stuck.ground(map, sq.centre()) == there)


## The guards of his other flags that could spare two men for it. The one at the flag nearest to the enemy can't while
## another flag in front has a guard as large.
func _guards_who_could(seat: Dictionary, flag: Variant) -> Array:
	var large: Array = seat.cmd.net.points.points.filter(func(own: Variant) -> bool:
		var guard: Variant = _guard(seat, own.index)
		return own.holder == seat.team and guard != null and guard.alive().size() >= SQUAD_KEEPS + 2)
	var first: int = seat.get("posts", {}).get("first", -1)
	if large.any(func(own: Variant) -> bool: return own.index != first and load(POSTS)._in_front(seat, own.index)):
		large = large.filter(func(own: Variant) -> bool: return own.index != first)
	var ways := []
	for own: Variant in large:
		var sq: Variant = _guard(seat, own.index)
		var two := _two_of_guard(sq, flag.at)
		if two.size() == 2 and _may_leave(seat, sq, own) and _can_walk(seat, sq, flag):
			ways.append({"flag": flag, "sq": sq, "two": two, "from": own, "way": _apart(sq.centre(), flag.at)})
	return ways


## The guard has to be there, with nothing else to do, and no enemy about.
func _may_leave(seat: Dictionary, sq: Variant, own: Variant) -> bool:
	return _apart(sq.centre(), own.at) <= ON_M and _enemies(seat, own.at, CALM_M) == 0 and not own.being_taken() \
		and not sq.player and not sq.in_contact() and not seat.cmd.ops.holds_squad(sq) \
		and not seat.cmd.war.force.holds_section(sq)


## The two men of a guard to send there, riflemen first and then the nearest. Its leader stays, and so do those with
## rockets, engineers, and whoever is at a gun, in a bunker or on his way to one.
func _two_of_guard(sq: Variant, at: Vector3) -> Array:
	var kinds: Dictionary = load(SOLDIER).Kind
	var able: Array = sq.alive().filter(func(man: Variant) -> bool:
		return man != sq.leader and not man.suspended and not man.body.stowed() and man.body.on_gun == null \
			and man.order_house == null and not (is_instance_valid(man.gun_walk) and is_same(man.gun_walk.walker, man.body)) \
			and man.body.cls.kind in [kinds.RIFLEMAN, kinds.LMG, kinds.MARKSMAN, kinds.SUPPORT])
	able.sort_custom(func(a: Variant, b: Variant) -> bool:
		return [int(a.body.cls.kind != kinds.RIFLEMAN), _apart(a.body.global_position, at)] \
			< [int(b.body.cls.kind != kinds.RIFLEMAN), _apart(b.body.global_position, at)])
	return able.slice(0, 2)


func _may_go(seat: Dictionary, sq: Variant, flag: Variant) -> bool:
	var can_spare_two: bool = sq.alive().size() >= SQUAD_KEEPS + 2
	if (load(POSTS).is_in_front(seat, sq) and not can_spare_two) \
			or sq.alive().any(func(man: Variant) -> bool: return man.body.stowed()):
		return false
	if load(RELIEF)._is_spare(seat, sq, false, true):
		return true
	var force: Variant = seat.cmd.war.force
	return can_spare_two and not sq.player and not seat.cmd.ops.holds_squad(sq) \
		and force._groups.get(force._k(seat.team), []).any(func(g: Dictionary) -> bool:
			return g.secs.has(sq) and g.target.get("kind") == "point" and g.target.get("point") == flag.index)


## False when the game finds no two men in the squad that it would send.
func _send_open(seat: Dictionary, way: Dictionary, now: float) -> bool:
	var cmd: Variant = seat.cmd
	var open: Dictionary = seat.flags.open
	var flag: Variant = way.flag
	var sq: Variant = way.sq
	var from := ""
	if way.has("two"):
		sq = cmd.war.party_of(seat.team, way.two, flag.at, "two men of a guard sent to open point %s" % flag.letter)
		open.guards += 2
		from = ", from the guard of %s, where %d stay" % [way.from.letter, way.sq.alive().size()]
	elif way.split:
		var odds: Script = load(ESTIMATOR)
		var whole: float = odds.men_equiv(odds.mix_of([sq], []))
		var pair: Variant = cmd.war._detach_party(seat.team, [sq], flag.at, "two men sent to open point %s" % flag.letter,
			LEAVE_LATER, true, true)
		if pair == null:
			return false
		# Or they count as fallen, and that can end an attack of a single squad.
		if cmd.war.force.out_with_group(sq):
			cmd.war.force.men_called_off(seat.team, sq, pair.alive().size(), whole - odds.men_equiv(odds.mix_of([sq], [])))
		sq = pair
	# A saved match has this, so it is plain data. Without this mod the game ends it when the road is quiet.
	var op: Dictionary = cmd.ops._launch(seat.team, cmd.effective(seat.team), {"kind": load(OPS).Kind.ROAD_GUARD,
		"at": flag.at, "watch": flag.at, "squads": [sq], "why": "to take an open flag", "note": "men go to take an open flag"})
	var key: int = cmd.ops._k(seat.team)
	cmd.ops._ops[key] = cmd.ops._ops.get(key, []) + [op]
	_claims[_claim(seat, flag.index)] = seat.force
	var men: Array = sq.alive().duplicate()
	open.walks[flag.index] = {"op": op, "sq": sq, "men": men, "since": now}
	open.sent += men.size()
	_say(seat, now, "flags: %s off to %s, %.0f m away, nobody there%s" % [_men(men.size()), flag.letter,
		_apart(sq.centre(), flag.at), from])
	return true


func _follow_open(seat: Dictionary, index: int, now: float) -> void:
	var ops: Variant = seat.cmd.ops
	var open: Dictionary = seat.flags.open
	var walk: Dictionary = open.walks[index]
	var flag: Variant = _flag(seat, index)
	var sq: Variant = walk.sq
	open.lost += _dead(walk)
	if not is_instance_valid(sq) or sq.alive().is_empty():
		_give_up(seat, index, "nobody is left of them", now)
		return
	var off := _apart(sq.centre(), flag.at)
	if flag.holder == seat.team:
		_end_open(seat, index)
		if off > ON_M:
			_say(seat, now, "flags: %s leave %s, his side has it" % [_men(sq.alive().size()), flag.letter])
			ops._guard_unpost(sq.alive())
			return
		open.took.append("%s %s" % [flag.letter, _clock(now)])
		_say(seat, now, "flags: %s is his, taken by %s, %.0f s after they set off" % [flag.letter, _men(sq.alive().size()),
			now - walk.since])
		# Someone else may have become its guard while they walked.
		if _guard(seat, index) != null:
			ops._guard_unpost(sq.alive())
		else:
			_entries(seat)[index] = sq.get_instance_id()
	elif not ops._ops.get(ops._k(seat.team), []).any(func(op: Dictionary) -> bool: return is_same(op, walk.op)):
		_give_up(seat, index, "the game called them off", now)
	elif off > ON_M and not _is_empty(seat, flag):
		_give_up(seat, index, "enemies there", now)
	elif _ally_on(seat, flag):
		_give_up(seat, index, "his ally is on it", now)
	elif now - walk.since > LATE_S and not flag.being_taken():
		_give_up(seat, index, "it takes too long", now)
	else:
		# The game ends a guard whose road is quiet, and posts it wherever it is after four minutes.
		walk.op.hot_t = ops._now()
		walk.op.since = ops._now()
		# Without this they would stop for any enemy they see, however far off. The game does it for the guards
		# it sends to flags, not for those of a road.
		seat.cmd.war._far_mark(sq, flag.at, off)
		_stand(seat, sq, flag)


## Those who are there stand close enough to count, whatever cover the game has given them.
func _stand(seat: Dictionary, sq: Variant, flag: Variant) -> void:
	var men: Array = sq.alive()
	for i in men.size():
		var man: Variant = men[i]
		if man.suspended or _apart(man.body.global_position, flag.at) > ON_M or _apart(man.order_at, flag.at) <= STAND_M + STAND_R:
			continue
		var spot: Vector3 = seat.cmd.game._free_spot(flag.at + Vector3(STAND_M, 0.0, 0.0).rotated(Vector3.UP, TAU * i / men.size()))
		man.take_order(spot if _apart(spot, flag.at) <= STAND_M + STAND_R else flag.at, null, STAND_R)
		man.set_stance(load(BRAIN).Stance.DEFEND)


## Nobody goes there for a while. Those who are left are free.
func _give_up(seat: Dictionary, index: int, why: String, now: float) -> void:
	var open: Dictionary = seat.flags.open
	var walk: Dictionary = open.walks[index]
	var left: Array = walk.sq.alive() if is_instance_valid(walk.sq) else []
	open.off += left.size()
	seat.flags.shy[index] = now + SHY_S
	_say(seat, now, "flags: nobody takes %s now, %s" % [_flag(seat, index).letter, why])
	_end_open(seat, index)
	seat.cmd.ops._guard_unpost(left)


func _end_open(seat: Dictionary, index: int) -> void:
	var ops: Variant = seat.cmd.ops
	var walk: Dictionary = seat.flags.open.walks[index]
	var key: int = ops._k(seat.team)
	ops._ops[key] = ops._ops.get(key, []).filter(func(op: Dictionary) -> bool: return not is_same(op, walk.op))
	seat.flags.open.walks.erase(index)
	_claims.erase(_claim(seat, index))


# --- Small things ---

## The squad the game has as the guard of a flag, or null.
func _guard(seat: Dictionary, index: int) -> Variant:
	var id: int = _entries(seat).get(index, 0)
	var sq: Variant = instance_from_id(id) if is_instance_id_valid(id) else null
	return sq if sq != null and not sq.alive().is_empty() else null


## Takes the dead off the list of those who went, and says how many that were.
func _dead(walk: Dictionary) -> int:
	var went: int = walk.men.size()
	walk.men = walk.men.filter(func(man: Variant) -> bool:
		return is_instance_valid(man) and is_instance_valid(man.body) and not man.body.dead)
	return went - walk.men.size()


func _send_on(seat: Dictionary, sq: Variant, now: float) -> bool:
	var flag: Variant = _next(seat, sq.centre(), sq.alive().size() == 1, now)
	if flag != null:
		_send(seat, sq, flag, now)
	return flag != null


## From here on the game leads them, as the guard of that flag.
func _send(seat: Dictionary, sq: Variant, flag: Variant, now: float) -> void:
	var his: Dictionary = seat.flags
	var men: Array = sq.alive().duplicate()
	_entries(seat)[flag.index] = sq.get_instance_id()
	_claims[_claim(seat, flag.index)] = seat.force
	his.pairs[flag.index] = sq
	his.walks[flag.index] = {"men": men, "there": -1.0, "taken": flag.holder == seat.team}
	for man: Variant in men:
		his.men[man.get_instance_id()] = true
	_say(seat, now, "flags: %s off to %s, %.0f m away%s" % [_men(men.size()), flag.letter,
		_apart(sq.centre(), flag.at), ", to guard it" if flag.holder == seat.team else ""])


func _forget(seat: Dictionary, index: int) -> void:
	seat.flags.pairs.erase(index)
	seat.flags.walks.erase(index)
	_claims.erase(_claim(seat, index))


## Which of his squads the game has at which flag.
func _entries(seat: Dictionary) -> Dictionary:
	return seat.cmd.war._pickets.get_or_add(seat.team, {})


func _entry_of(seat: Dictionary, sq: Variant) -> int:
	var index: Variant = _entries(seat).find_key(sq.get_instance_id())
	return -1 if index == null else index


func _claim(seat: Dictionary, index: int) -> Array:
	return [seat.cmd.game.get_instance_id(), seat.team, index]


func _flag(seat: Dictionary, index: int) -> Variant:
	for flag: Variant in seat.cmd.net.points.points:
		if flag.index == index:
			return flag
	return null


func _men(n: int) -> String:
	return "one man" if n == 1 else "%d men" % n


func _clock(at: float) -> String:
	return "%d:%02d" % [int(at) / 60, int(at) % 60]


func _apart(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %s side %d: %s" % [_clock(now), seat.team, what])
