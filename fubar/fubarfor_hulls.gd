extends RefCounted
## A carrier or tank of FUBAR's comes to a base of his that is attacked, or that he is taking back. fubarfor_home.gd, beside
## this file, calls it. fubarfor_bases.gd takes it out again at a pause.
##
## A base falls in 30 s, and a man on foot makes 120 m in that time. A carrier makes 200 m, and it shoots from 100 m off and
## more. Only men stop the clock, but it can shoot those who stand on the base. In two of a player's matches of 26 December
## 2026 he lost five forward bases, and 40 s before they fell he had a carrier or tank within 325 m of three of them.
##
## GAMBIT has an errand for single vehicles (gambit_orders.gd). None of his other rules touches one that is on it. It gives
## none that is in an attack that has set off, and none with men aboard gets one here. One that an attack still waits for
## comes to a base that is attacked, but not to one that he is taking back.

const HUNTER := "res://scripts/logistics/gambit_hunter.gd"
## So far from the base one may be. It stops so far short of the base, as GAMBIT's do, out of reach of rocket men there. One
## that is nearer already stays. A tank may be farther off, for a base in the middle is often fought for over minutes: in a player's
## match of 27 December 2026, 14:02, a whole 2A7V stood 555 m from his while it was attacked, and before that a T-90 there kept
## it away.
const FAR_M := 450.0
const TANK_FAR_M := 700.0
const CARRIER_M := 80.0
const TANK_M := 105.0
## So many are on such an errand at the same time, one for each base.
const MOST := 2
## No errand to where a tank or missile team he has seen in this time can hit it.
const KNOWN_S := 60.0
## One that is there leaves when such a tank or team was seen so lately.
const DANGER_S := 15.0
## None goes that has less of its strength, and with less than the second it is free again.
const FIT := 0.6
## A tank goes against one tank, with so much of its strength, and stays there with this much. No more than one, and not
## against a missile team.
const WHOLE := 0.9
const FIGHTS_ON := 0.5
const HURT := 0.4
## It is free when it has been quiet for so long.
const QUIET_S := 20.0

## False if an update changed GAMBIT's errands: then only squads come.
var on := true
## The vehicle for each base by the numbers of both, where it is to stop, and when it was last needed.
var sent := {}


## The base needs one. Returns what the log is to say, or "".
func calls(war: Variant, team: int, plan: Variant, f: Variant, now: float, lost: bool) -> String:
	if not on:
		return ""
	var id: int = f.get_instance_id()
	if sent.has(id):
		sent[id].last = now
		return ""
	if sent.size() >= MOST:
		return ""
	var at: Vector3 = f.global_position
	var able: Array = _his_own(war, team).filter(func(v: Variant) -> bool: return _off(v.global_position, at) <= (TANK_FAR_M if v.is_tank() else FAR_M) \
		and _has_time(v, plan) and (not lost or war.force._hull_free(team, v)))
	able.sort_custom(func(a: Variant, b: Variant) -> bool: return _off(a.global_position, at) < _off(b.global_position, at))
	for v: Variant in able:
		var way: Vector3 = (v.global_position - at) * Vector3(1, 0, 1)
		var to := at + way.limit_length(TANK_M if v.is_tank() else CARRIER_M)
		if _is_deadly(war, team, to, now, KNOWN_S, v, WHOLE):
			continue
		var tells := {"verb": "drive", "force": true, "squads": [plan.orders.hull_tag(v)], "stops": [[to.x, to.z]]}
		if plan.orders.order(war.force, team, tells).get("ok", false):
			sent[id] = {"v": v.get_instance_id(), "to": to, "last": now}
			return "a %s comes to his base at (%.0f, %.0f), %.0f m off" % ["tank" if v.is_tank() else "carrier", at.x, at.z, way.length()]
	return ""


static func _is_deadly(war: Variant, team: int, at: Vector3, now: float, age: float, v: Variant, strength: float) -> bool:
	var picture: Object = war.cmd._pic(team)
	var one := int(v.is_tank() and v.hp >= v.max_hp() * strength)
	return load(HUNTER).tanks(picture, at, now, age, 1.0, war.game.map).size() > one or not load(HUNTER).missiles(picture, at, age, 1.0, war.game.map).is_empty()


## His carriers and tanks, without the one a player drives.
static func _his_own(war: Variant, team: int) -> Array:
	var alive: Array = war.game.vehicles.filter(func(v: Variant) -> bool: return is_instance_valid(v) and not v.dead)
	return alive.filter(func(v: Variant) -> bool: return v.team == team and (v.is_tank() or v.is_ifv()) and not v.player)


## Whether it is free for this, and in a state for it: it has no errand and isn't dug in, nobody rides in it, somebody can
## drive it, and it hasn't been hit too often.
static func _has_time(v: Variant, plan: Variant) -> bool:
	if v.pit != null or plan.orders.holds_hull(v):
		return false
	var riders: int = v.bay.aboard() if v.bay != null else 0
	var is_driven: bool = v.crew.can_drive() if v.crew != null else true
	return riders == 0 and is_driven and not v.tracks_dead and v.hp >= FIT * v.max_hp()


static func _off(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Those that nobody needs any more, that are hurt, or that something can hit there which they are no match for.
func clears(war: Variant, team: int, plan: Variant, now: float) -> void:
	for id: int in sent.keys():
		var v: Variant = instance_from_id(sent[id].v) if is_instance_id_valid(sent[id].v) else null
		if v == null or v.dead or v.hp < v.max_hp() * HURT or now - sent[id].last > QUIET_S \
				or _is_deadly(war, team, sent[id].to, now, DANGER_S, v, FIGHTS_ON):
			_is_free(plan, id)


func all_free(plan: Variant) -> void:
	for id: int in sent.keys():
		_is_free(plan, id)


func _is_free(plan: Variant, id: int) -> void:
	plan.orders.hull_posts.erase(sent[id].v)
	sent.erase(id)
