extends RefCounted
## When FUBAR founds an outpost. fubarfor.gd, beside this file, runs it every second of the match,
## inside his own turn.
##
## The game's generals found one after the other, from 14 men and 220 supply on. Each costs 100, its
## stretcher men 84 and a whole crew 658 (two gunners, an observer, a mortar crew and a drone pilot, all at
## double price): together as much as three rifle squads. For that they look at everything in the bank,
## also at what they are saving for something else.
##
## In 14 recorded matches outposts took a fifth of what the bots took in, and 28% in minutes 5 to 10. In
## one of them FUBAR bought two with their crews in those minutes, but not a single squad to fight with,
## and what he had saved for his helicopter was gone too.
##
## So he founds one only with the money for all of it beside what he saves. The game goes on manning those
## he has.
##
## His settings have a wish for outposts as well (post_appetite). But the game asks its first general for that,
## and beside an ally that is another one with settings of his own. Each does have his own pause.

const OUTPOST := "res://scripts/logistics/outpost.gd"
const FOUNDS := "res://scripts/logistics/rts_outposts.gd"
const CLOCK := "res://scripts/core/sim_clock.gd"
const ROSTER := "res://scripts/logistics/general_roster.gd"
const BOTS := "res://scripts/logistics/rts_seat.gd"

## The supply he never spends, and what fubarfor_air.gd saves on top of that.
const BANK := "ai_bank_floor"
## What an outpost costs with everything, and a little more.
const WHOLE := 900.0
## The game waits 45 s after founding one. As long as he can't pay for it, the last one is never longer ago than this.
const PAUSE_MS := 43000
const NEVER := -1000000


func run(seat: Dictionary, _now: float) -> bool:
	var cmd: Variant = seat.cmd
	var bank: float = load(ROSTER)._sheet[seat.key].get(BANK, seat.floor)
	var pot: float = cmd.economy.shape.held(seat.team)
	if not seat.get("air", {}).get("had_vehicle", true):
		# What he saves for his first vehicle is in both.
		pot -= clampf(bank - seat.floor, 0.0, pot)
	# Beside those: what he has put aside for a building, and what a base costs whose builders are on their way.
	var saved: float = bank + pot + cmd.economy._jar.get(seat.team, {}).get("v", 0.0)
	if cmd.staking_party(seat.team):
		saved += cmd.net.fob_price(seat.team)
	var spare: float = cmd.net.balance(seat.team, seat.force) - saved
	seat.outposts = {"spare": spare}
	if spare < WHOLE:
		var last: Dictionary = load(FOUNDS)._last
		last[seat.team] = maxi(last.get(seat.team, NEVER), load(CLOCK).ms() - PAUSE_MS)
	return true


func line(seat: Dictionary) -> String:
	if not seat.has("outposts"):
		return ""
	var game: Variant = seat.cmd.game
	var posts: Array = load(OUTPOST).live.filter(func(post: Variant) -> bool:
		return post != null and post.game == game and not post.ruin and _owns(seat, post.fob))
	var men := 0
	for sq: Variant in game.squads:
		if _owns(seat, sq) and sq.has_meta(&"op_garrison"):
			men += sq.alive().size()
	return "outposts: %d with %d men, %s (%.0f of %.0f to spare)" % [posts.size(), men,
		"another may come" if seat.outposts.spare >= WHOLE else "no more for now", seat.outposts.spare, WHOLE]


func _owns(seat: Dictionary, o: Variant) -> bool:
	return is_instance_valid(o) and o.team == seat.team \
		and (seat.force < 0 or load(BOTS).seat_of(o) == seat.force)
