extends RefCounted
## FUBAR leads your own seat while you fight as a soldier with the mod Foot Soldier.
##
## That mod's "AI commander" makes you a spectator, so that the game's general takes your side. But in a skirmish
## the game goes by its list of who plays which side, and nobody leads your men: the mod itself only builds and
## buys a little. So for that long your seat gets a general of its own here, made as the game makes one for a bot
## beside a player, and FUBAR takes it like any other seat. When you command again, that general goes.
##
## fubarfor.gd calls look() every frame, and paused() when the game stops or goes on. The game saves in a pause, and
## for that long nobody sits in your seat: loaded, a match is yours to command.

const MOD := ^"FootSoldierRuntime"
const COPY_OF := "experimental_dem"
const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const ROSTER := "res://scripts/logistics/general_roster.gd"
const BOTS := "res://scripts/logistics/rts_seat.gd"
const NET := "res://scripts/core/net.gd"
const VEHICLE := "res://scripts/vehicles/vehicle.gd"

## Set anew every frame, so that the mod doesn't build and buy as well: the two would spend your money on different
## plans. When he is gone the mod goes on after that long.
const MOD_WAITS_S := 5.0
## Its own line about the keys stands for 6 s after you become a soldier.
const SAY_AFTER_S := 6.5
const SAY_S := 5.0

## The general in your seat, or null. In a pause he is there, but not in the match.
var cmd: Node = null
## The seat as fubarfor.gd lists it.
var seat := {}

var _game: Node = null
var _team := -1
var _force := -1
var _key := -1
var _sits := false
## Whether the side has seats of its own without him, as beside a bot, and whether two bots share it.
var _had_seats := false
var _was_shared := false
## His entry and dials in the game's list of generals, kept through a pause.
var _entry: Variant = null
var _sheet: Variant = null
var _say_in := 0.0


## Every frame: he comes when the mod hands your side over, and goes when you take it back. A script error in here (an
## update renamed something) ends the call early, so that it doesn't return true.
func look(him: Node, delta: float) -> bool:
	if cmd != null and (not is_instance_valid(_game) or not is_instance_valid(cmd) or cmd.is_queued_for_deletion()):
		# The match is gone. In a pause he wasn't part of it, so nobody has cleared him away.
		if is_instance_valid(cmd) and not cmd.is_inside_tree():
			cmd.queue_free()
		_forget()
	if him.get_tree().paused:
		return true
	var mod := him.get_tree().root.get_node_or_null(MOD)
	if not _hands_over(mod):
		end(him)
		return true
	if cmd == null and _begin(him, mod) != true:
		return false
	if cmd == null:
		return true
	if "_commander_t" in mod:
		mod._commander_t = MOD_WAITS_S
	if _say_in > 0.0:
		_say_in -= delta
		if _say_in <= 0.0 and mod.has_method(&"say"):
			mod.say("FUBAR leads your side while you fight", SAY_S)
	return true


## In its own online rooms the mod hands sides over in a way that works, and FUBAR isn't for those.
func _hands_over(mod: Node) -> bool:
	if mod == null or mod.get("ai_on") != true:
		return false
	var rooms: Variant = mod.get("online")
	return not is_instance_valid(rooms) or rooms.get("in_play") != true


## Only in a match that FUBAR may play in, and only in a seat that is a person's.
func _begin(him: Node, mod: Node) -> bool:
	var game: Variant = mod.get("game")
	if not is_instance_valid(game) or not is_instance_valid(game.rts_commander) or game.match_over or not him._allowed(game):
		return true
	var session: Variant = load(NET).session
	if session == null or game.player_team >= session.ai_forces.size() \
			or not load(BOTS).person(game, game.player_team, game.player_force):
		return true
	_game = game
	_team = game.player_team
	_force = game.player_force
	_key = load(BOTS).key(_team, _force)
	_had_seats = load(BOTS).sides.has(_team)
	_was_shared = load(BOTS)._shared.has(_team)
	cmd = load(COMMANDER).new()
	cmd.name = "RtsSeat_you"
	cmd.seat_team = _team
	cmd.seat_force = _force
	cmd.seat_id = COPY_OF
	_sit()
	cmd.setup(game)
	# His clock would begin now, and he would open the match a second time.
	cmd.economy._t0[_team] = cmd._now() - game._round_t
	for one: Dictionary in him._seats():
		if is_same(one.cmd, cmd):
			seat = one
	if not seat.is_empty():
		him._take(seat)
	if not him._held.any(_is_his):
		_leave()
		return false
	_say_in = SAY_AFTER_S
	print("[fubarfor] side %d seat %d is yours: he leads it while you fight as a soldier" % [_team, _force])
	return true


## You command again, or he may no longer play.
func end(him: Node) -> void:
	if cmd == null:
		return
	if not _sits:
		_sit()
	load(BOTS).begin(cmd)
	for part: String in him._parts:
		him._part_gives_back(part, seat)
	load(BOTS).end()
	him._held = him._held.filter(func(his: Dictionary) -> bool: return not _is_his(his))
	_leave()
	print("[fubarfor] side %d seat %d is yours to command again" % [_team, _force])


func paused(him: Node, stopped: bool) -> void:
	if cmd == null or not is_instance_valid(_game) or not is_instance_valid(cmd) or stopped != _sits:
		return
	if stopped:
		_get_up()
		# The mod has you down as a spectator. A match saved like that would take you for one after loading it.
		_game.cfg.spectator = false
		return
	# Not if you took command in the pause.
	if _hands_over(him.get_tree().root.get_node_or_null(MOD)):
		_game.cfg.spectator = true
	_sit()
	# A seat whose general is out of the match counts as lost after a second.
	if not him._held.any(_is_his):
		him._held.append(seat)


func _is_his(held: Dictionary) -> bool:
	return is_same(held, seat)


## Puts him in your seat, by all the lists in which the game keeps a bot's.
func _sit() -> void:
	var bots: Variant = load(BOTS)
	_sits = true
	load(NET).session.ai_forces[_team] |= 1 << _force
	bots.bots.get_or_add(_team, {})[_force] = COPY_OF
	bots.sides[_team] = true
	if _entry != null:
		load(ROSTER)._seated[_key] = _entry
		load(ROSTER)._sheet[_key] = _sheet
	_game.add_child(cmd)
	bots.made.append(cmd)
	# Generals on one side take turns with the tables that have one entry a side.
	if bots._home.has(_team):
		bots._shared[_team] = true
	else:
		bots._home[_team] = cmd
		bots._make_resident(_team, cmd)
	_mark()


## Takes him out again, so that the lists are as they were.
func _get_up() -> void:
	var bots: Variant = load(BOTS)
	_sits = false
	load(NET).session.ai_forces[_team] &= ~(1 << _force)
	bots.bots[_team].erase(_force)
	if bots.bots[_team].is_empty():
		bots.bots.erase(_team)
	if not _had_seats:
		bots.sides.erase(_team)
	_entry = load(ROSTER)._seated.get(_key)
	_sheet = load(ROSTER)._sheet.get(_key, {})
	load(ROSTER)._seated.erase(_key)
	load(ROSTER)._sheet.erase(_key)
	bots.made.erase(cmd)
	if is_same(bots._home.get(_team), cmd):
		bots._make_resident(_team, null)
		for table: Dictionary in bots._tables():
			table.erase(_team)
		bots._home.erase(_team)
		bots._resident.erase(_team)
	else:
		bots._make_resident(_team, bots._home[_team])
		if not _was_shared:
			bots._shared.erase(_team)
	if cmd.is_inside_tree():
		_game.remove_child(cmd)
	_mark()


## Who commands what on your side, by the game's own rule. Generals leave alone what is marked as a player's. When
## you command again, the mod marks the whole side as yours, and a bot beside you would never use its men again.
func _mark() -> void:
	var bots: Variant = load(BOTS)
	for sq: Variant in _game.squads:
		if is_instance_valid(sq) and sq.team == _team:
			sq.player = bots.person_squad(_game, sq)
	for v: Variant in _game.vehicles:
		if is_instance_valid(v) and v.team == _team:
			# Supply lorries run by themselves, also those of a player.
			v.player = v.kind != load(VEHICLE).Kind.TRUCK and bots.person(_game, _team, v.force)


func _leave() -> void:
	_get_up()
	cmd.queue_free()
	_forget()


func _forget() -> void:
	cmd = null
	seat = {}
	_game = null
	_entry = null
	_sheet = null
	_sits = false
