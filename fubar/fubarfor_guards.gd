extends RefCounted
## Guards for FUBAR's bases. fubarfor.gd, beside this file, runs it every second of the match,
## inside his own turn. What it remembers is in seat.guards.
##
## The game posts a squad at a finished base with fewer than 3 men there, or fewer than 8 when he
## knows of an enemy near. But it counts everyone, also medics, porters and mortar men. In one
## match two medics, two mortar men and a porter passed for the guard of a base with no fighting
## man in it, and 9 enemies walked in.
##
## The game goes on posting the squad it remembers for a base. So where the crew hides that a base
## is short, this has it remember the nearest squad with nothing better to do. The game posts that
## squad in its next turn, within its own limits: a third of his squads, and never the last one left.
##
## Often there is no such squad: attacks, flags and digging choose first. The log says how often.

const BOTS := "res://scripts/logistics/rts_seat.gd"
const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const WATCH := "res://scripts/logistics/exp_base_watch.gd"
const DEM := "res://scripts/logistics/dem_general.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"
const ROSTER := "res://scripts/logistics/general_roster.gd"
const ADAPT := "res://scripts/logistics/general_adapt.gd"

## The game posts no smaller squad.
const LEAST := 3
## The game sends its guards to a trench up to 34 m from the base, or else 60 m out in front of it.
const BASE_M := 70.0
## The share of his squads that the game keeps back as a reserve at his front base, and what it is
## unless he has a number of his own. Against someone who attacks early the game makes it larger.
const RESERVE := "ai_reserve"
const USUAL := 0.15
const RUSHED := 1.5


func run(seat: Dictionary, _now: float) -> bool:
	if not seat.has("guards"):
		seat.guards = {"looks": 0, "short": 0, "hidden": 0, "nobody": 0, "sent": 0, "asked": {},
			"reserve": {}, "called": 0, "came": 0, "lost": {}}
	var cmd: Variant = seat.cmd
	_set_reserve(seat)
	# As in the game: no guards before he knows of any enemy.
	if not cmd.war._enemy_force_seen(seat.team):
		return true
	var watch: Script = load(WATCH)
	var kept: Dictionary = watch._keep.get_or_add(seat.team, {})
	_count_sent(seat, kept)
	_count_reserve(seat)
	var army: Array = cmd.game.soldiers.filter(func(s: Variant) -> bool: return _owns(seat, s) and not s.dead)
	for base: Variant in cmd.net.fobs:
		if not _owns(seat, base) or not base.built or base.hp <= 0.0:
			continue
		var at: Vector3 = base.global_position
		var men := army.filter(func(s: Variant) -> bool: return _off(s.global_position, at) <= watch.REACH)
		var threat: float = cmd.threat_at(cmd.intel(seat.team), at, watch.THREAT_R)
		var need: int = load(DEM).watch_men(seat.team, watch.MEN_AT, threat)
		seat.guards.looks += 1
		if men.filter(_fights).size() >= need:
			continue
		seat.guards.short += 1
		var id: int = base.get_instance_id()
		if men.size() < need or kept.has(id):
			continue
		seat.guards.hidden += 1
		var sq: Variant = _spare_squad(seat, at, kept)
		if sq == null:
			seat.guards.nobody += 1
			continue
		kept[id] = sq.get_instance_id()
		seat.guards.asked[id] = kept[id]
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("guards", {})
	if his.is_empty():
		return ""
	var said := PackedStringArray()
	if his.short > 0:
		var part := func(n: int) -> int: return roundi(100.0 * n / his.looks)
		said.append("bases short of fighting men: %d%% (crew hid it %d%%, with no squad to spare %d%%), guards sent: %d" % [
			part.call(his.short), part.call(his.hidden), part.call(his.nobody), his.sent])
	var on_guard := _on_guard(seat)
	if on_guard != "":
		said.append("on guard: " + on_guard)
	if his.called > 0:
		var lost: Array = his.lost.keys().map(func(why: String) -> String: return "%s %d" % [why, his.lost[why]])
		said.append("squads called to the reserve: %d, arrived %d, lost on the way: %s" % [
			his.called, his.came, ", ".join(lost) if lost else "none"])
	return ", ".join(said)


## The squads on guard now, by what they guard. The game gives them all the same job. One squad may
## watch a base that is short of men. The reserve is on top of that, and stands at the base nearest
## to the enemy. An operation is a guard on a road, and the rest are in outposts.
func _on_guard(seat: Dictionary) -> String:
	# Squads, men, and squads that have arrived.
	var kinds := {"watch": [0, 0, 0], "reserve": [0, 0, 0], "road": [0, 0, 0], "elsewhere": [0, 0, 0]}
	var guards := _guards(seat)
	for id: int in guards:
		var sq: Variant = instance_from_id(id)
		var its: Array = kinds[guards[id]]
		its[0] += 1
		its[1] += sq.alive().size()
		its[2] += int(_is_there(seat, sq))
	var said := PackedStringArray()
	for kind: String in kinds:
		if kinds[kind][0] > 0:
			said.append("%s %d (%d men, %d there)" % [kind, kinds[kind][0], kinds[kind][1], kinds[kind][2]])
	return ", ".join(said)


## His squads on guard, and for what.
func _guards(seat: Dictionary) -> Dictionary:
	var cmd: Variant = seat.cmd
	var watches: Array = load(WATCH)._keep.get(seat.team, {}).values()
	var bases: Array = cmd.net.fobs.filter(func(base: Variant) -> bool: return _owns(seat, base))
	var out := {}
	for sq: Variant in cmd.game.squads:
		if not _owns(seat, sq) or sq.alive().is_empty():
			continue
		var id: int = sq.get_instance_id()
		var job: Dictionary = cmd._plan.get(id, {})
		if job.get("task", -1) != load(COMMANDER).Task.GARRISON:
			continue
		var at: Vector3 = job.get("at", Vector3.INF)
		out[id] = "elsewhere"
		if watches.has(id):
			out[id] = "watch"
		elif cmd.ops.holds_squad(sq):
			out[id] = "road"
		elif bases.any(func(base: Variant) -> bool: return _off(base.global_position, at) <= BASE_M):
			out[id] = "reserve"
	return out


func _is_there(seat: Dictionary, sq: Variant) -> bool:
	return _off(sq.centre(), seat.cmd._plan[sq.get_instance_id()].get("at", Vector3.INF)) <= BASE_M


## For the log: how many squads the reserve calls, how many arrive, and what the others do instead.
## In two matches there were seldom more than three men at his front base, however many had the job.
func _count_reserve(seat: Dictionary) -> void:
	var his: Dictionary = seat.guards
	var guards := _guards(seat)
	for id: int in guards:
		if guards[id] != "reserve":
			continue
		if not his.reserve.has(id):
			his.called += 1
			his.reserve[id] = false
		if not his.reserve[id] and _is_there(seat, instance_from_id(id)):
			his.came += 1
			his.reserve[id] = true
	for id: int in his.reserve.keys():
		if guards.get(id, "") == "reserve":
			continue
		if not his.reserve[id]:
			var why := _instead(seat, id, guards)
			his.lost[why] = his.lost.get(why, 0) + 1
		his.reserve.erase(id)


func _instead(seat: Dictionary, id: int, guards: Dictionary) -> String:
	var sq: Variant = instance_from_id(id)
	if not is_instance_valid(sq) or sq.alive().is_empty():
		return "dead"
	if seat.cmd.war.force.holds_section(sq):
		return "attack"
	if guards.has(id):
		return guards[id]
	var job: Variant = load(COMMANDER).Task.find_key(seat.cmd._plan.get(id, {}).get("task", -1))
	return "no job" if job == null else job.to_lower()


## DEM corrects it again when the seat goes back to him.
func give_back(seat: Dictionary) -> void:
	load(ADAPT)._st.get(seat.team, {}).get("base", {}).erase(RESERVE)


## The game takes the share from all his squads, and one or two men left over from a squad count as
## one. In one match he had 30 to 40 squads, but only 13 to 18 with three men or more. So here it is
## taken from those alone. It is at least one squad if the game would keep any, and never more than
## the game would. He plans his attacks with the rest of his strength, so they get larger too.
##
## DEM corrects the number every 20 s, and for that one turn he would call more squads back. A yes
## or no is left alone there, so he finds a no.
func _set_reserve(seat: Dictionary) -> void:
	var cmd: Variant = seat.cmd
	var share: float = seat.entry.dials.get(RESERVE, USUAL)
	var opponent: Variant = cmd.opponents.get(seat.team)
	if opponent != null and opponent.has("RUSHER"):
		share *= RUSHED
	var squads: Array = cmd._my_squads(seat.team)
	var real := squads.filter(func(sq: Variant) -> bool:
		return sq.alive().filter(func(man: Variant) -> bool:
			return is_instance_valid(man.body) and _fights(man.body)).size() >= LEAST).size()
	var kept := maxi(int(share * real), 1)
	# The game rounds down, so half a squad more keeps it clear of the next lower number.
	load(ROSTER)._sheet[seat.key][RESERVE] = minf(share, (kept + 0.5) / maxi(squads.size(), 1))
	var corrects: Dictionary = load(ADAPT)._st.get(seat.team, {})
	if corrects.has("base"):
		corrects.base[RESERVE] = false


## The nearest squad the game could post: one digging or waiting at the front, calm, and not yet
## the guard of another base. The game picks its squad for the digging and those that build a base
## earlier, so it would refuse them here.
func _spare_squad(seat: Dictionary, at: Vector3, kept: Dictionary) -> Variant:
	var cmd: Variant = seat.cmd
	var tasks: Dictionary = load(COMMANDER).Task
	var nearest: float = load(WATCH).FAR
	var best: Variant = null
	for sq: Variant in cmd.war._loose(cmd._my_squads(seat.team)):
		var id: int = sq.get_instance_id()
		if cmd._plan.get(id, {}).get("task", -1) not in [tasks.SCREEN, tasks.DIG] or kept.values().has(id) \
				or sq == cmd.war._work_party.get(seat.team) or cmd.war._pad_crew.values().has(sq) \
				or sq.in_contact() or (cmd.mounted != null and cmd.mounted.held(seat.team).has(sq)) \
				or sq.alive().filter(func(man: Variant) -> bool: return _fights(man.body)).size() < LEAST:
			continue
		var off: float = sq.centre().distance_to(at)
		if off < nearest:
			nearest = off
			best = sq
	return best


## For the log: the squads asked for that the game has posted since. One it dropped can be asked again.
func _count_sent(seat: Dictionary, kept: Dictionary) -> void:
	var asked: Dictionary = seat.guards.asked
	for id: int in asked.keys():
		var posted: bool = seat.cmd._plan.get(asked[id], {}).get("task", -1) == load(COMMANDER).Task.GARRISON
		if kept.get(id, 0) != asked[id]:
			asked.erase(id)
		elif posted:
			seat.guards.sent += 1
			asked.erase(id)


## Whether he counts as a guard. The others have work of their own.
func _fights(soldier: Variant) -> bool:
	var kinds: Dictionary = load(SOLDIER).Kind
	return soldier.cls != null and soldier.cls.kind not in [kinds.MEDEVAC, kinds.PORTER, kinds.MORTAR,
		kinds.MORTAR_AMMO, kinds.DRONE, kinds.ENGINEER, kinds.CREW, kinds.MANPADS]


## As the game measures it here: on the map, without the height.
func _off(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _owns(seat: Dictionary, o: Variant) -> bool:
	return is_instance_valid(o) and o.team == seat.team \
		and (seat.force < 0 or load(BOTS).seat_of(o) == seat.force)
