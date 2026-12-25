extends RefCounted
## FUBAR's reserve at his front base. fubarfor.gd, beside this file, runs it every second of the match, inside his
## own turn. What it remembers is in seat.guards.
##
## The game keeps a share of his squads back there, and counts every squad for that, also one or two men left over
## from one. This goes by the squads with three fighting men or more. The log says who is on guard and for what, and
## how many of those called to the reserve ever arrive.
##
## Nobody watches his other bases: SWITCHED_OFF in fubarfor.gd has the game's switch for that. In ten recorded matches
## that watch took seven of his men on average, one or two at a base, too few to make a difference. Of the 51 bases he
## lost there, 20 fell to men on foot and 19 to helicopters. When enemies came on foot, 16 of 22 bases with up to two men
## fell, and 5 of 27 with three or more. fubarfor_alarm.gd and fubarfor_rescue.gd send help when they come.

const BOTS := "res://scripts/logistics/rts_seat.gd"
const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"
const ROSTER := "res://scripts/logistics/general_roster.gd"
const ADAPT := "res://scripts/logistics/general_adapt.gd"

## A squad with fewer fighting men than this is what is left of one.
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
		seat.guards = {"reserve": {}, "called": 0, "came": 0, "lost": {}}
	_set_reserve(seat)
	_count_reserve(seat)
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("guards", {})
	if his.is_empty():
		return ""
	var said := PackedStringArray()
	var on_guard := _on_guard(seat)
	if on_guard != "":
		said.append("on guard: " + on_guard)
	if his.called > 0:
		var lost: Array = his.lost.keys().map(func(why: String) -> String: return "%s %d" % [why, his.lost[why]])
		said.append("squads called to the reserve: %d, arrived %d, lost on the way: %s" % [
			his.called, his.came, ", ".join(lost) if lost else "none"])
	return ", ".join(said)


## The squads on guard now, by what they guard. The game gives them all the same job. The reserve stands at the
## base nearest to the enemy. An operation is a guard on a road, and the rest are in outposts.
func _on_guard(seat: Dictionary) -> String:
	# Squads, men, and squads that have arrived.
	var kinds := {"reserve": [0, 0, 0], "road": [0, 0, 0], "elsewhere": [0, 0, 0]}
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
		if cmd.ops.holds_squad(sq):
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
