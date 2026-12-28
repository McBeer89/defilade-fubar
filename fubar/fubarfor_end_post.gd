extends RefCounted
## An outpost at the end of FUBAR's line of flags, as early as the game allows one: a pit with two machine guns, their two gunners and
## a runner. fubarfor_flanks.gd, beside this file, asks it every second.
##
## GAMBIT founds outposts only after his factory and his first vehicle, and in front of his foremost base. In the real matches of 26
## and 27 December 2026 FUBAR's first one came between 7:35 and 21:05, in the middle at 11:00, and none had stood at 7:00.
##
## The game allows one from 40 to 120 m from a finished forward base, not from the headquarters, and digs a trench between them.
## At 5:00 such a base lay near enough to an end of his line in 10 of 24 matches. There it stands beside or behind the flag, 25 to
## 55 m off, where its two guns see most of the ground before it. It costs 100, each gunner 68, the runner only a recruit: 236 in
## all, where a rifle squad costs 270. Only the site is chosen here. The trench, the runner and the first gunner are GAMBIT's own rules.
## They give an outpost that isn't his foremost only one gunner, so the second is ordered here.
##
## Its guns do nothing to a carrier. They are for the men who get out of one, and for those who come on foot.

const END_GUARD := "user://mods/fubar/fubarfor_end_guard.gd"
const FAIR := "res://scripts/logistics/gambit_fair.gd"
const GATE_POST := "res://scripts/logistics/gambit_gatepost.gd"
const OUTPOST := "res://scripts/logistics/outpost.gd"
const FOUNDS := "res://scripts/logistics/rts_outposts.gd"
const LINK := "res://scripts/logistics/outpost_link.gd"
const POST_LINK := "res://scripts/logistics/gambit_post_link.gd"
const CREW := "res://scripts/logistics/outpost_garrison.gd"
const RUNNERS := "res://scripts/logistics/outpost_runners.gd"
const SETTINGS := "res://scripts/core/rts_settings.gd"
const TOOLS := "res://scripts/ui/command.gd"
const CLOCK := "res://scripts/core/sim_clock.gd"

const FROM_S := 300.0
## GAMBIT's own number for his first one.
const MEN := 14
const MOST := 2
const AGAIN_S := 180.0
## If the ground allows none, or the money isn't there.
const LOOK_S := 20.0
const SPARE := 60.0
const GUNNER := 0
const GUNNERS := 2
## He has a gunner paid for as GAMBIT does, with twice the price in the bank.
const RICH := 2.0

## Where it may stand, off the flag and off the way to the enemy. Up to 110 degrees the mines and tank traps lie 32 m out.
const PLACES_M: Array[float] = [25.0, 35.0, 45.0, 55.0]
const PLACES_DEG: Array[float] = [180.0, 150.0, -150.0, 120.0, -120.0, 90.0, -90.0]
const ROW_M := 32.0
const ROW_DEG := 110.0
const OFF_ROW_M := 14.0
const PLACES_A_SECOND := 4
## Its guns look at the ground so far before the flag, and hit little beyond their reach.
const FACES_M := 20.0
const REACH_M := 80.0
## Each of its two guns stands 50 degrees to the side and turns 58.
const ARC := 108.0
const MARKS_M: Array[float] = [0.0, 16.0, 32.0, 50.0]
const MARKS_DEG: Array[float] = [0.0, 30.0, -30.0, 60.0, -60.0]
## Of the 16 marks.
const LEAST := 6
## One that stands so near to the flag is the flag's, whoever founded it.
const NEAR_M := 75.0

var why := "it is early"
var founded := 0
var _post: Variant = null
var _flag: Variant = null
var _next := 0.0
## The flags that the places below are for, those still to be looked at, and those with a view.
var _flags := []
var _left := []
var _seen := []
var _is_manned := false


static func fits(cmd: Variant) -> bool:
	return [FAIR, GATE_POST, OUTPOST, FOUNDS, LINK, POST_LINK, CREW, RUNNERS, SETTINGS, TOOLS, CLOCK].all(func(path: String) -> bool: return ResourceLoader.exists(path)) \
		and _has(FAIR, "their_gate") and _has(GATE_POST, "line") and _has(LINK, "why_not") and _has(LINK, "feeds") and _has(POST_LINK, "search") \
		and ["count", "have", "can_buy", "price", "buy"].all(func(function: String) -> bool: return _has(CREW, function)) and _has(RUNNERS, "garrison_of") and _has(RUNNERS, "count") \
		and _has(SETTINGS, "cost") and _has(FOUNDS, "_hot") and _has(CLOCK, "ms") and load(OUTPOST).get("live") is Array and load(FOUNDS).get("_last") is Dictionary \
		and _has_all(OUTPOST, ["game", "team", "centre", "fob", "built", "ruin", "link", "runners"]) \
		and load(TOOLS).get("Tool") is Dictionary and load(TOOLS).Tool.has("OUTPOST") and "fobs" in cmd.net and "soldiers" in cmd.game \
		and ["outpost_error", "build_outpost", "call_off_site"].all(cmd.net.has_method)


static func _has_all(path: String, names: Array) -> bool:
	var there: Array = load(path).get_script_property_list().map(func(one: Dictionary) -> String: return one.name)
	return names.all(func(one: String) -> bool: return one in there)


static func _has(path: String, function: String) -> bool:
	return load(path).get_script_method_list().any(func(one: Dictionary) -> bool: return one.name == function)


## ends are the outermost flags he holds, guarded the flag where the rocket team stays or null. What there is to say, or "".
func step(seat: Dictionary, ends: Array, guarded: Variant, now: float) -> String:
	var cmd: Variant = seat.cmd
	var team: int = seat.team
	if _post != null:
		if _stands(cmd, team, _post):
			return _mans(cmd, team)
		_post = null
		_next = now + AGAIN_S
		return "the outpost at flag %s is lost" % _flag.letter
	if now < FROM_S or now < _next:
		return ""
	var flags: Array = load(END_GUARD)._on_his_half(cmd, team, ends)
	if guarded != null and flags.any(func(flag: Variant) -> bool: return is_same(flag, guarded)):
		flags.sort_custom(func(a: Variant, b: Variant) -> bool: return is_same(a, guarded) and not is_same(b, guarded))
	if flags.is_empty():
		why = "no end of his line lies on his own half"
		return ""
	for flag: Variant in flags:
		var there: Array = load(OUTPOST).live.filter(func(post: Variant) -> bool: return _stands(cmd, team, post) and _off(post.centre, flag.at) <= NEAR_M)
		if not there.is_empty():
			_post = there[0]
			_flag = flag
			_is_manned = false
			return "his outpost at (%.0f, %.0f) is the one for flag %s, the end of his line" % [_post.centre.x, _post.centre.z, flag.letter]
	if founded >= MOST:
		why = "he has founded %d" % founded
		return ""
	if load(OUTPOST).live.any(func(post: Variant) -> bool: return _stands(cmd, team, post) and not post.built):
		why = "another one is still being built"
		return ""
	var men: int = cmd.game.soldiers.filter(func(man: Variant) -> bool: return is_instance_valid(man) and man.team == team and not man.dead).size()
	if men < MEN:
		why = "he has %d men, of %d" % [men, MEN]
		return ""
	return _looks(cmd, team, flags, now)


func line() -> String:
	if _post == null:
		return "no outpost at the end of his line: %s" % why
	return "an outpost at flag %s, %s" % [_flag.letter, "still being built" if not _post.built or _post.runners == null else "gunners: %d of %d, runners: %d" % [
		_post.runners.garrison_of().have(GUNNER), GUNNERS, _post.runners.count()]]


## A few places a second, for each asks the engine for up to 16 lines of sight. Then the best one that the game digs a trench to.
func _looks(cmd: Variant, team: int, flags: Array, now: float) -> String:
	if flags != _flags:
		_flags = flags
		_left.clear()
		_seen.clear()
	if _left.is_empty() and _seen.is_empty():
		for flag: Variant in flags:
			for base: Variant in cmd.net.fobs:
				if is_instance_valid(base) and base.team == team and load(LINK).feeds(base):
					for metres in PLACES_M:
						for turn in PLACES_DEG:
							if absf(turn) > ROW_DEG or absf(metres - ROW_M) >= OFF_ROW_M:
								_left.append([flag, base, metres, turn])
		_left = _left.filter(func(one: Array) -> bool: return _allows(cmd, team, one[1], _at(cmd, team, one[0], one[2], one[3])))
		if _left.is_empty():
			why = "the game allows none there: none of his forward bases is 40 to 120 m from a free place beside such a flag"
			_next = now + LOOK_S
			return ""
	for i in mini(PLACES_A_SECOND, _left.size()):
		var one: Array = _left.pop_front()
		var at := _at(cmd, team, one[0], one[2], one[3])
		var front := (_flat(_at(cmd, team, one[0], FACES_M, 0.0)) - _flat(at)).normalized()
		var sees := _sees(cmd, team, one[0], at, front)
		if sees >= LEAST:
			_seen.append({"flag": one[0], "base": one[1], "at": at, "front": front, "sees": sees, "turn": flags.find(one[0]) * 1000 + _seen.size()})
	if not _left.is_empty():
		return ""
	# The first flag first, whatever the other one offers.
	_seen.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.turn / 1000 < b.turn / 1000 if a.turn / 1000 != b.turn / 1000 else a.sees > b.sees or a.sees == b.sees and a.turn < b.turn)
	if _seen.is_empty():
		why = "none of the places there has a view"
		_next = now + LOOK_S
		return ""
	var price: float = load(SETTINGS).cost(load(TOOLS).Tool.OUTPOST)
	if cmd.net.balance(team) < price + SPARE:
		why = "the money isn't there"
		return ""
	var best: Dictionary = _seen.pop_front()
	if best.flag.holder != team or not is_instance_valid(best.base) or not _allows(cmd, team, best.base, best.at):
		return ""
	var way: Variant = load(POST_LINK).search(cmd.game, best.at, best.front, best.base)
	if not way.ok:
		why = "the game finds no way for its trench"
		_next = now + LOOK_S if _seen.is_empty() else now
		return ""
	return _founds(cmd, team, best, way, now)


func _founds(cmd: Variant, team: int, best: Dictionary, way: Variant, now: float) -> String:
	var made: Variant = cmd.net.build_outpost(best.at, team, best.front, best.base, way)
	_left.clear()
	_seen.clear()
	if made == null or made.outpost == null:
		why = "the game refused it"
		_next = now + LOOK_S
		return ""
	if made.outpost.link == null:
		# Without its trench nobody comes to man it. The game pays the price back.
		cmd.net.call_off_site(made)
		why = "its trench did not go down"
		_next = now + LOOK_S
		return ""
	# GAMBIT doesn't found one of his own for 45 s after that.
	load(FOUNDS)._last[team] = load(CLOCK).ms()
	founded += 1
	_post = made.outpost
	_flag = best.flag
	_is_manned = false
	return "an outpost at flag %s, the end of his line, at (%.0f, %.0f), %.0f m from the flag and %.0f m from his base" % [best.flag.letter, best.at.x, best.at.z,
		_off(best.at, best.flag.at), _off(best.at, best.base.global_position)]


## The second gunner, and the first if GAMBIT didn't. What there is to say, or "".
func _mans(cmd: Variant, team: int) -> String:
	if not _post.built or _post.runners == null:
		return ""
	var crew: Variant = _post.runners.garrison_of()
	if crew == null:
		return ""
	if crew.count(GUNNER) < GUNNERS and crew.can_buy(GUNNER) == "" and cmd.net.balance(team) >= crew.price(GUNNER) * RICH:
		crew.buy(GUNNER)
	if _is_manned or crew.have(GUNNER) < GUNNERS:
		return ""
	_is_manned = true
	return "the outpost at flag %s stands, with %d gunners" % [_flag.letter, GUNNERS]


static func _stands(cmd: Variant, team: int, post: Variant) -> bool:
	return post != null and is_same(post.game, cmd.game) and post.team == team and not post.ruin and is_instance_valid(post.fob) and post.fob.hp > 0.0


## With an enemy within 45 m of the place the game's generals found none. GAMBIT's rule for gun posts, nobody seen within 140 m of the flag
## for 12 s, is too much here: in a staged match he founded none by it up to 12:33, and one at 5:08 without it.
static func _allows(cmd: Variant, team: int, base: Variant, at: Vector3) -> bool:
	return load(LINK).why_not(cmd.game, at, team, base) == "" and cmd.net.outpost_error(at, team) == "" and not load(FOUNDS)._hot(cmd.game, team, at)


## How many marks on the ground before the flag its guns see and reach. The flag itself counts once.
static func _sees(cmd: Variant, team: int, flag: Variant, at: Vector3, front: Vector2) -> int:
	var out := 0
	for metres in MARKS_M:
		for turn in MARKS_DEG if metres > 0.0 else [0.0]:
			var mark := _at(cmd, team, flag, metres, turn)
			var way := _flat(mark) - _flat(at)
			out += int(way.length() <= REACH_M and absf(rad_to_deg(way.angle_to(front))) <= ARC and load(GATE_POST).line(cmd.game, at, mark))
	return out


## So far from the flag, and so many degrees off the way from there to the enemy's gate.
static func _at(cmd: Variant, team: int, flag: Variant, metres: float, degrees: float) -> Vector3:
	var off := (_flat(load(FAIR).their_gate(cmd, team)) - _flat(flag.at)).normalized().rotated(deg_to_rad(degrees)) * metres
	return Vector3(flag.at.x + off.x, 0, flag.at.z + off.y)


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


static func _off(a: Vector3, b: Vector3) -> float:
	return _flat(a).distance_to(_flat(b))
