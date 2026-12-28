extends RefCounted
## FUBAR presses an advantage. While he is clearly ahead, his free squads go for weakly held flags and bases of the enemy's, and
## his large attack sets out with the men who have come. fubarfor.gd, beside this file, runs it every second of the match, inside
## his own turn. What it remembers is in seat.presses.
##
## In a real match of 27 December 2026, 15:28, he had five flags of seven and 93 to 112 men against some 60 from 14:45 on. GAMBIT
## formed one attack in the next ten minutes. It had gathered four men by 20:00, wanted 20, and set out at 22:14 with eight. Two
## to five enemies held each of the two flags left, and nobody went there. Now target() names one of them, and
## fubarfor_first_attack.gd gathers free squads for it as it does for the middle flag. Whoever guards, digs or fights is not free,
## nor is one of the parties that GAMBIT sends round the edge of the map: those are on their way to a base of the enemy's already.
##
## The more men GAMBIT has, the more of them he wants together before an attack: 24 of 88, 36 of 133. He waits up to 330 s for
## them. In a real match of 27 December 2026, 11:30, FUBAR had four flags of five and twice the enemy's men for fourteen
## minutes. His attack gathered three times and set out once, in the last second, while two to eight enemies held the last flag.
##
## GAMBIT has another rule, for the end of a match: an attack sets out as soon as all of its men are there, or 45 s after the
## first eight, if the odds are even or better as he reckons them. He never uses it while he holds more flags than the enemy. It
## goes by a mark on the attack, and this puts that mark on FUBAR's own. The mark calls nobody, so nothing is left empty for it,
## and the real GAMBIT's attacks stay as they are.
##
## A match is saved only while it is paused. The marks come off when the game stops, and go on again when it goes on.

const FINISH := "res://scripts/logistics/gambit_finish.gd"
const OPEN := "res://scripts/logistics/gambit_open_flag.gd"
const FORCE := "res://scripts/logistics/rts_force.gd"
const FIRST_ATTACK := "user://mods/fubar/fubarfor_first_attack.gd"
const MARK := "finish_on"
## In the mark, so that his own is known from GAMBIT's.
const HIS := "fubar"

## Ahead: so many flags more than the enemy, so many times the men he reckons they have, and no fewer tickets.
const FLAGS := 2
const TIMES := 1.5
## Once ahead he stays it down to this, or the wait would begin anew each time a man falls.
const STILL_TIMES := 1.3
## So many men have to be there, as in GAMBIT's own rule, and so many for each enemy he knows of at the target. In real matches
## attacks with fewer than two men for each defender took one flag in 36.
const MEN := 8
const ODDS := 2.0

## Weakly held: he knows of so many there at most. In all real matches 8 to 11 men took a flag from three or four in 8 of 11 tries.
const WEAK := 4.0
## Of two targets the nearer one, and an enemy more counts like a way longer by so much.
const ENEMY_M := 150.0
## Where an attack of GAMBIT's goes already, nobody else does.
const SAME_M := 120.0
## After so many tries in a row without it he leaves it alone.
const TRIES := 3

var _seats := {}


func run(seat: Dictionary, now: float) -> bool:
	var his: Dictionary = seat.get_or_add("presses", {"off": false, "ahead": false, "marked": [], "told": 0, "went": 0, "why": "not looked yet"})
	var force: Variant = seat.cmd.war.get("force")
	if his.off or force == null:
		return true
	if not _fits(seat.cmd, force):
		his.off = true
		print("[fubarfor] an update changed how GAMBIT ends a match: his attacks wait for as many men as GAMBIT wants")
		return true
	_seats[seat.key] = his
	var count := _count(seat)
	his.ahead = _is_ahead(count, his.ahead)
	his.why = "%s, %d flags to %d and %d men to about %d" % ["ahead" if his.ahead else "not clearly ahead", count.flags, count.their_flags, count.men, roundi(count.their_men)] \
		if not count.is_empty() else "no tickets to go by"
	_look_after(seat, his, now)
	if his.ahead:
		for attack: Dictionary in _gathering(seat, force):
			_may_mark(seat, his, force, attack, count, now)
	return true


## The game stops or goes on. A mark that comes back is the same one, with the time that GAMBIT keeps in it.
func paused(stopped: bool) -> void:
	for his: Dictionary in _seats.values():
		for row: Dictionary in his.marked:
			if stopped and is_same(row.attack.get(MARK), row.mark):
				row.attack.erase(MARK)
			elif not stopped and not row.attack.has(MARK):
				row.attack[MARK] = row.mark


func give_back(seat: Dictionary) -> void:
	for row: Dictionary in seat.get("presses", {}).get("marked", []):
		_unmark(row)
	_seats.erase(seat.key)
	seat.erase("presses")


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("presses", {})
	return "" if his.is_empty() or his.off else "attacks told to go with the men who are there: %d, set out: %d; now: %s" % [his.told, his.went, his.why]


## The flag or base of the enemy's for the free squads, or null. attack is fubarfor_first_attack.gd's book on what it goes for. It
## asks once the flags on his own side and the middle one are his.
static func target(seat: Dictionary, attack: Dictionary, now: float) -> Variant:
	if not _is_on(seat):
		return null
	var cmd: Variant = seat.cmd
	var own: Array = cmd.net.fobs.filter(func(base: Variant) -> bool: return is_instance_valid(base) and base.team == seat.team and base.hp > 0.0).map(
		func(base: Object) -> Vector3: return base.global_position) + [cmd._gate_of(seat.team)]
	var gone_for: Array = cmd.war.force._groups.get(cmd.war.force._k(seat.team), []).map(func(group: Dictionary) -> Vector3: return group.target.at)
	var best: Variant = null
	var least := INF
	for one: Variant in _all_of_theirs(seat):
		var page: Dictionary = attack.book.get(one.letter, {"failed": 0, "next": 0.0, "saw": 0.0, "saw_at": -INF})
		if now < page.next or page.failed >= TRIES or gone_for.any(func(at: Vector3) -> bool: return _off(at, one.at) <= SAME_M):
			continue
		var enemies: float = load(FIRST_ATTACK)._known_of(seat, {"book": {one.letter: page}}, one, now)
		var far: float = own.map(func(at: Vector3) -> float: return _off(at, one.at)).min() + enemies * ENEMY_M
		if enemies <= WEAK and far < least:
			least = far
			best = one
	return best


## Whether those who gather for a farther target go on with that.
static func goes_on(seat: Dictionary, attack: Dictionary) -> bool:
	return why_not(seat, attack) == ""


static func why_not(seat: Dictionary, attack: Dictionary) -> String:
	if not _is_on(seat):
		return "he is no longer clearly ahead"
	return "the middle flag is lost" if attack.middle != null and attack.middle.holder != seat.team else ""


static func _is_on(seat: Dictionary) -> bool:
	var his: Dictionary = seat.get("presses", {})
	return not his.is_empty() and not his.off and his.ahead


## Their flags, and those of their bases that he knows of, without the headquarters.
static func _all_of_theirs(seat: Dictionary) -> Array:
	var cmd: Variant = seat.cmd
	var out: Array = cmd.net.points.points.filter(func(flag: Variant) -> bool: return flag.holder >= 0 and flag.holder != seat.team)
	var picture: Variant = cmd._pic(seat.team)
	for base: Variant in cmd.net.fobs:
		if not is_instance_valid(base) or base.team < 0 or base.team == seat.team or not base.built or base.hp <= 0.0 or base.get("invulnerable") == true or base.get("post") == true:
			continue
		if picture == null or not picture.bases.has(base.get_instance_id()) or cmd.net.is_main_fob(base):
			continue
		out.append(Base.new(base, seat.team))
	return out


## Flags, men and tickets of both sides, by GAMBIT's own count: of the enemy's men he only has a reckoning. {} where a match has
## no tickets, or where several generals share a side.
static func _count(seat: Dictionary) -> Dictionary:
	var cmd: Variant = seat.cmd
	var score: Variant = cmd.net.get("rts_conquest")
	if score == null or score.get("advance") != null or not score.get("tickets") is Array or score.tickets.size() != 2 or seat.team > 1 or cmd.net.split(seat.team):
		return {}
	var all: Array = load(FINISH)._count(cmd, seat.team, cmd._now())
	return {"men": all[0], "their_men": all[1], "flags": all[2], "their_flags": all[3], "tickets": score.tickets[seat.team], "their_tickets": score.tickets[1 - seat.team]}


## With no number for the enemy's men he isn't ahead. With no flag left to take there is nothing to press for.
static func _is_ahead(count: Dictionary, was: bool) -> bool:
	return not count.is_empty() and count.their_men > 0.0 and count.flags - count.their_flags >= FLAGS \
		and count.men >= count.their_men * (STILL_TIMES if was else TIMES) and count.tickets >= count.their_tickets


## His large attacks that still gather. An answer to an enemy attack goes by GAMBIT's own rule.
static func _gathering(seat: Dictionary, force: Object) -> Array:
	return force._groups.get(force._k(seat.team), []).filter(func(attack: Dictionary) -> bool: return _gathers(attack) and attack.get("fist", false) and not attack.has("answer"))


static func _gathers(attack: Dictionary) -> bool:
	return attack.phase == load(FORCE).Phase.FORM


func _may_mark(seat: Dictionary, his: Dictionary, force: Object, attack: Dictionary, count: Dictionary, now: float) -> void:
	if attack.has(MARK):
		return
	var men := _men_there(force, attack)
	var enemies: float = load(OPEN).known(seat.cmd, seat.team, attack.target.at)[1]
	if men < MEN or men < enemies * ODDS:
		return
	var row := {"attack": attack, "mark": {HIS: true}, "since": now, "name": force._tname(attack.target)}
	attack[MARK] = row.mark
	his.marked.append(row)
	his.told += 1
	_say(seat, now, "he is ahead, %d flags to %d and %d men to about %d: his attack on %s goes with the %d men who are there, he knows of %d enemies at it"
		% [count.flags, count.their_flags, count.men, roundi(count.their_men), row.name, men, ceili(enemies)])


## What has become of those with a mark.
func _look_after(seat: Dictionary, his: Dictionary, now: float) -> void:
	var there: Array = seat.cmd.war.force._groups.get(seat.cmd.war.force._k(seat.team), [])
	for row: Dictionary in his.marked.duplicate():
		if not there.any(func(attack: Dictionary) -> bool: return is_same(attack, row.attack)):
			_say(seat, now, "his attack on %s ended before it set out, %.0f s after it was told to go" % [row.name, now - row.since])
		elif not _gathers(row.attack):
			his.went += 1
			_say(seat, now, "his attack on %s has set out, %.0f s after it was told to go, with %d men" % [row.name, now - row.since, _men(row.attack.secs)])
		elif not his.ahead:
			_say(seat, now, "his attack on %s waits for more men again: he is no longer clearly ahead" % row.name)
		elif not row.attack.has(MARK):
			# GAMBIT takes every mark off as long as the enemy's headquarters is his.
			row.attack[MARK] = row.mark
			continue
		elif is_same(row.attack[MARK], row.mark):
			continue
		_unmark(row)
		his.marked.erase(row)


static func _unmark(row: Dictionary) -> void:
	if is_same(row.attack.get(MARK), row.mark):
		row.attack.erase(MARK)


## Those GAMBIT counts as there: of squads with at least half their men at the meeting place, or where it digs in.
static func _men_there(force: Object, attack: Dictionary) -> int:
	return _men(attack.secs.filter(func(squad: Variant) -> bool: return is_instance_valid(squad) and force._sec_here(squad, attack.assembly, attack.get("dig_at", Vector3.INF))))


static func _men(squads: Array) -> int:
	return squads.reduce(func(men: int, squad: Variant) -> int: return men + (squad.alive().size() if is_instance_valid(squad) else 0), 0)


static func _fits(cmd: Variant, force: Object) -> bool:
	if not ResourceLoader.exists(FINISH) or not ResourceLoader.exists(OPEN) or not cmd.net.has_method("split") \
			or not force.get("_groups") is Dictionary or not ["_k", "_sec_here", "_tname"].all(force.has_method):
		return false
	return load(FINISH).get_script_constant_map().get("TAG") == MARK and load(FORCE).get_script_constant_map().get("Phase", {}).has("FORM") \
		and _can(FINISH, {"_count": 3, "opens": 5, "goes": 2, "off_now": 6}) and _can(OPEN, {"known": 3})


static func _can(path: String, called: Dictionary) -> bool:
	var takes := {}
	for method: Dictionary in load(path).get_script_method_list():
		takes[method.name] = method.args.size()
	return called.keys().all(func(method: String) -> bool: return takes.get(method, -1) == called[method])


static func _off(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])


## An enemy base, with all that fubarfor_first_attack.gd asks of a flag. Once it is gone it counts as his: nobody is needed there.
class Base:
	var is_base := true
	var base: Variant
	var at: Vector3
	var letter: String
	var index := -1
	var capture_team := -1
	var capture_t := 0.0
	var holder: int:
		get:
			return _team if is_gone() else base.team

	var _team: int

	func _init(theirs: Object, team: int) -> void:
		base = theirs
		at = theirs.global_position
		letter = "(%.0f, %.0f)" % [at.x, at.z]
		_team = team

	func is_gone() -> bool:
		return not is_instance_valid(base) or base.hp <= 0.0
