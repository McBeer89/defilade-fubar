extends RefCounted
## FUBAR's first men take the middle flag together. fubarfor.gd, beside this file, runs it every second of the match,
## inside his own turn. What it remembers is in seat.farther.
##
## GAMBIT sends four of his first eight men at a run to a flag that both sides have about as near, and two to each of his
## own flags. That needn't be the middle one: in two matches on 26 December 2026 nobody of FUBAR's went there, and the
## enemy took it with four men and with two. And with the longer way the four come second and one by one, and they stop in
## sight of the enemy's men as soon as they know of two.
##
## So GAMBIT's four only race for the middle flag if he sends them there and has the shorter way. If he sends them there and
## the enemy has it, the enemy's four are there first: all eight go, as one squad, and his own flags wait for the first
## squads from his barracks. And if his four are meant for another flag, the enemy's four are as well, and only two of
## the enemy come to the middle: then the four go there instead with two more, and the last two take his nearest flag.
## They gather 150 m short of the flag, out of its sight, and go in together, unless he knows of too many enemies there.
## fubarfor_middle.gd founds the base when they are there.
##
## GAMBIT's own rule for running men (gambit_sprint.gd) still leads them. It keeps a record of each squad that runs, with a
## place for each man, and his other rules leave a squad alone that waits short of its flag. So here such a record gets
## other places, and is kept waiting until it is time.
##
## GAMBIT only opens like that for a whole side. Beside a player or another bot nothing of this happens.

const SPRINT := "res://scripts/logistics/gambit_sprint.gd"
const POSTS := "res://scripts/logistics/gambit_posts.gd"
const PARTY := "res://scripts/logistics/gambit_party.gd"
const GRAB := "res://scripts/logistics/gambit_grab.gd"
const ONTO := "res://scripts/logistics/gambit_onto.gd"
const BRAIN := "res://scripts/ai/soldier_brain.gd"
const SQUAD := "res://scripts/ai/squad.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"

## GAMBIT's own number: after that he sends nobody off as his first men.
const DEAL_S := 45.0
## In the middle, neither side has more than this many times the other's way. fubarfor_middle.gd has the same number.
const HALF := 1.2
## Whoever is at the flag can found a base on a rich place this near to it.
const RICH_M := 70.0
## So much farther off a middle flag without one counts: no map is that large.
const POOR_M := 100000.0
## So many go to a middle flag that GAMBIT sends nobody to. The enemy sends two then, who are there first. In check
## matches four of his men all fell against them. Six took the flag at 3:34, and his nearest one fell at 1:54 as before;
## eight took it at 3:48, and the nearest one had to wait until 6:17.
const ENOUGH := 6
## The others join the four while they are this near.
const TOGETHER_M := 100.0
## If GAMBIT doesn't have them run by then.
const STARTS_S := 15.0

const SHORT_OF_M: Array[float] = [150.0, 165.0, 180.0]
const TURNS: Array[float] = [0.0, 15.0, -15.0, 30.0, -30.0, 45.0, -45.0]
const APART_M := 4.0
## A flag only counts who is within 9 m of it. So all eight have a place there.
const ON_FLAG_M := 3.0
const GATHERED_M := 25.0
## Once three of four are there, for the last ones.
const LAGS_S := 8.0
## Men who walk all the way there do 3.2 m/s.
const SLOWEST := 3.0
const THEIRS_M := 100.0
const LATELY_S := 20.0
## With too many enemies there, for some of them to go or fall.
const WAITS_S := 60.0
## 35 s for the way, 41 s for a flag to fall, the rest for the fight.
const IN_S := 120.0
## From here on it is a run. With an order to attack they stop where they first see somebody: in a check match all eight
## stood 41 to 52 m short for most of a minute, with two of the enemy on the flag, until seven were there.
const LAST_M := 60.0
## With fewer than this without a machine gun or a scope, all of them run.
const RUNNERS := 3
const GUNNERS := ["LMG", "MARKSMAN", "SNIPER"]
## Orders to one man for the way up to there, at most, and the time between two of them.
const WORDS := 6
const AGAIN_S := 3.0
const AT_PLACE_M := 4.0
const KEEP_S := 3.0

var _seats := {}


func run(seat: Dictionary, now: float) -> bool:
	var his: Dictionary = seat.get_or_add("farther", {"step": "deal", "run": {}, "there": 0, "why": "not sent yet"})
	match his.step:
		"deal":
			_deal(seat, his, now)
		"starts", "gathers", "goes in":
			_lead(seat, his, now)
	return true


## A pause may be for a save. GAMBIT goes on with this record after loading it, by his own rule.
func paused(stopped: bool) -> void:
	for seat: Dictionary in _seats.values():
		if stopped:
			seat.farther.run.erase("pairs")
			for place: Dictionary in seat.farther.run.get("men", {}).values():
				place.n = 0


func give_back(seat: Dictionary) -> void:
	if seat.has("farther") and not seat.farther.run.is_empty():
		_let_go(seat, seat.farther, INF)
	_seats.erase(seat.key)
	seat.erase("farther")


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("farther", {})
	match his.get("step", ""):
		"starts", "gathers":
			return "his first men gather short of flag %s: %d of %d there" % [his.flag.letter, his.there, his.men]
		"goes in":
			return "his first men go in together at flag %s" % his.flag.letter
		"over" when his.has("flag"):
			return "his first men at flag %s in the middle: %s. The flag is %s now" % [his.flag.letter, his.why,
				"his" if his.flag.holder == seat.team else "nobody's" if his.flag.holder < 0 else "the enemy's"]
	return "his first men don't go to the middle together: " + his.why if his.has("why") else ""


## GAMBIT sends his first men off in his first turn, which may come before this part's first second or after it.
func _deal(seat: Dictionary, his: Dictionary, now: float) -> void:
	var cmd: Variant = seat.cmd
	if now > DEAL_S or cmd.net.points == null:
		his.step = "over"
		his.why = "no flags in this match" if cmd.net.points == null else "none sent by 0:45, as beside a player or another bot, or in a loaded match"
		return
	var knows: bool = cmd.war.has_method("_gambit_of")
	var plan: Variant = cmd.war._gambit_of(seat.team) if knows else null
	if knows and plan == null:
		return
	if not knows or not _fits(cmd, plan.get("first_men")):
		his.step = "over"
		his.why = "an update changed how they are sent"
		print("[fubarfor] an update changed how the first men are sent: the middle flag is left to GAMBIT's opening")
		return
	var first: Object = plan.first_men
	if not first.done:
		return
	his.step = "over"
	if first.sent.is_empty():
		his.why = "GAMBIT sends no first men here, as beside a player or another bot"
		return
	var flag: Variant = _middle(seat, first)
	if flag == null:
		his.why = "no flag lies in the middle"
		return
	var ways: Array = first._walks[flag.index]
	var how := "%.0f m for him, %.0f m for the enemy" % ways
	var party: Variant = _squad(first.sent.get(flag.index, 0))
	if party != null and ways[0] <= ways[1]:
		his.flag = flag
		his.why = "%s, so %d race for it as GAMBIT sends them" % [how, party.alive().size()]
		return
	var waits := []
	if party == null:
		party = _largest(seat, first)
		if party == null:
			his.why = "nobody is left to go"
			return
		waits.append(_send(seat, first, party, flag))
		how += ", and GAMBIT sends nobody"
		waits.append_array(_join(seat, first, party, flag.index, ENOUGH))
	else:
		waits.append_array(_join(seat, first, party, flag.index, 1000))
	if waits.is_empty():
		his.why = "nobody near enough to go with the others"
		return
	his.merge({"step": "starts", "squad": party.get_instance_id(), "flag": flag, "until": now + STARTS_S,
		"late": now + ways[0] / SLOWEST, "men": party.alive().size()}, true)
	_seats[seat.key] = seat
	waits.sort()
	_say(seat, now, ("flag %s in the middle: %s. So %d of his first men go there: they gather %.0f m short of it and go in "
		+ "together. Left to squads from the barracks: %s") % [flag.letter, how, his.men, SHORT_OF_M[0], ", ".join(waits)])


## The flag in the middle, or null. If there are several, one with a rich place comes first, then the one that is nearest
## for both sides taken together.
func _middle(seat: Dictionary, first: Object) -> Variant:
	var best: Variant = null
	var least := INF
	for flag: Variant in seat.cmd.net.points.points:
		first.lead(seat.cmd.war, seat.team, flag)
		var ways: Array = first._walks[flag.index]
		if ways.max() > ways.min() * HALF:
			continue
		var far: float = ways[0] + ways[1]
		if not seat.cmd.game.arena.flags.any(func(square: Vector3) -> bool: return _off(square, flag.at) <= RICH_M):
			far += POOR_M
		if far < least:
			least = far
			best = flag
	return best


## The flags that GAMBIT sent men to, the farthest first: the two for his nearest one are on it in a minute.
static func _sent(first: Object) -> Array:
	var flags: Array = first.sent.keys()
	flags.sort_custom(func(a: int, b: int) -> bool: return first._walks[a][0] > first._walks[b][0])
	return flags


## The largest squad that GAMBIT sent to a flag. One that founds a base is needed there.
func _largest(seat: Dictionary, first: Object) -> Variant:
	var best: Variant = null
	for i: int in _sent(first):
		var squad: Variant = _squad(first.sent[i])
		if squad != null and not _founds(seat, squad) and (best == null or squad.alive().size() > best.alive().size()):
			best = squad
	return best


func _founds(seat: Dictionary, squad: Object) -> bool:
	return seat.cmd._stakes.get(seat.team, {}).get("sq") == squad


## This squad goes to that flag instead of its own, in GAMBIT's books too. Returns the letter of its own.
func _send(seat: Dictionary, first: Object, squad: Object, flag: Object) -> String:
	var cmd: Variant = seat.cmd
	var id := squad.get_instance_id()
	var before: int = first.sent.find_key(id)
	if load(SPRINT).run_of(seat.team, id) != null:
		load(SPRINT)._end(cmd.war, seat.team, id, INF)
	_strike_out(seat, first, before)
	first.sent[flag.index] = id
	cmd.war._pickets[seat.team][flag.index] = id
	return cmd.net.points.points[before].letter


## With an empty squad down for a flag, GAMBIT would hold its men for lost and send nobody else for 90 s.
func _strike_out(seat: Dictionary, first: Object, index: int) -> void:
	first.sent.erase(index)
	seat.cmd.war._pickets[seat.team].erase(index)
	load(GRAB)._trips.get(seat.team, {}).erase(index)


## Others go with those for the middle flag until they are enough. Returns the letters of the flags they were meant for.
func _join(seat: Dictionary, first: Object, party: Object, index: int, enough: int) -> Array:
	var cmd: Variant = seat.cmd
	var out := []
	for i: int in _sent(first):
		var pair: Variant = _squad(first.sent[i])
		if i == index or pair == null or party.alive().size() >= enough or _off(pair.centre(), party.centre()) > TOGETHER_M or _founds(seat, pair):
			continue
		for man: Object in pair.alive().duplicate():
			load(SPRINT).lets_go(man.get_instance_id())
			cmd.game.transfer_man(man, party)
		_strike_out(seat, first, i)
		out.append(cmd.net.points.points[i].letter)
	return out


func _lead(seat: Dictionary, his: Dictionary, now: float) -> void:
	var rule: Script = load(SPRINT)
	var squad: Variant = _squad(his.squad)
	var record: Variant = rule.run_of(seat.team, his.squad) if squad != null else null
	if record == null and squad != null and his.step == "starts" and now < his.until:
		return
	if record == null or (his.step != "starts" and not is_same(record, his.run)) \
			or not record.has_all(["short", "men", "flag"]) or record.flag != his.flag.index:
		_over(seat, his, now, "all fell" if squad == null else "GAMBIT leads them on, %d of %d" % [squad.alive().size(), his.men])
		return
	var men: Array = rule._able(squad)
	# GAMBIT leaves two of a squad on an open flag that it passes. They aren't to be called back.
	for id: int in record.men.keys():
		var other: Variant = instance_from_id(id).squad if is_instance_id_valid(id) else null
		if is_instance_valid(other) and other != squad:
			record.men.erase(id)
	if his.step == "starts":
		his.step = "gathers"
		his.run = record
		his.at = _place(seat, squad.centre(), his.flag.at)
		record.men = _around(seat, his.at, men, APART_M)
		rule._orders(record)
	# Short of the flag, and not to go in by GAMBIT's own rule: he would send them as soon as half of them are there.
	record.short = true
	record.hid = false
	record.pairs = rule.PAIRS
	if his.step == "gathers":
		_gathers(seat, his, squad, men, now)
	elif his.flag.holder == seat.team:
		_let_go(seat, his, INF)
		_over(seat, his, now, "it is his, with %d men" % men.size())
	elif now - his.since > IN_S:
		_let_go(seat, his, rule.RING)
		_over(seat, his, now, "not his after %.0f s, GAMBIT leads them on: %d men" % [IN_S, men.size()])
	else:
		_tell(seat, his, squad, men, now)


func _gathers(seat: Dictionary, his: Dictionary, squad: Object, men: Array, now: float) -> void:
	var rule: Script = load(SPRINT)
	his.there = men.filter(func(man: Object) -> bool: return _off(man.body.global_position, his.at) <= GATHERED_M).size()
	if his.there * 4 < men.size() * 3 or men.is_empty():
		his.erase("since")
		if now > his.late:
			_gives_up(seat, his, now, "%d of %d are there, too late to wait for more" % [his.there, men.size()])
		return
	var since: float = his.get_or_add("since", now)
	if his.there < men.size() and now - since < LAGS_S:
		return
	var seen: Array = seat.cmd._pic(seat.team).contact_list()
	var theirs: int = rule.known(seen, his.flag.at, THEIRS_M, LATELY_S)
	if load(PARTY).goes(his.there, theirs, false):
		his.step = "goes in"
		his.since = now
		his.told = {}
		rule._onto(seat.cmd, seat.team, his.run, squad, men, seen)
		his.run.men.merge(_around(seat, his.flag.at, _runners(men), ON_FLAG_M), true)
		_tell(seat, his, squad, men, now)
		_say(seat, now, "flag %s: %d men go in together, %d of them had gathered, he knows of %d of the enemy's there" % [
			his.flag.letter, men.size(), his.there, theirs])
	elif now - since > WAITS_S:
		_gives_up(seat, his, now, "too many there, %d to his %d" % [theirs, his.there])


## Everybody gets his own order for a place: the runners onto the flag, the others by it. First all go on while they see
## nobody, and from cover to cover when they do. For the last stretch the runners don't stop any more, and the others fire.
## By GAMBIT's own order his gunners would run on alone. Whoever has lost his order gets it again.
func _tell(seat: Dictionary, his: Dictionary, squad: Object, men: Array, now: float) -> void:
	# So that the squad's own rules for a fight don't take them back into cover.
	var until: float = seat.cmd._now() + KEEP_S
	squad.set_meta(&"battle_keep", until)
	squad.set_meta(&"battle_deep", until)
	# Nor GAMBIT's rule for men near a flag: it has places of its own for them.
	load(ONTO)._rest["%d:%d" % [seat.team, his.flag.index]] = until
	var kinds: Dictionary = load(BRAIN).OrderKind
	var runners := _runners(men)
	for man: Object in men:
		var place: Variant = his.run.men.get(man.get_instance_id())
		if place == null:
			continue
		# With these used up, GAMBIT's rule doesn't send him in its own way in between.
		place.n = load(SPRINT).SENDS
		var runs: bool = man in runners and _off(man.body.global_position, his.flag.at) <= LAST_M
		var word: Dictionary = his.told.get(man, {"runs": runs, "words": 0, "at": -INF})
		if runs and not word.runs:
			word = {"runs": true, "words": 0, "at": -INF}
		his.told[man] = word
		if (runs or word.words < WORDS) and now - word.at >= AGAIN_S and not (word.words > 0 and _obeys(man, place.at)) and not load(SPRINT)._fetches(man):
			word.words += 1
			word.at = now
			var room: float = load(POSTS).LEASH_ON if place.hand else load(SQUAD).CAPTURE_LEASH
			man.take_order(place.at, _free_cover(place.slot, man), room, true, kinds.MOVE if runs else kinds.ATTACK)
			if not runs:
				man.push_order()


## Those who go onto the flag themselves.
static func _runners(men: Array) -> Array:
	var names: Dictionary = load(SOLDIER).Kind
	var out := men.filter(func(man: Object) -> bool: return not names.find_key(man.body.cls.kind) in GUNNERS)
	return out if out.size() >= RUNNERS else men


## Whether he is at his place, or still has the order to go there.
static func _obeys(man: Object, at: Vector3) -> bool:
	return _off(man.body.global_position, at) <= AT_PLACE_M or (man.order_direct and _off(man.order_at, at) <= AT_PLACE_M)


static func _free_cover(cover: Variant, man: Object) -> Variant:
	return cover if is_instance_valid(cover) and cover.is_valid() and cover.is_free(man.body) else null


## GAMBIT calls such a run off in the same way, and for 90 s he starts none anew.
func _gives_up(seat: Dictionary, his: Dictionary, now: float, why: String) -> void:
	var rule: Script = load(SPRINT)
	rule._rest.get_or_add(seat.team, {})[his.squad] = seat.cmd._now() + rule.REST_S
	_let_go(seat, his, INF)
	_over(seat, his, now, why + ", GAMBIT leads them on")


## Those within `stays` of the flag keep their places, the others are free for GAMBIT's rules.
func _let_go(seat: Dictionary, his: Dictionary, stays: float) -> void:
	var rule: Script = load(SPRINT)
	if is_same(rule.run_of(seat.team, his.squad), his.run):
		rule._end(seat.cmd.war, seat.team, his.squad, stays)
	his.run = {}


func _over(seat: Dictionary, his: Dictionary, now: float, how: String) -> void:
	his.step = "over"
	his.why = how
	his.run = {}
	_seats.erase(seat.key)
	_say(seat, now, "flag %s: %s" % [his.flag.letter, how])


## Short of the flag on their way there, where nobody at the flag can see them. If there is no such place, on the road.
func _place(seat: Dictionary, from: Vector3, flag: Vector3) -> Vector3:
	var map: Variant = seat.cmd.game.map
	var force: Object = seat.cmd.war.force
	var front: Object = force.frontal(seat.team)
	var road: Vector3 = load(POSTS).approach(map, from, flag, SHORT_OF_M[0])
	# Without a road to the flag, that is where they are.
	if _off(road, flag) > SHORT_OF_M[0] * 2.0:
		road = flag + (from - flag).normalized() * SHORT_OF_M[0]
	var way := Vector3(road.x - flag.x, 0.0, road.z - flag.z).normalized()
	for metres in SHORT_OF_M:
		for turn in TURNS:
			var at := flag + way.rotated(Vector3.UP, deg_to_rad(turn)) * metres
			if not map.covers(at):
				continue
			at = force._free(at)
			if not map.sight_clear(flag, at) and front.same_bank(at, road):
				return at
	return road


func _around(seat: Dictionary, at: Vector3, men: Array, apart: float) -> Dictionary:
	var out := {}
	for i in men.size():
		var beside := Vector3(apart * sqrt(i), 0.0, 0.0).rotated(Vector3.UP, 2.4 * i)
		out[men[i].get_instance_id()] = {"at": seat.cmd.war.force._free(at + beside), "slot": null, "hand": false}
	return out


## Whoever is left of this squad, or null.
static func _squad(id: int) -> Variant:
	var squad: Variant = instance_from_id(id) if is_instance_id_valid(id) else null
	return squad if squad != null and not squad.alive().is_empty() else null


## All that it takes, before a man is moved.
static func _fits(cmd: Variant, first: Variant) -> bool:
	return first is Object and first.has_method("lead") and ["done", "sent", "_walks"].all(func(name: String) -> bool: return name in first) \
		and _rules(SPRINT, {"run_of": 2, "lets_go": 1, "known": 4, "_able": 1, "_onto": 6, "_orders": 1, "_end": 4, "_fetches": 1}) \
		and _rules(BRAIN, {"take_order": 5, "push_order": 0}) \
		and _has(BRAIN, "OrderKind", ["MOVE", "ATTACK"]) and _has(SOLDIER, "Kind", ["LMG"]) \
		and load(SQUAD).get("CAPTURE_LEASH") != null and load(POSTS).get("LEASH_ON") != null \
		and _rules(POSTS, {"approach": 4}) and _rules(PARTY, {"goes": 3}) and _rules(GRAB, {}) and _rules(ONTO, {}) \
		and ["PAIRS", "RING", "REST_S", "SENDS", "_rest"].all(func(name: String) -> bool: return load(SPRINT).get(name) != null) \
		and load(GRAB).get("_trips") is Dictionary and load(ONTO).get("_rest") is Dictionary and cmd.war.get("_pickets") is Dictionary and cmd.get("_stakes") is Dictionary \
		and cmd.game.has_method("transfer_man") and "arena" in cmd.game and cmd.game.arena != null \
		and cmd.game.get("map") != null and ["covers", "sight_clear"].all(cmd.game.map.has_method) \
		and cmd.war.get("force") != null and ["frontal", "_free"].all(cmd.war.force.has_method)


## Whether this list of the game's has these names.
static func _has(path: String, list: String, names: Array) -> bool:
	var there: Variant = load(path).get_script_constant_map().get(list) if ResourceLoader.exists(path) else null
	return there is Dictionary and there.has_all(names)


static func _rules(path: String, called: Dictionary) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var has := {}
	for method: Dictionary in load(path).get_script_method_list():
		has[String(method.name)] = method.args.size()
	return called.keys().all(func(name: String) -> bool: return has.get(name, -1) == called[name])


static func _off(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])
