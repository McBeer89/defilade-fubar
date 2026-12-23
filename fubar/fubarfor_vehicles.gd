extends RefCounted
## What FUBAR buys with his vehicle money. fubarfor.gd, beside this file, runs it every second of
## the match, inside his own turn. The game's own order stays, but for two things.
##
## A battery (rocket launcher or howitzer) only behind three tanks or troop carriers. The game often
## buys him one first. In 15 matches the bots' 42 batteries destroyed about a fifth of their price
## over their lives, their tanks 1.4 times and their carriers all of it. Where a battery came first,
## his first carrier came three to seven minutes after it, and in one match never.
##
## And one ambulance a match instead of two. In the same matches the wounded near one died as often
## as elsewhere. The first stays until we have watched one of his.

const ARMOUR := "res://scripts/logistics/armour_push.gd"
const ADAPT := "res://scripts/logistics/general_adapt.gd"
const VEHICLE := "res://scripts/vehicles/vehicle.gd"

const LINE_PER_BATTERY := 3
## The batteries he wants when none may come. Every 20 seconds the game adds up to four to it, when
## the enemy sits behind his posts, for example. So it's far enough below zero.
const NONE := -10
const AMBULANCES := 1


func run(seat: Dictionary, _now: float) -> bool:
	var cmd: Variant = seat.cmd
	var team: int = seat.team
	var armour: Script = load(ARMOUR)
	cmd.generals[team].medic_most = AMBULANCES
	# Without carriers of his own the game buys by another rule.
	if not armour.on(team) or armour.ifv_kind(team) < 0:
		return true
	var battery: int = cmd.battery_unit(team)
	var has: int = armour.line(cmd, team)
	var needs: int = LINE_PER_BATTERY * (armour._count(cmd, team, battery) + 1)
	seat.vehicles = {"has": has, "needs": needs}
	if has >= needs:
		_want_batteries(seat, seat.entry.fields.wants_grads)
		return true
	_want_batteries(seat, NONE)
	# The game picks a vehicle when it starts to save, and keeps to it. It would fill the pot for a
	# battery and never order it. Without a pick it chooses anew, and the money stays in the pot.
	var pot: Dictionary = cmd.economy.shape._jar.get(team, {})
	if pot.get("role", -1) == battery:
		pot.role = -1
		print("[fubarfor] side %d: saves for something else than a %s, with %.0f put aside: %d of %d tanks or carriers" % [
			team, load(VEHICLE).KIND_NAME[battery], pot.v, has, needs])
	return true


## For DEM, when the seat goes back to him.
func give_back(seat: Dictionary) -> void:
	seat.cmd.generals[seat.team].medic_most = seat.entry_was.fields.medic_most
	_want_batteries(seat, seat.entry_was.fields.wants_grads)


func line(seat: Dictionary) -> String:
	var line_now: Dictionary = seat.get("vehicles", {})
	if line_now.is_empty():
		return ""
	return ("a battery may come: %d of %d tanks or carriers" if line_now.has >= line_now.needs
		else "no battery yet: %d of %d tanks or carriers") % [line_now.has, line_now.needs]


## The number is in his own settings and in the copy the game plays by. What DEM's plans add goes on
## top of a third one, which the game notes down when it first adds something.
func _want_batteries(seat: Dictionary, number: int) -> void:
	for settings: Variant in [seat.cmd.generals[seat.team], seat.cmd.effective(seat.team)]:
		settings.wants_grads = number if number < 0 else maxi(settings.wants_grads, number)
	var noted: Dictionary = load(ADAPT)._st.get(seat.team, {}).get("base", {})
	if noted.has("wants_grads"):
		noted.wants_grads = number
