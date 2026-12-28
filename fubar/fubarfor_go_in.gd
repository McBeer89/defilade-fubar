extends RefCounted
## How FUBAR's men go in at a flag or a base that the enemy holds. fubarfor_first_attack.gd and fubarfor_home.gd, beside this
## file, ask it every second of an attack.
##
## In a real match of 27 December 2026, 13:29, fourteen men went in at the middle flag at 4:42. Each had an order of his own to
## run there, so thirteen ran from 160 to 20 m in half a minute without a shot, past four enemies 33 to 44 m from the flag. Then
## nine of them fell in 25 s, and no enemy. In thirty real matches of 26 and 27 December, of FUBAR's men who had one to three
## for each enemy near them 33% of those who ran were down half a minute later, 18% of those who came slowly.
##
## So they go by GAMBIT's own rule for an attack: as squads that close up, from several sides, at the same moment, out of a fight
## that they lose. From 70 m on each squad has the game's order to assault. That one lets half of the squad fire while the other
## half goes on, with smoke and grenades if they have any, and it keeps gunners, marksmen, ammunition and rocket men with those
## who fire. A man with an order of his own does nothing of that.
##
## Gunners and marksmen fire from a house if there is one: the roof of a tall block, where a man sees and hits twice as far, or the
## upper floor or a window of an ordinary house, where he has walls round him. The others go in when they are in there, or after 45 s.

const ASSAULT := "res://scripts/logistics/gambit_assault.gd"
const RUSH := "res://scripts/logistics/gambit_rush.gd"
const RIFLE := "res://scripts/logistics/gambit_long_rifle.gd"
const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const FORCE := "res://scripts/logistics/rts_force.gd"
const GUARD := "res://scripts/logistics/gambit_guard.gd"
const BRAIN := "res://scripts/ai/soldier_brain.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"
const BLOCKS := "res://scripts/ai/block_take.gd"
const OPS := "res://scripts/logistics/rts_ops.gd"
const CALLED := {ASSAULT: {"step": 6, "let_go": 1, "_go": 3, "_halt": 1}, RUSH: {"stop": 2}, RIFLE: {"post": 7}}
const FOR_HOUSES := {BLOCKS: {"slots": 5}, OPS: {"_window_slots": 3}, RIFLE: {"_line": 3}}

## Riflemen go in, gunners and marksmen fire from a place that sees the goal, and the others stay where they gathered.
enum Does {GOES, FIRES, WAITS}
const GUNS := ["LMG", "MARKSMAN", "SNIPER"]
## With fewer riflemen than this, or than GAMBIT wants for each enemy known there, the gunners' squads go in too.
const LEAST_MEN := 6
const ODDS := 1.3
## A man in a trench or behind the walls of a base counts for two. In 32 real matches of 26 and 27 December 2026 his men fell at
## 2.5 a minute at the wall of a base with enemies in it, and at 1.2 a minute 25 to 46 m from it.
const DUG_IN_COUNTS := 2
const ROUND_M := 60.0
## Rifles, machine guns and marksmen hit from this far off. What is this near to where he is wanted is the same fight.
const FIGHT_M := 200.0
const FIGHT := 3
const SAME_M := 250.0
## A gunner sees 166 m, and GAMBIT's rule looks for a place at 73% and 80% of this at least.
const REACH_M := 120.0
const LEASH_M := 6.0
const BESIDE_M := 4.0
## A house for the gunners: so far from them at most, not so near to the goal, and from there it has to be in their reach.
const WALK_M := 130.0
const TOO_NEAR_M := 60.0
const FROM_ROOF_M := 200.0
const FROM_FLOOR_M := 130.0
## No enemy he knows of is so near to it. For a squad he looks at three houses a second, about 1 ms each, and at so many in all: the
## others wait that long.
const CALM_M := 40.0
const LOOKS := 3
const TRIES := 9
## He looks from the height of a man's eyes to the goal and to six places round it, and has to see so many of the seven.
const EYE_M := 1.48
const CHEST_M := 1.1
const RING_M := 20.0
const SEES := 3
## The others wait so long at most for the gunners to be in their house.
const READY_S := 45.0
const THERE_M := 3.0

static var _told := false

var on := false
## What GAMBIT's rule remembers of the attack, {} before and after it.
var group := {}
## By the squad: what it does. By the man: the place from which he fires.
var does := {}
var places := {}
## By the squad: the houses it hasn't looked at yet, and then the one it is in, with each man's place there.
var houses := {}
## So many seconds the others have waited for them in this attack.
var waited := 0.0
var _since := INF
var _has_gone := false


## Whether everything of GAMBIT's that this calls is there.
static func fits() -> bool:
	if not _told and not _has(FOR_HOUSES):
		_told = true
		print("[fubarfor] an update changed the places in houses: his gunners fire from the ground")
	return _has(CALLED) and load(FORCE).get("Phase") is Dictionary and load(FORCE).Phase.has("MOVE") and load(COMMANDER).Task.has("APPROACH") \
		and load(ASSAULT).get("Mode") is Dictionary and load(SOLDIER).get("Kind") is Dictionary


static func _has(all: Dictionary) -> bool:
	for path: String in all:
		if not ResourceLoader.exists(path):
			return false
		var takes := {}
		for one: Dictionary in load(path).get_script_method_list():
			takes[one.name] = one.args.size()
		if all[path].keys().any(func(what: String) -> bool: return takes.get(what, -1) != all[path][what]):
			return false
	return true


## What a squad is for in an attack: riflemen are at least half of it, or it has a gunner or marksman, or neither.
static func is_for(squad: Variant) -> Does:
	var kinds: Dictionary = load(SOLDIER).Kind
	var all: Array = squad.alive().filter(func(man: Variant) -> bool: return man.body != null).map(func(man: Variant) -> int: return man.body.cls.kind)
	if all.count(kinds.RIFLEMAN) * 2 >= all.size():
		return Does.GOES
	return Does.FIRES if GUNS.any(func(name: String) -> bool: return kinds.get(name, -1) in all) else Does.WAITS


## How many of the enemies he knows of round a place are in a trench or behind the walls of a base.
static func dug_in(cmd: Variant, team: int, at: Vector3) -> int:
	var trench: Variant = cmd.game.get("trench")
	var walls: Array = cmd.net.fobs.filter(func(base: Variant) -> bool:
		return is_instance_valid(base) and base.team != team and base.hp > 0.0 and base.built and _off(base.global_position, at) <= ROUND_M * 1.5)
	return cmd.intel(team).filter(func(seen: Dictionary) -> bool:
		var enemy: Variant = seen.get("enemy")
		return enemy != null and is_instance_valid(enemy) and not enemy.dead and not enemy.downed and not enemy.surrendered and _off(seen.pos, at) <= ROUND_M \
			and (trench != null and trench.contains_point(seen.pos) or walls.any(func(base: Variant) -> bool: return base.in_capture_zone(seen.pos)))).size()


## Whether a squad has a fight of its own where it stands, so that nobody calls it away: at least FIGHT enemies known within
## FIGHT_M of it, and no fewer than where it is wanted, unless that is the same place. In a real match of 27 December 2026,
## 14:02, twelve men left the middle for a flag with four enemies, and he had 9 there instead of 29, against 33.
static func has_a_fight(cmd: Variant, team: int, squad: Variant, to: Vector3, theirs: float) -> bool:
	var at: Vector3 = squad.centre()
	if _off(at, to) <= SAME_M:
		return false
	var near: int = cmd.intel(team).filter(func(seen: Dictionary) -> bool:
		var enemy: Variant = seen.get("enemy")
		return enemy != null and is_instance_valid(enemy) and not enemy.dead and not enemy.downed and not enemy.surrendered and _off(seen.pos, at) <= FIGHT_M).size()
	return near >= FIGHT and near >= theirs


## GAMBIT keeps a list of its own of who belongs to its main attack. A squad that a part of ours takes and that stays on it is
## counted there on and on, and GAMBIT calls nobody in its place. Each of its own rules strikes off whom it takes.
static func off_his_attack(cmd: Variant, team: int, squad: Variant) -> void:
	var force: Variant = cmd.war.get("force")
	if force == null:
		return
	force.release(squad)
	if ResourceLoader.exists(GUARD) and load(GUARD).get_script_method_list().any(func(one: Dictionary) -> bool:
			return one.name == "unlist" and one.args.size() == 3):
		load(GUARD).unlist(cmd.war, team, squad)


## A flag or a base, as GAMBIT writes down what an attack is to take.
static func at_flag(flag: Variant) -> Dictionary:
	return {"kind": "point", "point": flag.index, "at": flag.at, "ref": null, "id": load(FORCE).GROUND_ID - flag.index, "d": 0.0}


static func at_base(base: Variant) -> Dictionary:
	return {"kind": "struct", "at": base.global_position, "ref": base, "id": base.get_instance_id(), "d": 0.0}


func is_led() -> bool:
	return _since < INF


## The orders of one second for all who are in the attack. `but` is a man who goes on looking at the goal from where he is.
func step(cmd: Variant, team: int, squads: Array, goal: Dictionary, enemies: int, now: float, but: Variant = null) -> void:
	_since = minf(_since, now)
	var go := _who_goes(squads, goal.at, enemies)
	var fire := squads.filter(func(squad: Variant) -> bool: return not squad in go and does[squad.get_instance_id()] == Does.FIRES)
	for squad: Variant in fire:
		_fires(cmd, team, squad, goal.at, but)
		_tells(team, squad, goal.at, now)
	if group.is_empty():
		if not _has_gone:
			waited = now - _since
		if waited < READY_S and not _has_gone and not fire.all(_is_ready):
			return
		var inside := fire.filter(func(squad: Variant) -> bool: return houses[squad.get_instance_id()]["in"] != null)
		if not inside.is_empty() and not _has_gone:
			_say(team, now, "the others go in after %.0f s, the gunners of %d of %d squads are in their house" % [waited, inside.filter(_is_ready).size(), inside.size()])
		_has_gone = true
		for squad: Variant in go:
			_without_orders(squad, but)
		var from := _middle(go)
		group = {"gambit_departed": true, "from": from, "assembly": from, "ld": goal.at, "posts": {}, "hulls": [], "id": 900}
		for began: String in ["pt", "t0"]:
			group[began] = now
	group.merge({"target": goal, "secs": go, "phase": load(FORCE).Phase.MOVE, "hp_t": now, "move_due": now + 120.0}, true)
	var is_leading: bool = load(ASSAULT).step(cmd.war.force, team, null, group, go, now)
	_nobody_runs(go)
	if not is_leading:
		for squad: Variant in go:
			_sends(cmd, squad, goal.at)


## In a few words what they do now, for his minute line.
func word() -> String:
	if group.is_empty():
		return "wait until his gunners are in their house"
	var modes: Dictionary = load(ASSAULT).Mode
	var mode: Variant = modes.find_key(group.get("goon", {}).get("mode", -1))
	return {"FORM": "close up before they go in", "FIGHT": "attack", "TAKE": "go onto it"}.get(mode, "are on the way in")


## The attack is over.
func ends() -> void:
	rests()
	does = {}
	places = {}
	houses = {}
	waited = 0.0
	_since = INF
	_has_gone = false


## A pause may be for a save, so GAMBIT's rule lets go of them, and each squad stops walking the way it had in the attack. After it
## they go on: who is in his place stays there, and nobody waits a second time.
func rests() -> void:
	if not group.is_empty() and group.has("secs"):
		group.secs = group.secs.filter(func(squad: Variant) -> bool: return is_instance_valid(squad))
		load(ASSAULT).let_go(group)
		for squad: Variant in group.secs:
			load(ASSAULT)._halt(squad)
	group = {}


## Whole squads, for the game's assault divides a mixed one by itself. What a squad does it goes on doing, but if the riflemen are
## too few the gunners' squads go in with them, the nearest first. If nobody else is left, everybody does.
func _who_goes(squads: Array, at: Vector3, enemies: int) -> Array:
	for squad: Variant in squads:
		does.get_or_add(squad.get_instance_id(), is_for(squad))
	var go := squads.filter(func(squad: Variant) -> bool: return does[squad.get_instance_id()] == Does.GOES)
	var others := squads.filter(func(squad: Variant) -> bool: return does[squad.get_instance_id()] == Does.FIRES)
	others.sort_custom(func(a: Variant, b: Variant) -> bool: return _off(a.centre(), at) < _off(b.centre(), at))
	while _men(go) < maxi(LEAST_MEN, ceili(enemies * ODDS)) and not others.is_empty():
		_joins(others.front())
		go.append(others.pop_front())
	return go if not go.is_empty() else squads.duplicate()


func _joins(squad: Variant) -> void:
	does[squad.get_instance_id()] = Does.GOES
	_without_orders(squad)


## Gunners and marksmen into a house that sees the goal, or each to a place of his own on the ground, one search a second. The rest of
## the squad stays with them. If there is no such place the squad goes in.
func _fires(cmd: Variant, team: int, squad: Variant, at: Vector3, but: Variant) -> void:
	var men: Array = squad.alive().filter(func(man: Variant) -> bool: return _can_go(man) and man != but)
	var guns := men.filter(_is_gunner)
	var its: Dictionary = houses.get_or_add(squad.get_instance_id(), {"left": _houses(cmd, team, squad, at), "in": null, "places": {}})
	if its["in"] != null and (_falls(cmd.game, its["in"]) or _has_lost_a_place(its)):
		its.merge({"in": null, "places": {}}, true)
		_without_orders(squad, but)
	if guns.is_empty():
		its.left.clear()
	for i in LOOKS:
		if its["in"] != null or its.left.is_empty():
			break
		_takes(cmd, team, squad, its, its.left.pop_front(), men, guns, at)
	if its["in"] != null:
		var foot: Vector3 = cmd.war.force._free(its["in"].centre + (its["in"].centre - at).normalized() * (its["in"].rect.size.length() * 0.5 + BESIDE_M))
		for man: Variant in men:
			var slot: Variant = its.places.get(man.get_instance_id())
			if slot == null:
				_stands(man, foot)
			elif man.order_house != its["in"] or _off(man.order_at, slot.position) > 1.0:
				man.hold_building(its["in"], slot.position, slot, true)
		return
	if not its.left.is_empty():
		return
	for man: Variant in guns:
		var id: int = man.get_instance_id()
		if not places.has(id):
			var found: Dictionary = load(RIFLE).post(cmd, team, at, man.body.global_position, maxf(man.body.cls.sight_range, REACH_M), cmd._pic(team).contact_list(), places.values())
			if found.is_empty():
				_joins(squad)
				return
			places[id] = found.at
			break
	var first := Vector3.INF
	for man: Variant in guns:
		first = places.get(man.get_instance_id(), first) if first == Vector3.INF else first
	if first == Vector3.INF:
		return
	var back := (first - at).normalized()
	for i in men.size():
		_stands(men[i], places.get(men[i].get_instance_id(), first + back * BESIDE_M + back.rotated(Vector3.UP, PI / 2) * BESIDE_M * (i % 3 - 1)))


## The houses near a squad that could do, on its side of the goal: tall blocks first, and then the nearest. Of the 424 houses on the
## maps of four matches of 27 December 2026, 81 are tall blocks, and none of the others has an upper floor. From 150 m off a flag
## there was a roof that sees it in one case of five, and windows in one more.
func _houses(cmd: Variant, team: int, squad: Variant, at: Vector3) -> Array:
	if cmd.game.arena == null or not cmd.game.arena.get("frames") is Array or not _has(FOR_HOUSES):
		return []
	var from: Vector3 = squad.centre()
	var known: Array = cmd.intel(team)
	var taken := houses.values().map(func(its: Dictionary) -> Variant: return its["in"])
	var out := []
	for house: Variant in cmd.game.arena.buildings:
		var is_tall: bool = house.block != null
		var off := _off(house.centre, at)
		if _falls(cmd.game, house) or house in taken or _off(house.centre, from) > WALK_M or off < TOO_NEAR_M or off > (FROM_ROOF_M if is_tall else FROM_FLOOR_M) \
				or off > _off(from, at) + TOO_NEAR_M or known.any(func(seen: Dictionary) -> bool: return _off(seen.pos, house.centre) <= CALM_M):
			continue
		out.append([_off(house.centre, from) + (0.0 if is_tall else WALK_M), house])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out.slice(0, TRIES).map(func(one: Array) -> Variant: return one[1])


## The squad takes this house if each of its gunners has a free place there that sees the goal: on the roof of a tall block, on the
## upper floor of a house or at its windows.
func _takes(cmd: Variant, team: int, squad: Variant, its: Dictionary, house: Variant, men: Array, guns: Array, at: Vector3) -> void:
	if _falls(cmd.game, house):
		return
	var bodies := men.map(func(man: Variant) -> Variant: return man.body)
	var free: Array = []
	if house.block != null:
		free = load(BLOCKS).slots(house.block, men.size() * 2, bodies, -1, at).filter(func(slot: Variant) -> bool:
			return slot.position.y >= house.block.layout.roof_y() - 1.0)
	else:
		free = house.upper_slots.filter(func(slot: Variant) -> bool: return slot != null and (not is_instance_valid(slot.reserved_by) or slot.reserved_by in bodies))
		free.sort_custom(func(a: Variant, b: Variant) -> bool: return _off(a.position, at) < _off(b.position, at))
		if cmd.ops != null:
			free.append_array(cmd.ops._window_slots(team, squad, house))
	var sees := free.filter(_sees.bind(cmd.game, at))
	if sees.size() < guns.size():
		return
	its["in"] = house
	for man: Variant in guns:
		its.places[man.get_instance_id()] = sees.pop_front()
	free = free.filter(func(slot: Variant) -> bool: return not slot in its.places.values())
	for man: Variant in men:
		if not man in guns and not free.is_empty():
			its.places[man.get_instance_id()] = free.pop_front()


## A house that has fallen or is about to. A house shakes for 5 s first, a tall block falls part by part, each 3.4 s after it began to.
## The game sends out only men without an order.
static func _falls(game: Variant, house: Variant) -> bool:
	if house.block != null and house.block.damage != null and not house.block.damage.failing.is_empty():
		return true
	var i: int = game.arena.buildings.find(house)
	var frame: Variant = game.arena.frames[i] if i >= 0 and i < game.arena.frames.size() else null
	return house.fallen or frame != null and frame.warn_t > 0.0


## Whether a part of the roof is gone on which somebody has his place. A shell can bring that down at once.
static func _has_lost_a_place(its: Dictionary) -> bool:
	return its["in"].block != null and its.places.values().any(func(slot: Variant) -> bool: return not slot in its["in"].block.slots)


static func _sees(slot: Variant, game: Variant, at: Vector3) -> bool:
	var marks := [at]
	for i in 6:
		marks.append(at + Vector3(RING_M, 0, 0).rotated(Vector3.UP, TAU * i / 6.0))
	return marks.filter(func(mark: Vector3) -> bool: return load(RIFLE)._line(game, slot.exposed_eye(), mark + Vector3.UP * CHEST_M)).size() >= SEES


## Whether nobody has to wait for a squad: each of its gunners is in his place in a house, or it goes into none. For places on the
## ground nobody waits, those are on the way.
func _is_ready(squad: Variant) -> bool:
	var its: Dictionary = houses.get(squad.get_instance_id(), {"left": [], "in": null})
	if its["in"] == null:
		return its.left.is_empty()
	return squad.alive().filter(func(man: Variant) -> bool: return _can_go(man) and _is_gunner(man)).all(func(man: Variant) -> bool:
		var slot: Variant = its.places.get(man.get_instance_id())
		return slot == null or _off(man.body.global_position, slot.position) <= THERE_M and absf(man.body.global_position.y - slot.position.y) < 1.5)


## Once for each house that a squad goes into.
func _tells(team: int, squad: Variant, at: Vector3, now: float) -> void:
	var its: Dictionary = houses.get(squad.get_instance_id(), {"in": null})
	if its["in"] == null or is_same(its.get("told"), its["in"]):
		return
	its.told = its["in"]
	var men: Array = squad.alive().filter(func(man: Variant) -> bool: return _is_gunner(man) and its.places.has(man.get_instance_id()))
	if men.is_empty():
		return
	var place: Vector3 = its.places[men[0].get_instance_id()].position
	_say(team, now, "%d gunners go %s at (%.0f, %.0f), %.0f m from them and %.0f m from the goal" % [men.size(),
		"onto the roof of a tall house" if its["in"].block != null else "to the upper floor of a house" if place.y > 2.0 else "to the windows of a house",
		its["in"].centre.x, its["in"].centre.z, _off(its["in"].centre, squad.centre()), _off(its["in"].centre, at)])


static func _say(team: int, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, team, what])


static func _is_gunner(man: Variant) -> bool:
	var kinds: Dictionary = load(SOLDIER).Kind
	return GUNS.any(func(name: String) -> bool: return man.body.cls.kind == kinds.get(name, -1))


static func _stands(man: Variant, at: Vector3) -> void:
	if not man.has_order() or man.order_house != null or _off(man.order_at, at) > 1.0:
		man.take_order(at, null, LEASH_M, true, load(BRAIN).OrderKind.MOVE)


## GAMBIT's rule for the last 118 m gives each man an order of his own to run to the flag. It asks each time whether the squad is
## to rest from that.
func _nobody_runs(squads: Array) -> void:
	var goes: Dictionary = group.get("goon", {}).get("go", {})
	for squad: Variant in squads:
		if goes.has(squad.get_instance_id()):
			var its: Dictionary = goes[squad.get_instance_id()]
			if its.has("run"):
				load(RUSH).stop(squad, its)
			its["rest"] = INF


## As a squad, and only if it hasn't been told already.
static func _sends(cmd: Variant, squad: Variant, to: Vector3) -> void:
	var job: Dictionary = cmd._plan.get(squad.get_instance_id(), {})
	if job.get("task", -1) != load(COMMANDER).Task.APPROACH or _off(job.at, to) > 1.0:
		load(ASSAULT)._go(cmd.war.force, squad, to)


static func _without_orders(squad: Variant, but: Variant = null) -> void:
	for man: Variant in squad.members:
		if is_instance_valid(man) and man != but and not man.body.dead and man.has_order():
			man.clear_order(true)


## At no gun, in no vehicle and at no building site.
static func _can_go(man: Variant) -> bool:
	return man.body != null and man.body.on_gun == null and man.body.carrier == null and not man.suspended and not man.build_ordered


static func _men(squads: Array) -> int:
	return squads.reduce(func(sum: int, squad: Variant) -> int: return sum + squad.alive().size(), 0)


static func _middle(squads: Array) -> Vector3:
	return squads.reduce(func(sum: Vector3, squad: Variant) -> Vector3: return sum + squad.centre(), Vector3.ZERO) / maxi(squads.size(), 1)


static func _off(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
