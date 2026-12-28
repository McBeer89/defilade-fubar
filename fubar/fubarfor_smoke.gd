extends RefCounted
## His men run from the red smoke that marks a guided bomb, and go on with what they were doing when it has fallen.
## fubarfor.gd, beside this file, runs it every second of the match, inside his own turn. What it remembers is in
## seat.smoke.
##
## The smoke goes up 20 to 25 s before the bomb falls, for everybody to see. Nobody in the open lives within 34 m of
## it, and it hurts as far as 76 m. In the match of 25 December, 23:00, GAMBIT dropped two. Six and twelve of his men
## were within 30 m of the smoke, stayed there, and twelve went down. On paper nearly all could have walked away.
##
## GAMBIT's own men run, and the game's rule for that takes any general. So this part asks it, for his men: those who
## see the smoke and stand within 76 m go 85 m away from it, vehicles from 58 m to 66 m. Men in a trench or a building
## stay. After an update that rule may be gone or work in another way. Then this part says so once and leaves his men
## alone.
##
## The rule leaves squads with the mark HELD alone. His storming parties have it, and GAMBIT's second bomb fell on an
## attack. So their mark is off while the rule looks. fubarfor_assault.gd goes on giving its orders all the while, so
## this part has to come after it. Once the bomb has fallen the men follow those again.
##
## The rule sends whole squads as well, and doesn't know what they were to do before. The general gives them something
## new only at his next round, and that can take longer than a minute. So this part hands each its old job back.
##
## The game saves in a pause, and the rule's memory goes into the save. So when the game stops this part has the rule let
## his men go, and nothing of it is in a saved match. A second after the game goes on they run again.
##
## The rule has one memory for a whole side. On a side with several seats it also holds the men of a GAMBIT beside him.
## Whose men the rule sends hangs on whose turn it is, and he touches only his own.

const BOTS := "res://scripts/logistics/rts_seat.gd"
const RULE := "res://scripts/logistics/gambit_red_smoke.gd"
const BOMBS := "res://scripts/logistics/jdam_strike.gd"

const HELD := &"stage_hold"
## fubarfor_assault.gd puts this one on the squads that it leads.
const STORMS := &"fubar_assault"

## The bomb's reach in the open, only for his lines.
const DEADLY := 34.0
const HURTS := 76.0
## A squad whose middle is farther from the smoke than this has nobody in the rule's reach, or it is scattered.
const NEAR_M := 150.0
## Two marks this near each other are one.
const SAME := 1.0
## So long after the bomb he counts who fell. Men go on falling for a moment.
const COUNT_S := 3.0

## His seats, for paused().
var _seats := {}


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("smoke"):
		var wrong := _changed()
		seat.smoke = {"asks": wrong == "", "marks": [], "jobs": {}, "bombs": 0, "ran": 0, "out": 0, "fell": 0}
		if wrong == "":
			_seats[seat.key] = seat
		else:
			_say(seat, now, "his men won't run from red smoke: %s" % wrong)
	if not seat.smoke.asks:
		return true
	var rule: Script = load(RULE)
	var live: Array = rule.marks(load(BOMBS)._reds)
	if live.is_empty() and seat.smoke.marks.is_empty() and not rule._mem.has(seat.team):
		return true
	var storming: Array = seat.cmd.game.squads.filter(func(sq: Variant) -> bool:
		return _owns(seat, sq) and sq.has_meta(HELD) and sq.has_meta(STORMS))
	for sq: Variant in storming:
		sq.remove_meta(HELD)
	var jobs := _jobs(seat, live)
	rule.act(seat.cmd, seat.team, live)
	for sq: Variant in storming:
		sq.set_meta(HELD, true)
	_give_jobs_back(seat, jobs, rule._mem.get(seat.team, {}).get("to", {}))
	_follow(seat, now, rule._mem.get(seat.team, {}))
	return true


func line(seat: Dictionary) -> String:
	var smoke: Dictionary = seat.get("smoke", {})
	if smoke.get("bombs", 0) == 0:
		return ""
	return "bombs on red smoke near his men: %d, men who ran from it: %d, out of its reach in time: %d, down: %d" % [
		smoke.bombs, smoke.ran, smoke.out, smoke.fell]


func paused(stopped: bool) -> void:
	for seat: Dictionary in _seats.values():
		if stopped and is_instance_valid(seat.cmd):
			# In a pause it is nobody's turn. With two GAMBITs beside him each seat has a memory of its own, and his is
			# only there in his.
			load(BOTS).begin(seat.cmd)
			_let_go(seat)
			load(BOTS).end()


## Whoever takes over may not have this rule, and nobody would call these men back. When he stops before his first
## second, the list still has this seat from the match before.
func give_back(seat: Dictionary) -> void:
	if _seats.erase(seat.key) and seat.has("smoke"):
		_let_go(seat)
	seat.erase("smoke")


## As the rule does it when no bomb is coming any more: a guard gets his post back, and the second man of a mortar goes
## with the first. It would remember them for another 12 s.
func _let_go(seat: Dictionary) -> void:
	var rule: Script = load(RULE)
	_jobs(seat, [])
	if rule._mem.has(seat.team):
		var kept: Dictionary = rule._mem[seat.team]
		var his: Dictionary = kept.duplicate()
		his.merge({"marks": [], "men": {}, "to": {}}, true)
		for id: int in kept.men.keys():
			var man: Variant = _alive(id)
			if man == null or not is_instance_valid(man.body) or _owns(seat, man.body):
				his.men[id] = kept.men[id]
				kept.men.erase(id)
		for id: int in kept.to.keys():
			var one: Variant = _alive(id)
			if one == null or _owns(seat, one):
				kept.to.erase(id)
		rule._mem[seat.team] = his
		rule.act(seat.cmd, seat.team, [])
		rule._mem.erase(seat.team)
		if not kept.men.is_empty() or not kept.to.is_empty():
			# A GAMBIT beside him has its men in there.
			rule._mem[seat.team] = kept
	_give_jobs_back(seat, seat.smoke.jobs, {})


## What this part needs of the game's rule, in words for the log if something is missing.
static func _changed() -> String:
	for path: String in [RULE, BOMBS]:
		if not ResourceLoader.exists(path):
			return "the game has no %s any more" % path.get_file()
	var rule: Script = load(RULE)
	var asked := {}
	for method: Dictionary in rule.get_script_method_list():
		asked[method.name] = method.args.size()
	if asked.get("act", -1) != 3 or asked.get("marks", -1) != 1 or not rule.get(&"_mem") is Dictionary:
		return "the game's rule for it has changed"
	return "" if load(BOMBS).get(&"_reds") is Array else "the game marks its bombs in another way"


## What each squad near a smoke is to do but for the rule: number -> its old job, and the one that it has from the rule.
## One with another plan since has a new job from the general, and that takes the old one's place. fubarfor_assault.gd
## says only where to go, so there only what has changed does.
func _jobs(seat: Dictionary, live: Array) -> Dictionary:
	var jobs: Dictionary = seat.smoke.jobs
	for sq: Variant in seat.cmd._my_squads(seat.team):
		var id: int = sq.get_instance_id()
		var job := _job(seat, sq)
		if jobs.has(id):
			var told: Dictionary = jobs[id].told
			if job.plan != told.plan:
				jobs[id].old = job
			elif _flat(sq.cmd_at, told.cmd_at) >= SAME:
				for what: String in job:
					if job[what] != told[what]:
						jobs[id].old[what] = job[what]
		elif live.any(func(at: Vector3) -> bool: return _flat(at, sq.centre()) < NEAR_M):
			jobs[id] = {"old": job, "told": {}}
	return jobs


func _job(seat: Dictionary, sq: Variant) -> Dictionary:
	return {"cmd": sq.cmd, "cmd_at": sq.cmd_at, "objective": sq.objective, "plan": seat.cmd._plan.get(sq.get_instance_id())}


## `sent` has the squads that the rule sends away now. One that it has let go gets its old job back.
func _give_jobs_back(seat: Dictionary, jobs: Dictionary, sent: Dictionary) -> void:
	for id: int in jobs.keys():
		var sq: Variant = _alive(id)
		if sq != null and sent.has(id):
			jobs[id].told = _job(seat, sq)
			continue
		var old: Dictionary = jobs[id].old
		var went: bool = not jobs[id].told.is_empty()
		jobs.erase(id)
		if sq == null or not went:
			continue
		sq.cmd = old.cmd
		sq.cmd_at = old.cmd_at
		sq.objective = old.objective
		if old.plan == null:
			seat.cmd._plan.erase(id)
		else:
			seat.cmd._plan[id] = old.plan


## What becomes of each bomb, for the log: who ran, how far they got, and who fell all the same.
func _follow(seat: Dictionary, now: float, kept: Dictionary) -> void:
	var smoke: Dictionary = seat.smoke
	for row: Dictionary in kept.get("marks", []):
		var mark: Dictionary = {}
		for known: Dictionary in smoke.marks:
			if _flat(known.at, row.at) <= SAME:
				mark = known
		if mark.is_empty():
			mark = {"at": row.at, "since": now, "said": false, "vehicles": 0, "ran": {}, "stayed": {}}
			smoke.marks.append(mark)
		mark.seen = now
		mark.vehicles = maxi(mark.vehicles, seat.cmd.game.vehicles.filter(func(v: Variant) -> bool:
			var sent: Dictionary = kept.to.get(v.get_instance_id(), {}) if _owns(seat, v) else {}
			return not sent.is_empty() and _flat(sent.mark, row.at) <= SAME).size())
		_measure(seat, mark, kept.men)
		if not mark.said and mark.ran.size() + mark.vehicles > 0:
			mark.said = true
			_say(seat, now, "red smoke at %d,%d: %d of his men and %d vehicles go away from it, %d stay under cover" % [
				mark.at.x, mark.at.z, mark.ran.size(), mark.vehicles, row.stay])
	for mark: Dictionary in smoke.marks.duplicate():
		if now - mark.seen >= COUNT_S:
			smoke.marks.erase(mark)
			_count(seat, now, mark)


## How far from the smoke each of them is now. The last look is at most a second before the bomb falls.
func _measure(seat: Dictionary, mark: Dictionary, sent: Dictionary) -> void:
	for body: Variant in seat.cmd.game.soldiers:
		if not _owns(seat, body) or not is_instance_valid(body.brain) or body.dead or body.downed:
			continue
		var id: int = body.brain.get_instance_id()
		var off := _flat(body.global_position, mark.at)
		if mark.ran.has(id) or (sent.has(id) and _flat(sent[id].mark, mark.at) <= SAME):
			mark.ran[id] = off
			mark.stayed.erase(id)
		elif off < HURTS:
			mark.stayed[id] = off


func _count(seat: Dictionary, now: float, mark: Dictionary) -> void:
	if mark.ran.size() + mark.vehicles + mark.stayed.size() == 0:
		return
	var past: Array = [DEADLY, HURTS].map(func(r: float) -> int:
		return mark.ran.values().filter(func(off: float) -> bool: return off >= r).size())
	var fell: Array = [mark.ran, mark.stayed].map(func(who: Dictionary) -> int: return who.keys().filter(_is_down).size())
	seat.smoke.bombs += 1
	seat.smoke.ran += mark.ran.size()
	seat.smoke.out += past[1]
	seat.smoke.fell += fell[0] + fell[1]
	_say(seat, now, ("the bomb on the red smoke at %d,%d, %d s after he saw it: of %d men who ran %d were past %d m and " \
		+ "%d past %d m. Down: %d of them, and %d of %d others within %d m") % [mark.at.x, mark.at.z, mark.seen - mark.since,
		mark.ran.size(), past[0], DEADLY, past[1], HURTS, fell[0], fell[1], mark.stayed.size(), HURTS])


static func _alive(id: int) -> Variant:
	return instance_from_id(id) if is_instance_id_valid(id) else null


static func _is_down(id: int) -> bool:
	var man: Variant = _alive(id)
	return man == null or not is_instance_valid(man.body) or man.body.dead or man.body.downed


func _owns(seat: Dictionary, o: Variant) -> bool:
	return is_instance_valid(o) and o.team == seat.team \
		and (seat.force < 0 or load(BOTS).seat_of(o) == seat.force)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])
