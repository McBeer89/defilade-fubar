extends RefCounted
## FUBAR's anti-tank missile team, on a roof at his foremost base. fubarfor.gd, beside this file, runs it every second
## of the match, inside his own turn. What it remembers is in seat.missiles.
##
## Such a team fires by itself, at any enemy vehicle in an open line: 32 to 200 m on the ground, up to 400 m from the
## roof of a tall block. So all depends on where it stands. FUBAR's teams stood beside the road of his trucks, near his
## headquarters, and in two real matches no enemy vehicle came within their reach in 55 minutes. On the maps of nine more
## matches, built up again, a roof at his foremost base has an enemy vehicle in line in 85 of 100 stretches of five
## minutes, and the ground beside the same base in 39.
##
## So he buys one team, once he has had a tank, and gives it a place: of his bases with a tall block within 150 m, the one
## nearest to the enemy, and of the roofs there the spot that sees most ground. At a base more than 200 m behind his
## foremost one it had something in line in only 33 of 100, so none there. When it has had nothing to fire at for five
## minutes he looks for a better place. Without a roof GAMBIT leads it: he takes it from flag to flag. Another team is only
## bought when the last one destroyed something.
##
## The game does the rest: the two set the weapon up after climbing there, fire at what they see, and one of them fetches
## new missiles from the nearest base, where he waits while it has none. Once the weapon stands they get no more orders.
## Their squad has a mark that takes it off the list of those a general may move. A save would keep that mark, so it goes
## when the game stops, and comes back when it goes on.

const BOTS := "res://scripts/logistics/rts_seat.gd"
const CREW := "res://scripts/units/atgm_team.gd"
const SITE := "res://scripts/units/atgm_site.gd"
const LAUNCHER := "res://scripts/units/atgm_launcher.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"
const FACILITY := "res://scripts/logistics/facility.gd"
const VEHICLE := "res://scripts/vehicles/vehicle.gd"
const SPECIALISTS := "res://scripts/logistics/gambit_specialists.gd"
const TEAMS := "res://scripts/logistics/rts_atgm.gd"
const SQUAD := "res://scripts/ai/squad.gd"
const CARDS := "res://scripts/logistics/squad_cards.gd"
const NET := "res://scripts/logistics/supply_net.gd"
const ARMS := "res://scripts/logistics/gambit_arms.gd"
const SHEDS := "res://scripts/logistics/rts_shed_site.gd"
const GUARD := "res://scripts/logistics/gambit_guard.gd"
## What every game function is called that this needs. With one of them gone he leaves missile teams to GAMBIT.
const NEEDS := {GUARD: ["unlist"], CREW: ["place", "can_place", "busy", "line_open", "reach_at"], SITE: ["find"], LAUNCHER: ["mark"],
	SPECIALISTS: ["_go"], TEAMS: ["have"], CARDS: ["unit_for"],
	NET: ["is_main_fob"], BOTS: ["seat_of"], ARMS: ["counts"], SHEDS: ["held"]}
## The game's own mark for a squad that no general may move.
const MARK := &"stage_hold"

## A roof has to be so near to a base. In metres, all of them.
const NEAR_M := 150.0
## Nor may that base be so much farther from the enemy than his foremost one.
const BEHIND_M := 200.0
## Spots on a roof: every so many metres along it, and so deep.
const APART := 12.0
const DEEP: Array[float] = [1.5, 10.5]
## What a spot sees is counted in squares of ground of this size.
const SQUARE := 50.0
## Nearer than this the weapon can't hit.
const LEAST_M := 32.0
## How high over the ground a vehicle is looked for.
const HULL_M := 1.5
## He looks round from the spots for so many ms a second.
const LOOK_MS := 2.0
## And so near to a barracks of his, from which the team comes on foot.
const WALK_M := 700.0
## So near to a flag that the enemy holds it isn't sent.
const FLAG_M := 100.0
## An enemy he knows of this near to a spot rules it out for now.
const CALM_M := 70.0
const CALM := 0.5
## After so many seconds without a shot it goes to a better place, if there is one.
const QUIET_S := 300.0
## The two are told to set up when they are this near, and again after so many seconds if they don't.
const THERE := 40.0
const ASK_S := 8.0
## A place where the weapon isn't up after so long, the way there included, is given up.
const GIVE_UP_S := 480.0
## The weapon may stand this far from the spot.
const OFF_M := 5.0

## His seats, for paused().
var _seats := {}
## Whether the game has all of NEEDS, or null before the first look.
var _is_known: Variant = null
## Whether the game has such teams switched on.
var _allowed := true


func run(seat: Dictionary, now: float) -> bool:
	# As long as the game allows none, what it has of them doesn't matter. One that he has already is seen to.
	_allowed = seat.has("missiles") or load(CREW).get("enabled") != false
	if not _allowed or not _fits():
		return true
	var his: Dictionary = seat.get_or_add("missiles", {"roofs": {}, "place": null, "squad": null, "asked": -INF, "since": -1.0,
		"up_at": -1.0, "shot_at": -INF, "fired": 0, "hits": 0, "kills": 0, "bought": 0, "bad": {}, "crew": null, "aim": "something", "told": false,
		"off": false, "why": "no look taken yet"})
	_seats[seat.key] = seat
	if his.off:
		return true
	var bases := _standing(seat, seat.cmd.net.fobs).filter(func(base: Object) -> bool: return not seat.cmd.net.is_main_fob(base))
	var known := _look(seat, his, bases)
	var crew: Object = _crew(seat)
	if crew != null:
		_lead(seat, now, his, crew, bases, known)
	else:
		_lost(seat, now, his)
		if not known:
			his.why = "he is still looking for a place"
		else:
			_buy(seat, now, his, bases)
	return true


func line(seat: Dictionary) -> String:
	if not _allowed:
		return "no missile team: the game allows none"
	var his: Dictionary = seat.get("missiles", {})
	if his.is_empty():
		return ""
	if his.bought == 0 and his.crew == null:
		return "no missile team: %s" % his.why
	return "missile teams bought: %d; the last one %s, %d missiles fired, %d vehicles destroyed" % [his.bought,
		"is up" if his.up_at >= 0.0 else ("is on its way" if his.crew != null else "is gone or not here yet"), his.fired, his.kills]


func paused(stopped: bool) -> void:
	for seat: Dictionary in _seats.values():
		if is_instance_valid(seat.cmd):
			_mark(seat.missiles, not stopped)


## Their squad is GAMBIT's to lead again.
func give_back(seat: Dictionary) -> void:
	if seat.has("missiles"):
		_mark(seat.missiles, false)
	seat.erase("missiles")
	_seats.erase(seat.key)


# --- Where ---

## Counts, for every spot on a roof near a base of his, how much ground it sees. True once all is counted.
func _look(seat: Dictionary, his: Dictionary, bases: Array) -> bool:
	if seat.cmd.game.arena == null:
		return false
	var start := Time.get_ticks_usec()
	for base: Object in bases:
		for spot: Dictionary in _spots(seat, his, base):
			if not spot.has("left"):
				spot.left = _squares(seat, spot) if _fit(seat, spot) else []
			while not spot.left.is_empty():
				spot.sees += int(_sees(seat, spot, spot.left.pop_back()))
				if (Time.get_ticks_usec() - start) / 1000.0 >= LOOK_MS:
					return false
	return true


## The spots on the roofs near a base that aren't given up.
func _spots(seat: Dictionary, his: Dictionary, base: Object) -> Array:
	var out := []
	for block: Variant in seat.cmd.game.arena.blocks:
		if is_instance_valid(block) and _stands_near(block, base):
			var id: int = block.get_instance_id()
			if his.bad.has(id):
				continue
			if not his.roofs.has(id):
				his.roofs[id] = _on_roof(block)
			out.append_array(his.roofs[id])
	return out


static func _on_roof(block: Object) -> Array:
	var out := []
	var plan: Object = block.layout
	var along := DEEP[0]
	while along < maxf(plan.rect.size.x, plan.rect.size.y) - 1.0:
		for deep in DEEP:
			out.append({"at": plan.to_world(along, deep, plan.roof_y()), "block": block.get_instance_id(), "sees": 0})
		along += APART
	return out


## Whether the block still stands, near this base.
static func _stands_near(block: Object, base: Object) -> bool:
	return block.building != null and not block.building.fallen and _off_block(block, base.global_position) <= NEAR_M


## Whether a place is still a roof near a base that stands.
static func _holds(place: Dictionary, bases: Array) -> bool:
	return is_instance_id_valid(place.block) and bases.any(func(base: Object) -> bool: return _stands_near(instance_from_id(place.block), base))


## Whether the weapon fits there by the game's own search, and whether the block's stairs lead there.
func _fit(seat: Dictionary, spot: Dictionary) -> bool:
	var site: Dictionary = load(SITE).find(seat.cmd.game, seat.team, spot.at, _to_enemy(seat, spot.at))
	var up: Vector3 = Vector3.UP * float(site.rise)
	spot.merge({"base": site.base, "eye": load(LAUNCHER).mark("Eyepiece") + up, "muzzle": load(LAUNCHER).mark("Muzzle") + up})
	if not site.ok or site.walled:
		return false
	var way: PackedVector3Array = instance_from_id(spot.block).graph.route_in(spot.at, Vector3(spot.at.x + 60.0, 0.0, spot.at.z))
	return not way.is_empty() and way[-1].distance_to(spot.at) <= OFF_M


static func _to_enemy(seat: Dictionary, at: Vector3) -> Vector3:
	return seat.cmd._gate_of(seat.cmd._enemy_of(seat.team)) - at


## The middles of the squares of ground in its reach.
func _squares(seat: Dictionary, spot: Dictionary) -> Array:
	var out := []
	var middle: Vector3 = spot.base.origin
	var reach: float = load(CREW).reach_at(spot.at)
	var n := ceili(reach / SQUARE)
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			var at := Vector3((floorf(middle.x / SQUARE) + x + 0.5) * SQUARE, HULL_M, (floorf(middle.z / SQUARE) + z + 0.5) * SQUARE)
			if _flat(at, middle) >= LEAST_M and _flat(at, middle) <= reach and seat.cmd.game.map.covers(at):
				out.append(at)
	return out


## Whether it has an open line there, by the game's own test. The weapon turns on the spot, so its eye and its muzzle go
## round with it.
static func _sees(seat: Dictionary, spot: Dictionary, to: Vector3) -> bool:
	var middle: Vector3 = spot.base.origin
	var turned := Transform3D(Basis(Vector3.UP, atan2(middle.x - to.x, middle.z - to.z)), middle)
	return load(CREW).line_open(seat.cmd.game.get_world_3d().direct_space_state, turned * spot.eye, turned * spot.muzzle, to, null)


## Of his bases at the front with a roof for them, the one nearest to the enemy, and there the spot that sees most. None far
## from his barracks, near a flag of theirs or near an enemy he knows of. For the block on which it stands already none of
## the three counts: an enemy who comes near for a moment isn't to bring it down.
func _best(seat: Dictionary, his: Dictionary, bases: Array, stands := 0) -> Variant:
	var enemies: Array = seat.cmd.intel(seat.team)
	var theirs: Array = seat.cmd.net.points.points.filter(func(flag: Object) -> bool: return flag.holder >= 0 and flag.holder != seat.team)
	var barracks := _standing(seat, seat.cmd.net.facilities).filter(func(f: Object) -> bool: return f.kind == load(FACILITY).Kind.BARRACKS)
	var deep := func(base: Object) -> float: return _to_enemy(seat, base.global_position).length()
	bases = bases.duplicate()
	bases.sort_custom(func(a: Object, b: Object) -> bool: return deep.call(a) < deep.call(b))
	for base: Object in bases:
		if deep.call(base) > deep.call(bases[0]) + BEHIND_M:
			break
		var best: Variant = null
		for spot: Dictionary in _spots(seat, his, base):
			var from: Object = _nearest(barracks, spot.at)
			if spot.sees > (0 if best == null else best.sees) and (spot.block == stands \
					or from != null and _flat(from.global_position, spot.at) <= WALK_M \
					and not theirs.any(func(flag: Object) -> bool: return _flat(flag.at, spot.at) < FLAG_M) \
					and seat.cmd.threat_at(enemies, spot.at, CALM_M) <= CALM):
				best = {"at": spot.at, "block": spot.block, "sees": spot.sees, "from": from,
					"foot": seat.cmd.game._free_spot(Vector3(spot.at.x, 0.0, spot.at.z))}
		if best != null:
			return best
	return null


## For the log.
static func _where(place: Dictionary) -> String:
	return "the roof at (%.0f, %.0f), which sees %d squares of ground" % [place.at.x, place.at.z, place.sees]


## How far a place is from the nearest wall of a block.
static func _off_block(block: Object, at: Vector3) -> float:
	var walls: Rect2 = block.layout.rect
	var here := Vector2(at.x, at.z)
	return here.distance_to(here.clamp(walls.position, walls.end))


## Those of the game's buildings that are his and stand.
func _standing(seat: Dictionary, buildings: Array) -> Array:
	return buildings.filter(func(one: Variant) -> bool: return is_instance_valid(one) and _is_his(seat, one) and one.built and one.hp > 0.0)


# --- The team ---

func _buy(seat: Dictionary, now: float, his: Dictionary, bases: Array) -> void:
	var cmd: Object = seat.cmd
	var kinds: Dictionary = load(FACILITY).Kind
	var gunner: int = load(SOLDIER).Kind.ATGM
	var place: Variant = null
	if his.bought > his.kills:
		his.why = "the last one has not paid for itself"
	elif load(TEAMS).have(cmd, seat.team) > 0 or not load(CREW).enabled:
		his.why = "GAMBIT has one, or the game allows none"
	# By side, not by seat: with two of him on one, the tank of the first counts for both.
	elif load(ARMS).bought.get(seat.team, {}).get("tank", 0) + load(ARMS).counts(cmd, seat.team).tank == 0:
		his.why = "his first tank comes first"
	elif not cmd._can_produce(seat.team, kinds.BARRACKS, gunner):
		his.why = "no barracks can train one"
	else:
		place = _best(seat, his, bases)
		his.why = "no safe roof at his front"
	if place == null:
		return
	var price: float = cmd._unit_cost(kinds.BARRACKS, load(CARDS).unit_for(cmd.game, kinds.BARRACKS, gunner), seat.team)
	if _bank(seat) < price:
		his.why = "not enough in the bank"
		return
	if not cmd._order_unit(seat.team, kinds.BARRACKS, gunner, 0.0, place.from):
		his.why = "the barracks didn't take the order"
		return
	_say(seat, now, "an anti-tank missile team is ordered for %.0f, for %s, %.0f m from his base. Left in the bank: %.0f" % [
		price, _where(place), _flat(_nearest(bases, place.at).global_position, place.at),
		cmd.net.balance(seat.team, seat.force)])
	his.bought += 1


## What is in the bank besides what GAMBIT keeps for a lost lorry, a base on its way and his next building. A second tank
## can wait for it.
func _bank(seat: Dictionary) -> float:
	var cmd: Object = seat.cmd
	return cmd.net.balance(seat.team, seat.force) - cmd._lorry_hold(seat.team) - cmd.economy.sheds.held(seat.team) \
		- (cmd.net.fob_price(seat.team) if cmd.staking_party(seat.team) else 0.0)


## The team of his first gunner, once the game has paired the two.
func _crew(seat: Dictionary) -> Object:
	var gunner: int = load(SOLDIER).Kind.ATGM
	for man: Variant in seat.cmd.game.soldiers:
		if is_instance_valid(man) and man.cls.kind == gunner and not man.dead and _is_his(seat, man) and is_instance_valid(man.atgm_team):
			var squad: Variant = man.brain.squad
			if squad != null and is_instance_valid(squad) and not squad.player:
				return man.atgm_team
	return null


func _lead(seat: Dictionary, now: float, his: Dictionary, crew: Object, bases: Array, known: bool) -> void:
	if his.crew != crew:
		_mark(his, false)
		his.merge({"crew": crew, "squad": null, "place": null, "up_at": -1.0, "fired": crew.fired, "hits": crew.kills}, true)
	if his.place != null and not _holds(his.place, bases):
		his.place = null
	if his.place == null:
		if known:
			his.place = _best(seat, his, bases)
			his.since = now
		if his.place == null:
			# Nowhere to stand: GAMBIT has it.
			if (known or bases.is_empty()) and not his.told:
				his.told = true
				_say(seat, now, "no roof at his front for his missile team: GAMBIT leads it")
			_mark(his, false)
			his.squad = null
			return
	if his.squad == null and not _claim(seat, his, crew.no1.brain.squad):
		return
	_watch(seat, now, his, crew)
	his.told = false
	var place: Dictionary = his.place
	if _is_up(crew, place):
		if his.up_at < 0.0 and crew.state == load(CREW).State.READY:
			his.up_at = now
			his.shot_at = now
			_say(seat, now, "his missile team is up on %s" % _where(place))
		his.since = now
		if his.up_at >= 0.0 and now - his.shot_at > QUIET_S and known:
			_move(seat, now, his, bases)
		return
	if his.squad.cmd != load(SQUAD).Cmd.MOVE or _flat(his.squad.cmd_at, place.foot) > 3.0:
		load(SPECIALISTS)._go(seat.cmd.war, his.squad, place.foot)
	if now - his.since > GIVE_UP_S:
		_say(seat, now, "his missile team can't set up on %s" % _where(place))
		his.bad[place.block] = true
		his.place = null
	elif _flat(his.squad.centre(), place.at) <= THERE and now - his.asked >= ASK_S and not crew.going and not crew.busy() \
			and crew.can_place():
		his.asked = now
		# It turns by itself, but not at once: so it looks to where the enemy comes from.
		crew.place(place.at, _to_enemy(seat, place.at))


## Nothing comes past any more: on to a better roof, or back to GAMBIT when there is none at the front.
func _move(seat: Dictionary, now: float, his: Dictionary, bases: Array) -> void:
	his.shot_at = now
	var better: Variant = _best(seat, his, bases, his.place.block)
	if better == null:
		his.place = null
	elif better.block != his.place.block:
		_say(seat, now, "nothing to fire at for %.0f minutes: his missile team goes to %s" % [QUIET_S / 60.0, _where(better)])
		his.merge({"place": better, "up_at": -1.0}, true)


## Its weapon stands on this spot.
static func _is_up(crew: Object, place: Dictionary) -> bool:
	return crew.deployed and crew.launcher != null and _flat(crew.launcher.base.origin, place.at) <= OFF_M \
		and absf(crew.launcher.base.origin.y - place.at.y) <= OFF_M / 2.0


func _claim(seat: Dictionary, his: Dictionary, squad: Object) -> bool:
	his.squad = squad
	if seat.cmd.war.force != null:
		seat.cmd.war.force.release(squad)
		# Else GAMBIT's main attack goes on counting it, and calls nobody in its place.
		load(GUARD).unlist(seat.cmd.war, seat.team, squad)
	_mark(his, true)
	if not seat.cmd._my_squads(seat.team).has(squad):
		return true
	_mark(his, false)
	his.merge({"squad": null, "off": true}, true)
	print("[fubarfor] an update changed which squads a general may move: his missile teams are GAMBIT's to lead")
	return false


static func _mark(his: Dictionary, on: bool) -> void:
	if not is_instance_valid(his.squad):
		return
	if on:
		his.squad.set_meta(MARK, true)
	elif his.squad.has_meta(MARK):
		his.squad.remove_meta(MARK)


## What it fires at, for the log.
func _watch(seat: Dictionary, now: float, his: Dictionary, crew: Object) -> void:
	if crew.fired > his.fired:
		his.shot_at = now
		var at: Variant = crew.target
		his.aim = "something" if not is_instance_valid(at) else "%s, %.0f m off" % [
			load(VEHICLE).KIND_NAME[at.kind], _flat(at.global_position, crew.no1.global_position)]
		_say(seat, now, "his missile team fires at %s" % his.aim)
	his.fired = crew.fired
	if crew.kills > his.hits:
		_say(seat, now, "his missile team has destroyed %s: %d in all" % [his.aim, crew.kills])
		his.kills += crew.kills - his.hits
	his.hits = crew.kills


func _lost(seat: Dictionary, now: float, his: Dictionary) -> void:
	if his.crew == null:
		return
	_say(seat, now, "his missile team is lost, %s. It fired %d missiles and destroyed %d" % [
		"%.0f s after it was up" % (now - his.up_at) if his.up_at >= 0.0 else "before it was up", his.fired, his.hits])
	_mark(his, false)
	his.merge({"crew": null, "squad": null, "place": null, "up_at": -1.0, "hits": 0}, true)


# --- Small things ---

func _fits() -> bool:
	if _is_known == null:
		var gone := ""
		for path: String in NEEDS:
			var there: Array = load(path).get_script_method_list().map(func(f: Dictionary) -> String: return f.name) if ResourceLoader.exists(path) else []
			for name: String in NEEDS[path]:
				if not there.has(name):
					gone += " %s: %s" % [path.get_file(), name]
		if gone == "" and not load(ARMS).get("bought") is Dictionary:
			gone = " what he bought"
		_is_known = gone == ""
		if gone != "":
			print("[fubarfor] an update changed the missile teams (%s ): they are GAMBIT's to buy and to lead" % gone)
	return _is_known


static func _nearest(buildings: Array, at: Vector3) -> Object:
	return buildings.reduce(func(best: Object, one: Object) -> Object:
		return one if best == null or _flat(one.global_position, at) < _flat(best.global_position, at) else best, null)


static func _is_his(seat: Dictionary, what: Object) -> bool:
	return what.team == seat.team and (seat.force < 0 or load(BOTS).seat_of(what) == seat.force)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])
