extends RefCounted
## One man looks at a flag before FUBAR's men go in. fubarfor_first_attack.gd, beside this file, asks it every second while
## his men gather out of sight of the flag.
##
## Only soldiers on foot and a sniper pair's drone tell a general of men, no vehicle and no helicopter. In all real matches up to
## 27 December 2026 a man or two who stood 120 to 140 m from a held flag for 20 s learned of at least half of those on it in
## six of ten cases, and four of five were alive a minute later. From 180 to 200 m, where his men gather, it was one in ten.
## Gunners and marksmen see 166 m far, riflemen 103 m. So one of the first goes if there is one, to a place from which GAMBIT's
## snipers would look. A rifleman has to go within 100 m: he learns as much, but only one of three is alive a minute later.
## That is still one man, where 12 to 17 went in without knowing who was there.

const RIFLE := "res://scripts/logistics/gambit_long_rifle.gd"
const BRAIN := "res://scripts/ai/soldier_brain.gd"

## GAMBIT's rule looks for a place at 73% and 80% of this at least, and never nearer than 80 m: for a rifleman 88 or 96 m.
const LEAST_REACH_M := 120.0
## So long he must have stood there before it counts.
const LOOKS_S := 20.0
## So long the others wait for him at most.
const WAY_S := 90.0
const THERE_M := 8.0
## Everybody this near to the flag counts, also who stands behind it: in all real matches those within 100 m decided whether an
## attack on a held flag took it. Seen once, he counts for a minute.
const ROUND_M := 100.0
const REMEMBERS_S := 60.0
const LEASH_M := 6.0
## After two have fallen the next one waits so long. In a simulated match 17 men stood before a flag for four minutes, for he
## went by the twelve he had seen there last: six had gone since.
const MOST := 2
const AGAIN_S := 120.0
const SQUAD_MEN := 3

var rule := RIFLE
var man: Variant = null
var at := Vector3.INF
var sent := 0
var has_told := false
var _since := INF
var _there := INF
var _seen := {}


## Whether everything of the game's that this reads is there.
func _fits() -> bool:
	return ResourceLoader.exists(rule) and load(rule).get_script_method_list().any(func(one: Dictionary) -> bool:
		return one.name == "post" and one.args.size() == 7)


## What there is to say, or "". The squads are those that have come to where they gather, led are all that belong to the attack.
func step(cmd: Variant, team: int, flag: Variant, squads: Array, led: Array, now: float) -> String:
	var said := ""
	if man != null and not _is_up(man):
		said = "the man who looks at the flag has fallen after %.0f s" % (now - _since)
		man = null
	# Whoever took his squad away, for a base that is attacked say, has given him an order of its own.
	elif man != null and not led.any(func(squad: Variant) -> bool: return man in squad.members):
		man = null
	_sees(cmd, team, flag.at, now)
	if man == null:
		# While the flag is nobody's, GAMBIT's own pairs go there.
		if sent >= MOST and now - _since < AGAIN_S or flag.holder < 0:
			return said
		if not _fits():
			sent = MOST
			return "an update changed how GAMBIT's snipers choose a place: nobody looks at the flag %s first" % flag.letter
		var best: Variant = _best(squads)
		if best == null:
			return said
		var from: Vector3 = best.body.global_position
		var place: Dictionary = load(rule).post(cmd, team, flag.at, from, maxf(best.body.cls.sight_range, LEAST_REACH_M), cmd._pic(team).contact_list(), [])
		if place.is_empty():
			sent = MOST
			_since = INF
			return said + "no place from where one could look at the flag %s" % flag.letter
		man = best
		at = place.at
		sent += 1
		_since = now
		_there = INF
		has_told = false
		said += ("" if said == "" else ", ") + "one man goes to look at the flag %s, from (%.0f, %.0f), %.0f m off" % [flag.letter, at.x, at.z, _off(at, flag.at)]
	if _off(man.body.global_position, at) <= THERE_M:
		_there = minf(_there, now)
	if not man.has_order() or _off(man.order_at, at) > 1.0:
		man.take_order(at, null, LEASH_M, true, load(BRAIN).OrderKind.MOVE)
	return said


## How many he has seen round the flag in the last minute.
func count() -> int:
	return _seen.size()


func _sees(cmd: Variant, team: int, flag: Vector3, now: float) -> void:
	for contact: Dictionary in cmd.intel(team):
		var enemy: Variant = contact.get("enemy")
		if enemy != null and is_instance_valid(enemy):
			if _off(contact.pos, flag) <= ROUND_M:
				_seen[enemy.get_instance_id()] = now - contact.age
			else:
				_seen.erase(enemy.get_instance_id())
	for id: int in _seen.keys():
		var enemy: Variant = instance_from_id(id) if is_instance_id_valid(id) else null
		if enemy == null or enemy.dead or enemy.downed or enemy.surrendered or now - _seen[id] > REMEMBERS_S:
			_seen.erase(id)


## Whether what he knows of the flag now is what somebody sees.
func has_looked(now: float) -> bool:
	return man != null and _is_up(man) and now - _there >= LOOKS_S


## Whether it is worth waiting for him.
func is_awaited(now: float) -> bool:
	return man != null and not has_looked(now) and now - _since < WAY_S


## His order goes with the next one for his squad, or when that is let go.
func is_over() -> void:
	man = null
	at = Vector3.INF
	sent = 0
	_since = INF
	_seen = {}


## Whoever sees farthest, from a squad that can spare him.
static func _best(squads: Array) -> Variant:
	var best: Variant = null
	for squad: Variant in squads:
		if squad.alive().size() < SQUAD_MEN:
			continue
		for one: Variant in squad.alive():
			if _is_up(one) and (best == null or one.body.cls.sight_range > best.body.cls.sight_range):
				best = one
	return best


static func _is_up(one: Variant) -> bool:
	return is_instance_valid(one) and one.body != null and is_instance_valid(one.body) and not one.body.dead and not one.body.downed \
		and one.body.carrier == null and one.body.on_gun == null and not one.suspended


static func _off(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
