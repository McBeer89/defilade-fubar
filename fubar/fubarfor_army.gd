extends RefCounted
## FUBAR's attacks with the whole army. fubarfor.gd, beside this file, runs it every second of the
## match, inside his own turn. What it remembers is in seat.army.
##
## In the recordings, up to 15 men took a flag from the enemy in 10 of 53 tries, and 16 or more in 8
## of 10. Most of FUBAR's attacks were small, and in one match 50 to 60 of his men stood idle.
##
## The game has an attack of the whole army, which this version leaves switched off. The attack that
## is forming gets most of the free squads, and nobody takes them away again. Enemies far off don't
## stop them. When many men stand idle, it opens an attack itself. A large one goes in as two groups,
## with a third that pins the enemy down from another side, all at one time.
##
## This switches it on for him alone. The game asks one object for all of that, which it keeps with
## the brain its generals share. One of his own takes its place, from fubarfor_army_goes.gd, and it
## gives the others the answer they had: no.
##
## A saved match has everything in it that the game's generals hold, and the game may not load one
## with a script it doesn't know. It saves only while it is paused. So his object goes out when the
## game stops, and comes back when it goes on: a save has nothing of this.
##
## Without this part, his attacks are the game's ordinary ones.

## Built on a script of the game's, so it is only loaded in a match, when the game has that already.
const GOES := "user://mods/fubar/fubarfor_army_goes.gd"
const ROSTER := "res://scripts/logistics/general_roster.gd"
## Where the game looks for the object.
const PLACE := &"rts_army_goes"
## His goes in once he has played this long. To load a save, the game first makes the match anew and
## then writes the save into it, and it isn't to find this there either.
const SETTLED_S := 5.0

## The brains with an object of his: [the brain, by a weak reference, and the object].
var _brains := []
## Loading this holds the game up for some 35 ms. So he does it in his first second, when nothing happens yet.
var _goes: Script = null


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("army"):
		seat.army = {"since": now, "went": [], "in_groups": 0, "can_come": 0, "went_on": {}, "as_it_is": 0, "stayed": 0, "beside": 0}
	if _goes == null:
		_goes = load(GOES)
	if now < seat.army.since + SETTLED_S:
		return true
	if _goes == null or not _goes.can_instantiate():
		push_error("[fubarfor] %s has errors, so his attacks stay the game's" % GOES)
		return false
	var goes: Object = _object_for(seat.cmd.brain)
	goes.seats[seat.cmd.war.force._k(seat.team)] = seat
	seat.cmd.brain.set_meta(PLACE, goes)
	# The army's attack takes the place of the game's last one, "everything goes". While that lasts, the game ends his
	# other attacks and plans none, and most of the time its men never gather. In the logs of 14 matches it came 120
	# times, for all generals together. It broke off 124 attacks for that, set off 24 times and took something twice.
	load(ROSTER)._sheet[seat.key].ai_close = 0.0
	return true


func paused(stopped: bool) -> void:
	for his: Array in _brains:
		var brain: Object = his[0].get_ref()
		if brain != null:
			brain.set_meta(PLACE, null if stopped else his[1])


func _object_for(brain: Object) -> Object:
	_brains = _brains.filter(func(his: Array) -> bool: return his[0].get_ref() != null)
	for his: Array in _brains:
		if his[0].get_ref() == brain:
			return his[1]
	_brains.append([weakref(brain), _goes.new()])
	return _brains[-1][1]


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("army", {})
	if his.is_empty():
		return ""
	var went := "none"
	if not his.went.is_empty():
		went = "%d (men in each: %s), %d of them in groups" % [
			his.went.size(), " ".join(his.went.map(func(men: int) -> String: return str(men))), his.in_groups]
	return ("attacks of the whole army: %s, %d men could come now, %d attacks went on past enemies on their way"
		+ ", %d set off without having gathered, %d formed although a look held a place, kept gathering by his own rule alone while others answered: %d") % [
			went, his.can_come, his.went_on.size(), his.as_it_is, his.beside, his.stayed]
