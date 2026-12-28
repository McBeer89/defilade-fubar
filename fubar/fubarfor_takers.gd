extends "res://scripts/logistics/gambit_takers.gd"
## How many flags FUBAR has men on or on the way to: GAMBIT's own rule for that, and one line more.
## fubarfor_stay.gd, beside this file, puts it in the place of GAMBIT's for his seat, and says why.

const RULE := "res://scripts/logistics/gambit_takers.gd"

## Of the open flags that somebody of his is on the way to. GAMBIT asks for `hands` and then, with that, for `wants`.
static var _open_with_men := 0
static var _asks: Object

var team := -1
## In how many rounds men would have been called away for the number alone, and the last time: how many flags he is to have
## men for, and how many he has.
var rounds := 0
var last := []


func hands(war: Variant, free: Array) -> int:
	var mine: Dictionary = war._pickets.get(team, {})
	_open_with_men = war.net.points.points.filter(func(flag: Variant) -> bool: return flag.holder < 0 and mine.has(flag.index)).size()
	_asks = self
	return super(war, free)


## At least as many as have men now, and the open ones near him.
static func wants(want: int, held: int, open: int, parties: int, spare: int) -> int:
	var game: int = load(RULE).wants(want, held, open, parties, spare)
	var own := parties + open - _open_with_men
	if _asks != null and game < parties:
		_asks.rounds += 1
		_asks.last = [game, parties]
	_asks = null
	return maxi(game, own)
