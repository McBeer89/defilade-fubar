extends RefCounted
## What GAMBIT buys and FUBAR does without: one ambulance after another, and guided bombs. fubarfor.gd, beside this file,
## runs it every second of the match, inside his own turn. What it remembers is in seat.waste.
##
## Ambulances: GAMBIT buys the next one as soon as one is lost, 210 supply each, and nothing stops him: the game has a
## limit for its generals, but his is not set. In a match of the night to 27 December 2026 FUBAR had 14 on BLUE and lost 12
## of them, most within three minutes: his medic tents stood beside the two bases under attack. All 14 together brought 13
## wounded back, and each one lost costs a ticket. GAMBIT on BLUE, on the same map, had two far behind. Neither was hit in 27
## minutes. So he gets the game's own limit, one a match. It counts utility vehicles too, by themselves.
##
## Guided bombs: 1,500 supply each, a jet costs 900. In the six matches of that night 18 bombs hit about 19 men and 6
## vehicles more than fell there anyway, 25 jets 47 men and 21 vehicles. Red smoke shows where a bomb comes down, 20 s
## before it does, and GAMBIT's men run from it. FUBAR bought three in that match, for 4,500, and had more than 1,000 in
## the bank 8% of the time. So GAMBIT's wish for a bomb is taken back, unless it is for as much as a base is worth: a base
## that one bomb brings down, or a heap of vehicles and men. Where he shares his side the wish may be his ally's, and stays.
##
## The game saves only while it is paused, so GAMBIT's own limit goes back when the game stops.

const MOST := 1
const LIMIT := "medic_most"
const STRIKE := "res://scripts/logistics/gambit_strike.gd"
## What a lost base costs its side, in tickets. GAMBIT counts what a bomb would hit in the same.
const A_BASE := 25.0

var _seats := {}


func run(seat: Dictionary, now: float) -> bool:
	var mine: Dictionary = seat.get_or_add("waste", {"told": {}, "bombs": 0})
	_seats[seat.key] = seat
	_ambulances(seat, mine, now)
	_bombs(seat, mine, now)
	return true


func paused(stopped: bool) -> void:
	if stopped:
		for seat: Dictionary in _seats.values():
			_put_back(seat)


func give_back(seat: Dictionary) -> void:
	_put_back(seat)
	_seats.erase(seat.key)
	seat.erase("waste")


func line(seat: Dictionary) -> String:
	var bombs: int = seat.get("waste", {}).get("bombs", 0)
	return "went without a guided bomb %d times" % bombs if bombs > 0 else ""


func _ambulances(seat: Dictionary, mine: Dictionary, now: float) -> void:
	var his: Object = _numbers(seat)
	if his == null or typeof(his.get(LIMIT)) != TYPE_INT:
		_say(seat, now, "an update changed the limit on ambulances. He buys them as GAMBIT does")
	elif not mine.has("was"):
		mine.was = his.get(LIMIT)
		his.set(LIMIT, MOST)
		_say(seat, now, "at most %d ambulance this match" % MOST)


func _bombs(seat: Dictionary, mine: Dictionary, now: float) -> void:
	if seat.force >= 0:
		return
	var rules: Variant = load(STRIKE) if ResourceLoader.exists(STRIKE) else null
	var wishes: Variant = rules.get("_bomb") if rules != null else null
	if typeof(wishes) != TYPE_DICTIONARY:
		_say(seat, now, "an update changed how a guided bomb is wished for. He buys them as GAMBIT does")
		return
	var wish: Variant = wishes.get(seat.team)
	if typeof(wish) != TYPE_DICTIONARY or typeof(wish.get("worth")) != TYPE_FLOAT:
		return
	if wish.worth < A_BASE:
		wishes.erase(seat.team)
		# He wishes anew at each of his turns, as long as there is something to hit.
		if now - mine.get("last", -INF) > 60.0:
			mine.bombs += 1
		mine.last = now
		_say(seat, now, "no guided bomb for targets worth less than a base")


func _put_back(seat: Dictionary) -> void:
	var mine: Dictionary = seat.get("waste", {})
	if not mine.has("was"):
		return
	var his: Object = _numbers(seat)
	# A number that somebody else has set since stays.
	if his != null and his.get(LIMIT) == MOST:
		his.set(LIMIT, mine.was)
	mine.erase("was")


## The general of a match that is over is gone, but his seat is still among these.
static func _numbers(seat: Dictionary) -> Object:
	var cmd: Variant = seat.cmd
	if not is_instance_valid(cmd) or typeof(cmd.get("generals")) != TYPE_DICTIONARY:
		return null
	var his: Variant = cmd.generals.get(seat.team)
	return his if is_instance_valid(his) else null


## Once a match.
func _say(seat: Dictionary, now: float, what: String) -> void:
	if not seat.waste.told.has(what):
		seat.waste.told[what] = true
		print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])
