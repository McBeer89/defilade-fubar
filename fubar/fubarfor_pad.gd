extends RefCounted
## FUBAR's helipads stand at a base in the rear. fubarfor.gd, beside this file, runs it every second of the match, inside
## his own turn. What it remembers is in seat.pad.
##
## GAMBIT has the same in mind: his rearmost quiet base comes first for a helipad. But if fewer than four men stand there, the
## game moves the building to the base with the most men, and those are in front. In the recordings since 24 December 2026,
## 17 of 81 helipads went to a base more than 30% of the way to the enemy, 16 of them for this reason. In a player's match of
## 27 December, 12:11, his only one stood in the middle of the map, in the enemy's sight. In all 17 he had a base in the
## rear with a barracks. The helipads in the rear stood after a minute, also those with nobody near when they were begun.
##
## So a helipad that has just been laid out in front is called off for its full price, as the game does it when nobody comes
## to build one, and laid out again in the rear: at a base with a barracks if there is one, where the men for his transport
## can come out beside it (fubarfor_lift.gd). The game puts it on the side of the base that faces away from the enemy. One
## that stands already stays where it is.

const FACILITY := "res://scripts/logistics/facility.gd"
const BOTS := "res://scripts/logistics/rts_seat.gd"
## How much of the way to the enemy's headquarters a base in the rear may lie from his. Those in the recordings lie at up to
## 0.28 or from 0.32 on.
const REAR := 0.3
## With fewer men around it, the game may call a building off again that nobody works on.
const HANDS := 4
## Then GAMBIT lays it out anew. After so many he has his way.
const MOST := 3
## He may have spent something else in the same second. For so long he tries again.
const SHORT_S := 10.0

var _seats := {}


func run(seat: Dictionary, now: float) -> bool:
	var cmd: Variant = seat.cmd
	var mine: Dictionary = seat.get_or_add("pad", {"known": null, "moved": 0, "said": false, "has": 0})
	_seats[seat.key] = seat
	if not _fits(cmd):
		if not mine.said:
			mine.said = true
			_say(seat, now, "an update changed how buildings are laid out. His helipads go where GAMBIT puts them")
		return true
	var pads: Array = cmd.net.facilities.filter(func(shed: Variant) -> bool:
		return _owns(seat, shed) and shed.kind == load(FACILITY).Kind.HELIPAD)
	mine.has = pads.size()
	# Those that are there when he begins, in a loaded match, stay.
	var is_new: bool = mine.known != null
	if not is_new:
		mine.known = {}
	for pad: Object in pads:
		var since: float = mine.known.get_or_add(pad.get_instance_id(), now if is_new else -INF)
		if now - since <= SHORT_S and not pad.built and mine.moved < MOST and _is_settled(seat, pad, now):
			mine.known[pad.get_instance_id()] = -INF
	return true


func give_back(seat: Dictionary) -> void:
	_seats.erase(seat.key)
	seat.erase("pad")


func line(seat: Dictionary) -> String:
	if not seat.has("pad"):
		return ""
	if seat.pad.moved > 0:
		return "helipads laid out in the rear instead: %d" % seat.pad.moved
	return "no helipad to move, he has %d" % seat.pad.has


## His bases in the rear where a helipad may go, the best first: one with a barracks, then one with men, then the rearmost.
static func bases(seat: Dictionary) -> Array:
	var cmd: Variant = seat.cmd
	var barracks: int = load(FACILITY).Kind.BARRACKS
	var out := []
	if not _fits(cmd):
		return out
	for base: Variant in cmd.net.fobs:
		if not _owns(seat, base) or not base.built or base.hp <= 0.0 or not cmd.net.is_live(base) or cmd.base_contested(seat.team, base):
			continue
		var way: float = cmd._hub_proj(seat.team, base.global_position)
		if way <= REAR:
			out.append({"base": base, "way": way, "men": cmd.economy.sheds.hands(seat.team, base.global_position) >= HANDS,
				"door": cmd.net.facilities.any(func(shed: Variant) -> bool:
					return _owns(seat, shed) and shed.kind == barracks and shed.built and shed.host == base)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.door != b.door:
			return a.door
		return a.way < b.way if a.men == b.men else a.men)
	return out.map(func(one: Dictionary) -> Object: return one.base)


## Moves it if it lies in front. Not settled is only one that he has no money to move now.
func _is_settled(seat: Dictionary, pad: Object, now: float) -> bool:
	var cmd: Variant = seat.cmd
	var host: Object = null
	for base: Variant in cmd.net.fobs:
		if _owns(seat, base) and base.built and (host == null or _apart(base, pad) < _apart(host, pad)):
			host = base
	if host == null or cmd._hub_proj(seat.team, host.global_position) <= REAR:
		return true
	var price: float = load(FACILITY).cost(pad.kind)
	# The money first, as he has none to spare for two.
	cmd.net.credit(seat.team, price)
	for base: Object in bases(seat):
		if cmd._place_facility(seat.team, pad.kind, cmd.general(seat.team), base):
			cmd.net.on_facility_lost(pad)
			seat.pad.moved += 1
			_say(seat, now, "his helipad goes to the base at (%.0f, %.0f), %.0f%% of the way to the enemy, and not to the one at (%.0f, %.0f), %.0f%%" % [
				base.global_position.x, base.global_position.z, 100.0 * cmd._hub_proj(seat.team, base.global_position),
				host.global_position.x, host.global_position.z, 100.0 * cmd._hub_proj(seat.team, host.global_position)])
			return true
	var is_short: bool = cmd.net.balance(seat.team) < price + cmd.general(seat.team).reserve
	cmd.net.spend(seat.team, price)
	if is_short:
		return false
	_say(seat, now, "his helipad stays in front, at (%.0f, %.0f): no room or no quiet base in the rear" % [pad.global_position.x, pad.global_position.z])
	return true


static func _apart(a: Object, b: Object) -> float:
	return Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()


static func _fits(cmd: Variant) -> bool:
	return _has(cmd, {"_place_facility": 4, "_hub_proj": 2, "base_contested": 2, "general": 1}, ["economy", "sheds_forward"]) and cmd.sheds_forward \
		and _has(cmd.net, {"credit": 3, "spend": 3, "on_facility_lost": 1, "is_live": 1, "balance": 2}, ["facilities", "fobs"]) \
		and cmd.economy != null and "sheds" in cmd.economy and cmd.economy.sheds != null and _has(cmd.economy.sheds, {"hands": 2}, [])


static func _has(what: Object, methods: Dictionary, members: Array) -> bool:
	return methods.keys().all(func(method: String) -> bool:
			return what.has_method(method) and what.get_method_argument_count(method) == methods[method]) \
		and members.all(func(member: String) -> bool: return member in what)


static func _owns(seat: Dictionary, o: Variant) -> bool:
	return is_instance_valid(o) and o.team == seat.team and (seat.force < 0 or load(BOTS).seat_of(o) == seat.force)


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])
