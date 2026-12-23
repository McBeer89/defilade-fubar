extends RefCounted
## What FUBAR's attacks do once their target has fallen. fubarfor.gd, beside this file, runs it every second of the
## match, inside his own turn. What it remembers is in seat.onward.
##
## The game lets an attack hold there for 20 s. Then it sends it on to the nearest thing of the enemy's within 220 m
## of that place. It checks neither the odds nor where the men are, and a flag that others took has fallen as well.
## In one match it sent 17 men on to a base like that. The base had 35 enemies, and the men were still half a
## kilometre away. They came back 15 minutes later.
##
## FUBAR's go on only when at least half of the men are near and the odds are good. Otherwise the attack is over. Its
## squads are free then, and the game gives the flag its guard in that round or the next, from the nearest of them.
##
## The game sends an attack on when it still has 60% of its greatest strength. So while one isn't to go on, this
## raises that number, and the game ends the attack by itself, as one that has done its job. That number is all that
## changes in the game's own record. It goes down again as soon as it can, after loading a saved match too.

const FORCE := "res://scripts/logistics/rts_force.gd"
const GOES := "user://mods/fubar/fubarfor_army_goes.gd"

## No attack is ever this strong.
const NEVER := 1000
## The share of the men that has to be near, and the odds, as a share of those he wants for an attack.
const NEAR_SHARE := 0.5
const GOOD := 1.0

const TOO_FAR := "too few men near"
const BAD_ODDS := "bad odds"


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("onward"):
		seat.onward = {"asked": {}, "went": 0, "ended": {}}
	var asked: Dictionary = seat.onward.asked
	var holds: int = load(FORCE).Phase.HOLD
	var attacks := {}
	for g: Dictionary in _attacks(seat):
		attacks[g.id] = g
	for id: int in asked.keys():
		var g: Dictionary = attacks.get(id, {})
		if g.get("phase", -1) != holds:
			_note(seat, id, asked[id], g, now)
			asked.erase(id)
	for g: Dictionary in attacks.values():
		_lower(g)
		if g.phase == holds:
			_ask(seat, g)
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("onward", {})
	if his.get("went", 0) == 0 and his.get("ended", {}).is_empty():
		return ""
	var ended: Array = his.ended.keys().map(func(why: String) -> String: return "%s %d" % [why, his.ended[why]])
	return "attacks whose target fell: %d went on, ended there: %s" % [his.went,
		", ".join(ended) if not ended.is_empty() else "none"]


## The game's general decides by himself again.
func give_back(seat: Dictionary) -> void:
	for g: Dictionary in _attacks(seat):
		_lower(g)
	seat.get("onward", {}).get("asked", {}).clear()


func _attacks(seat: Dictionary) -> Array:
	var force: Variant = seat.cmd.war.force
	return force._groups.get(force._k(seat.team), [])


func _lower(g: Dictionary) -> void:
	if g.get("peak", 0) >= NEVER:
		g.peak -= NEVER


## Whether it may go on, asked every second, because the game may decide in any. Not when the game would end it anyway.
func _ask(seat: Dictionary, g: Dictionary) -> void:
	var force: Variant = seat.cmd.war.force
	seat.onward.asked.erase(g.id)
	if force._strength(g) < roundi(g.peak * load(FORCE).EXPLOIT_AT):
		return
	var to: Dictionary = force._next_target(seat.team, g.target.at)
	if to.is_empty():
		return
	var squads: Array = g.secs.filter(func(sq: Variant) -> bool: return is_instance_valid(sq))
	var hulls: Array = g.hulls.filter(func(v: Variant) -> bool: return is_instance_valid(v))
	var near: Array = squads.filter(func(sq: Variant) -> bool:
		return _apart(sq.centre(), g.target.at) <= load(FORCE).EXPLOIT_R)
	var asked := {"why": "", "from": force._tname(g.target), "to": force._tname(to), "id": to.id,
		"men": _count(squads), "near": _count(near), "odds": 0.0}
	if asked.near < NEAR_SHARE * asked.men:
		asked.why = TOO_FAR
	else:
		asked.odds = load(GOES)._odds(seat.cmd.brain, seat.team, to, squads, hulls)
		if asked.odds < GOOD:
			asked.why = BAD_ODDS
	if asked.why != "":
		g.peak += NEVER
	seat.onward.asked[g.id] = asked


## Which way it went. An attack that isn't there any more is over.
func _note(seat: Dictionary, id: int, asked: Dictionary, g: Dictionary, now: float) -> void:
	var his: Dictionary = seat.onward
	var odds := "he knows of nobody there" if is_inf(asked.odds) else "%.1f times the odds he wants" % asked.odds
	if g.get("target", {}).get("id") == asked.id:
		his.went += 1
		_say(seat, now, "attack F%d goes on from %s to %s: %d of %d men near, %s" % [id, asked.from, asked.to,
			asked.near, asked.men, odds])
	elif asked.why != "" and g.is_empty():
		his.ended[asked.why] = his.ended.get(asked.why, 0) + 1
		_say(seat, now, "attack F%d ends at %s and doesn't go on to %s: %s" % [id, asked.from, asked.to,
			"only %d of %d men near" % [asked.near, asked.men] if asked.why == TOO_FAR else odds])


func _count(squads: Array) -> int:
	return squads.reduce(func(men: int, sq: Variant) -> int: return men + sq.alive().size(), 0)


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])


static func _apart(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
