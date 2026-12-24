extends RefCounted
## FUBAR's anti-air vehicles: how many, and where they stand. fubarfor.gd, beside this file, runs it every
## second of the match, inside his own turn. What it remembers is in seat.antiair. The missile teams, and
## the money for all of it, are in fubarfor_air.gd.
##
## They work. In the recordings bots lost five helicopters to sides that had one, and four of them fell
## within 257 m of it, at most 3:14 after they first flew. But the game never stops buying. Once it has
## seen a helicopter it goes on for the rest of the match, each general counts only his own, and all of
## them go to the base nearest to the enemy. In one match a side had three or four for 17 minutes with no
## helicopter left to shoot at, two of them 6 m apart. The other side had two or more for 13 minutes
## without a single tank.
##
## So here the whole side's count (see _most), and he buys none once every helicopter he has seen is
## down. What he has stays. Each one stands at another base (see _place). In seven recordings, those there
## were would have had a helicopter near one of their bases in reach for 23% of the time then, not 8%.
##
## Where it stands there it is in nobody's way (see _stand). Up to version 0.1.5 it stood 26 m behind the base,
## whatever was there. In one match that was beside the barracks: of the 37 men who then came out, 34 took more than
## 10 s to get past it, before that 1 to 4 s. On 37 of 62 bases in the recordings something is in that place.
##
## What this can't do: his ally buys by the game's rule. And of single missile men the game wants two more
## than it knows helicopters. He has no number for that.

const BOTS := "res://scripts/logistics/rts_seat.gd"
const FACILITY := "res://scripts/logistics/facility.gd"
const VEHICLE := "res://scripts/vehicles/vehicle.gd"
const ESTIMATOR := "res://scripts/logistics/rts_estimator.gd"

## The most for a side without a living tank or carrier.
const MOST_BARE := 2
## Something of his that is hit while an enemy helicopter is this near was hit by it, in metres.
const HITS_FROM := 200.0
## How far around it one covers his side's bases. Its missile flies 260 m at most.
const COVERS := 200.0
## It stands at no base with a tank he knows of this near.
const TANK_R := 240.0
## How far behind the middle of the base it stands, as seen from the enemy: there, or a little further back. It takes on
## missiles up to 34 m from it.
const BEHIND: Array[float] = [26.0, 32.0]
## When something is in the way there, it goes round the base in steps of this, as far as its flanks.
const TURN := deg_to_rad(15.0)
const TURNS := 6
## From its middle to the walls, doors and roads of his side, in metres. The next one only when no place has the one
## before. The vehicle itself is about 7 m long.
const CLEAR: Array[float] = [8.0, 6.0, 5.0]
## He looks this often whether something new is in the way there.
const LOOK_S := 30.0
## It is sent again when it is further from its place than this, but not more often than every AGAIN_S.
## One that the game has dug in may be further off.
const SLACK := 16.0
const PIT_SLACK := 100.0
const AGAIN_S := 12.0
## The game sends each to the base nearest to the enemy every 12 s, counted down here. This is put back
## every second.
const STATION_S := 20.0
## For the log: it is at a base when it is this near.
const AT_BASE := 60.0


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("antiair"):
		seat.antiair = {"flying": {}, "threats": 0, "hp": {}, "struck": false, "wants": false, "why": "", "has": -1,
			"side": 0, "paused": null, "lost": null, "places": {}, "idle": 0.0, "at": now}
	var his: Dictionary = seat.antiair
	var cmd: Variant = seat.cmd
	_note_helicopters(seat, now)
	var all: Array = cmd.game.vehicles.filter(func(v: Variant) -> bool: return _is_anti_air(seat, v))
	var mine := all.filter(func(v: Variant) -> bool: return _owns(seat, v))
	_note_orders(seat, mine.size(), all.size(), now)
	var had_vehicle: bool = seat.get("air", {}).get("had_vehicle", false)
	_note_hits(seat, now)
	var most := _most(seat, had_vehicle)
	his.wants = his.threats > 0 and his.has == 0 and (had_vehicle or his.struck)
	his.why = "he knows of %d enemy aircraft, %s" % [his.threats,
		"and has none of his own" if his.wants else "his side may have %d" % most]
	_pause(seat, not his.wants and his.side >= most)
	if his.flying.is_empty():
		# The game thinks that they fly for as long as this is there, and nothing in it ever takes it away.
		cmd._pic(seat.team).aircraft_bearing = Vector3.INF
		if not mine.is_empty():
			his.idle += clampf(now - his.at, 0.0, 5.0)
	_place(seat, mine, all, now)
	his.at = now
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("antiair", {})
	if his.is_empty() or (his.side == 0 and his.idle == 0.0):
		return ""
	var bases := _bases(seat)
	var at := {}
	var there := 0
	for v: Variant in seat.cmd.game.vehicles:
		if _is_anti_air(seat, v) and _owns(seat, v):
			for base: Variant in bases:
				if _off(v.global_position, base.global_position) <= AT_BASE:
					at[base] = true
					there += 1
					break
	return "anti-air vehicles: %d at %d bases, %d elsewhere or on order, %d on his side, %d enemy helicopters alive, %s so far with none" % [
		there, at.size(), his.has - there, his.side, his.flying.size(), _clock(his.idle)]


## The game forgets the pause by itself, but not for 90 s. And fubarfor_air.gd buys one every two minutes for as long
## as this part wants any.
func give_back(seat: Dictionary) -> void:
	if seat.has("antiair"):
		_pause(seat, false)
		seat.antiair.wants = false


# --- How many ---

## The helicopters he has seen, until they are down: id -> where he saw it last. The game's own list
## forgets one that he hasn't seen for 70 s. A jet that has struck counts as well, as in the game.
func _note_helicopters(seat: Dictionary, now: float) -> void:
	var his: Dictionary = seat.antiair
	for hull: Dictionary in seat.cmd._pic(seat.team).hulls.values():
		if hull.get("heli", false) and is_instance_valid(hull.get("v")):
			his.flying[hull.v.get_instance_id()] = hull.at
	for id: int in his.flying.keys():
		if not is_instance_id_valid(id) or instance_from_id(id).dead:
			his.flying.erase(id)
	var before: int = his.threats
	his.threats = his.flying.size() + int(seat.cmd.strike_threat(seat.team))
	if before > 0 and his.threats == 0:
		print("[fubarfor] %s side %d: every enemy helicopter he knew of is down. He buys no anti-air vehicle until he sees another" % [
			_clock(now), seat.team])


## `mine` and `all` stand somewhere. With those on order, his are `has` and his side's are `side`.
func _note_orders(seat: Dictionary, mine: int, all: int, now: float) -> void:
	var his: Dictionary = seat.antiair
	var before: int = his.has
	his.has = mine
	his.side = all
	for building: Variant in seat.cmd.net.facilities:
		if is_instance_valid(building) and building.team == seat.team and building.kind == load(FACILITY).Kind.FACTORY:
			var ordered: int = building.queue.count(load(VEHICLE).Kind.SAM)
			his.side += ordered
			if _owns(seat, building):
				his.has += ordered
	if before >= 0 and his.has > before:
		print("[fubarfor] %s side %d: an anti-air vehicle is on order (%s). With it he has %d and his side %d" % [
			_clock(now), seat.team, his.why, his.has, his.side])


## Before his first tank or carrier, one on the side is enough, until a helicopter has hit something of his.
func _note_hits(seat: Dictionary, now: float) -> void:
	var his: Dictionary = seat.antiair
	var hp := {}
	if not his.struck and not his.flying.is_empty():
		for o: Variant in seat.cmd.net.fobs + seat.cmd.net.facilities + seat.cmd.game.vehicles:
			if not _owns(seat, o):
				continue
			hp[o.get_instance_id()] = o.hp
			if not his.struck and o.hp < his.hp.get(o.get_instance_id(), 0.0) \
					and his.flying.values().any(func(at: Vector3) -> bool: return _off(at, o.global_position) <= HITS_FROM):
				his.struck = true
				print("[fubarfor] %s side %d: an enemy helicopter has hit something of his at (%.0f, %.0f)" % [_clock(now),
					seat.team, o.global_position.x, o.global_position.z])
	his.hp = hp


## How many his side may have. The last one is the game's own number for each general.
func _most(seat: Dictionary, had_vehicle: bool) -> int:
	if seat.antiair.threats == 0:
		return 0
	if not had_vehicle:
		return 1
	var reckons: Script = load(ESTIMATOR)
	var has_armour: bool = seat.cmd.game.vehicles.any(func(v: Variant) -> bool:
		return is_instance_valid(v) and v.team == seat.team and not v.dead \
			and reckons.role_of_hull(v.kind) in [reckons.Role.TANK, reckons.Role.IFV])
	return mini(seat.antiair.threats + 1, seat.cmd.AIR_DEFENCE_MAX) if has_armour else MOST_BARE


## The game buys none for 90 s after it has lost one. That time is his own commander's, so while there are
## to be no more, it is now. When there may be, the one that the game had noted is there again.
func _pause(seat: Dictionary, stop: bool) -> void:
	var his: Dictionary = seat.antiair
	var lost: Dictionary = seat.cmd._aa_lost_t
	if lost.get(seat.team) != his.paused:
		his.lost = lost.get(seat.team)
	if stop:
		# The game notes a loss in this same second. A little earlier, so that the two can be told apart.
		his.paused = seat.cmd._now() - 0.01
		lost[seat.team] = his.paused
	elif his.lost == null:
		lost.erase(seat.team)
	else:
		lost[seat.team] = his.lost


# --- Where ---

## Each of his gets a base of his side. It keeps that until the base falls, becomes the one nearest to the
## enemy, or has a tank near it. With one base, or none, it is the game's.
func _place(seat: Dictionary, mine: Array, all: Array, now: float) -> void:
	var his: Dictionary = seat.antiair
	var enemy: Vector3 = seat.cmd.game.enemy_home(seat.team)
	var bases := _bases(seat)
	bases.sort_custom(func(a: Variant, b: Variant) -> bool:
		return _off(a.global_position, enemy) < _off(b.global_position, enemy))
	var behind := bases.slice(1)
	var before: Dictionary = his.places
	his.places = {}
	if behind.is_empty():
		return
	var tanks: Array = _tanks_known(seat)
	var safe := behind.filter(func(base: Variant) -> bool:
		return not tanks.any(func(at: Vector3) -> bool: return _off(at, base.global_position) <= TANK_R))
	var allowed: Array = behind if safe.is_empty() else safe
	mine = mine.filter(func(v: Variant) -> bool: return not v.player and v.aad != null)
	for v: Variant in mine:
		var place: Dictionary = before.get(v.get_instance_id(), {})
		if allowed.any(func(base: Variant) -> bool: return base.get_instance_id() == place.get("base", 0)):
			his.places[v.get_instance_id()] = place
	for v: Variant in mine:
		if not his.places.has(v.get_instance_id()):
			his.places[v.get_instance_id()] = _choose(seat, v, mine, all, bases, allowed, now)
		var place: Dictionary = his.places[v.get_instance_id()]
		v.aad._station_t = STATION_S
		# Out of missiles, it fetches new ones by itself.
		if now < place.next or v.has_orders() or v.aad.rounds <= 0:
			continue
		if now >= place.look:
			place.look = now + LOOK_S
			if place.spot == Vector3.INF or not _is_clear(seat, place.spot, CLEAR[-1]):
				var spot := _stand(seat, v, place.at, enemy)
				if spot != place.spot:
					place.spot = spot
					place.sent = false
			# One that is close enough goes there all the same, once, when it is in the way where it is.
			place.in_way = not place.sent and v.pit == null and not _is_clear(seat, v.global_position, CLEAR[-1])
		if not place.in_way and _off(v.global_position, place.spot) <= (SLACK if v.pit == null else PIT_SLACK):
			continue
		place.next = now + AGAIN_S
		place.sent = true
		place.in_way = false
		v.order_to(place.spot)


## Behind the base, or as near to that as nothing is in the way. If something is everywhere, behind it all the same.
func _stand(seat: Dictionary, v: Variant, base: Vector3, enemy: Vector3) -> Vector3:
	var back := enemy.direction_to(base)
	for clear: float in CLEAR:
		for i: int in 2 * TURNS + 1:
			# Straight back, then one step to the one side, one to the other, two to the one, and so on.
			var turned := back.rotated(Vector3.UP, TURN * ceilf(i * 0.5) * (1.0 if i % 2 else -1.0))
			for far: float in BEHIND:
				var spot := _free(seat, v, base + turned * far)
				if _is_clear(seat, spot, clear):
					return spot
	return _free(seat, v, base + back * BEHIND[0])


func _free(seat: Dictionary, v: Variant, at: Vector3) -> Vector3:
	return seat.cmd.game._free_vehicle_spot(v.aad._on_map(at), [] as Array[Vector3])


## Whether men and trucks of his side get past a vehicle that stands here.
func _is_clear(seat: Dictionary, at: Vector3, clear: float) -> bool:
	var net: Variant = seat.cmd.net
	var buildings: Script = load(FACILITY)
	var around := Rect2(at.x - clear, at.z - clear, clear * 2.0, clear * 2.0)
	for building: Variant in net.facilities:
		if is_instance_valid(building) and building.team == seat.team and (building.footprint_rect().intersects(around) \
				or _off(building.spawn_point(), at) < clear or buildings.on_lane(building, around)):
			return false
	for base: Variant in net.fobs:
		if is_instance_valid(base) and base.team == seat.team and _off(base.delivery_point(), at) < clear:
			return false
	return net.off_supply_road(at, clear)


## The base from which it covers the most bases that no other one covers. Then the one furthest from the
## others, then the one nearest to the enemy: in the recordings 37 of 46 visits by helicopters went to one
## of the two bases nearest to him.
func _choose(seat: Dictionary, v: Variant, mine: Array, all: Array, bases: Array, allowed: Array, now: float) -> Dictionary:
	var places: Dictionary = seat.antiair.places
	var others: Array[Vector3] = []
	for other: Variant in all:
		if places.has(other.get_instance_id()):
			others.append(places[other.get_instance_id()].at)
		elif other not in mine:
			others.append(other.global_position)
	var best: Variant = null
	var most := -1
	var furthest := -1.0
	for base: Variant in allowed:
		var at: Vector3 = base.global_position
		var alone: int = bases.filter(func(one: Variant) -> bool:
			return _off(one.global_position, at) <= COVERS and not others.any(func(other: Vector3) -> bool:
				return _off(one.global_position, other) <= COVERS)).size()
		var apart: float = others.map(func(other: Vector3) -> float: return _off(at, other)).min() if not others.is_empty() else INF
		if alone > most or (alone == most and apart > furthest):
			best = base
			most = alone
			furthest = apart
	print("[fubarfor] %s side %d: his anti-air vehicle goes to the base at (%.0f, %.0f), %d bases near it have no other" % [
		_clock(now), seat.team, best.global_position.x, best.global_position.z, most])
	return {"base": best.get_instance_id(), "at": best.global_position, "next": 0.0, "look": 0.0, "spot": Vector3.INF,
		"sent": false, "in_way": false}


## His side's, also the headquarters.
func _bases(seat: Dictionary) -> Array:
	return seat.cmd.net.fobs.filter(func(base: Variant) -> bool:
		return is_instance_valid(base) and base.team == seat.team and base.built and base.hp > 0.0)


## Where he last saw those he knows of.
func _tanks_known(seat: Dictionary) -> Array:
	var reckons: Script = load(ESTIMATOR)
	return seat.cmd._pic(seat.team).hull_list().filter(func(hull: Dictionary) -> bool:
		return reckons.role_of_hull(hull.kind) == reckons.Role.TANK).map(func(hull: Dictionary) -> Vector3: return hull.at)


func _is_anti_air(seat: Dictionary, v: Variant) -> bool:
	return is_instance_valid(v) and v.team == seat.team and not v.dead and v.kind == load(VEHICLE).Kind.SAM


func _owns(seat: Dictionary, o: Variant) -> bool:
	return is_instance_valid(o) and o.team == seat.team \
		and (seat.force < 0 or load(BOTS).seat_of(o) == seat.force)


func _off(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _clock(now: float) -> String:
	return "%d:%02d" % [int(now) / 60, int(now) % 60]
