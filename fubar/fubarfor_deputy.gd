extends RefCounted
## FUBAR leads your own seat while you fight as a soldier with the mod Foot Soldier, or fly its free camera.
##
## That mod's "AI commander" makes you a spectator, so that the game's general takes your side. But in a skirmish
## the game goes by its list of who plays which side, and nobody leads your men: the mod itself only builds and
## buys a little. So for that long your seat gets a general of its own here, made as the game makes one for a bot
## beside a player, and FUBAR takes it like any other seat. When you command again, that general goes.
##
## fubarfor.gd calls look() every frame, and paused() when the game stops or goes on. The game saves in a pause, and
## for that long nobody sits in your seat: loaded, a match is yours to command.
##
## With the setting "Auto commander" he presses the mod's key for that himself, once, as a match begins.
## Another setting (fubarfor_choices.gd) can give the seat to one of the game's own bots instead. ECHELON gets it as well when an
## update has changed what FUBAR needs of GAMBIT's: somebody always leads.

const MOD := ^"FootSoldierRuntime"
const HIM := "experimental_fubarfor"
const COPY_OF := "experimental_gambit"
## Who leads when he can't. He has shown that he can take a side over in the middle of a match.
const INSTEAD := "experimental_frontal"
const INSTEAD_SAYS := "FUBAR can't lead your seat, so ECHELON does"
const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const WHOLE_SIDE := "user://mods/fubar/fubarfor_general.gd"
## All GAMBITs in a match keep what they remember in variables that they share, by side. These two know every script of his.
const PLAN := "res://scripts/logistics/frontal_general.gd"
const MORE := "res://scripts/logistics/gambit_more.gd"
const MEMORY := "res://scripts/logistics/gambit_memory.gd"
## Where GAMBIT has men and squads down as busy, by their number. Nobody else would give those men a place at a flag.
const POSTS := "res://scripts/logistics/gambit_posts.gd"
const BUSY: Array[StringName] = [&"away", &"by_line", &"running", &"_posts"]
## Two more lists of GAMBIT's, whose keys begin with the side's number. The game doesn't put these away with the rest.
const BY_WORD := {"res://scripts/logistics/gambit_coup.gd": &"_seconds", "res://scripts/logistics/gambit_throws.gd": &"_went"}
## What GAMBIT writes on a squad for good. It would keep the squad out of his plans the next time he leads it.
const MARKS: Array[StringName] = [&"gambit_ambush", &"gambit_visit", &"battle_keep", &"battle_deep", &"battle_beside"]
const ROSTER := "res://scripts/logistics/general_roster.gd"
const BOTS := "res://scripts/logistics/rts_seat.gd"
const NET := "res://scripts/core/net.gd"
const VEHICLE := "res://scripts/vehicles/vehicle.gd"
const SUPPLY := "res://scripts/logistics/ai_supply.gd"
const ATTACKS := "res://scripts/logistics/rts_force.gd"
## What he calls of GAMBIT's, with how many arguments.
const CALLED := {MEMORY: {"_take": 1, "_put": 2}, ATTACKS: {"frontal": 1}, PLAN: {}, MORE: {}, POSTS: {}}
## And what it takes to play as the general of a whole side. Without that he leads your seat like a bot beside a player.
const CALLED_WHOLE := {COMMANDER: {"_step_team": 1, "_step_task": 1, "_run_step": 2, "_take_production": 1, "runs": 1,
	"note_air_strike": 1, "note_hit": 3, "note_death": 1, "note_lorry_lost": 4, "on_side_out": 1}}

## Set anew every frame, so that the mod doesn't build and buy as well: the two would spend your money on different
## plans. When he is gone the mod goes on after that long.
const MOD_WAITS_S := 5.0
## Its own line about the keys stands for 6 s after you become a soldier.
const SAY_AFTER_S := 6.5
## And for 8 s in its free camera.
const SAY_IN_FLIGHT_S := 8.5
const SAY_S := 5.0
## With "Auto commander", so long into a match he takes it. A saved match, loaded, is yours to command.
const NEW_S := 10.0

## Who leads your seat the next time you become a soldier: FUBAR, or one of the game's bots by its id.
var leader := HIM
## The setting "Auto commander": your side is his as soon as a match begins, whether you are a soldier or not.
var at_start := false
var calls: Dictionary = CALLED
var calls_whole: Dictionary = CALLED_WHOLE

## The general in your seat, or null. In a pause he is there, but not in the match.
var cmd: Node = null
## The seat as fubarfor.gd lists it.
var seat := {}

var _game: Node = null
var _team := -1
var _force := -1
var _key := -1
var _sits := false
## The bot the game has down for your seat, and whether FUBAR has taken it from there.
var _bot := COPY_OF
var _his_seat := true
## You have the side to yourself, so FUBAR leads it as a general of a whole side (fubarfor_general.gd).
var _whole := false
## Another GAMBIT, or FUBAR, has a seat on your side. The game keeps apart what the two remember.
var _has_twin := false
## What all GAMBITs remembered before he began, until it is back: see _shared_memory(). And their marks on squads.
var _memory := []
var _their_marks := []
## What he himself has noted in the game's lists and on your squads, while he is out of the match.
var _notes := {}
var _busy := []
var _marks := []
## A script error has ended his command once, so somebody else leads from now on.
var _gives_way := false
## What the log has said already about an update.
var _told := {}
## Whether the side has seats of its own without him, as beside a bot, and whether two bots share it.
var _had_seats := false
var _was_shared := false
## The one side that the menu's setting "Supply" is for, or -1: every seat of a bot, as the game has it.
var _supply_side := -1
## His entry and dials in the game's list of generals, kept through a pause.
var _entry: Variant = null
var _sheet: Variant = null
var _say_in := 0.0
## The match that has begun like that, by the number of its general. From then on the mod's switch is yours.
var _opened := 0
## Whether you were in the mod's free camera a frame ago.
var _flew := false
## The match that isn't down as a watched one for as long as this pause lasts, or null.
var _unmarked: Node = null


## Every frame: he comes when the mod hands your side over, and goes when you take it back. A script error in here (an
## update renamed something) ends the call early, so that it doesn't return true.
func look(him: Node, delta: float) -> bool:
	# A general that went with his match counts as null here, so _sits says that there was one.
	if (_sits or cmd != null) and (not is_instance_valid(_game) or not is_instance_valid(cmd) or cmd.is_queued_for_deletion()):
		# The match is gone. In a pause he wasn't part of it, so nobody has cleared him away.
		if is_instance_valid(cmd) and not cmd.is_inside_tree():
			cmd.queue_free()
		_forget()
	if him.get_tree().paused:
		return true
	var mod := him.get_tree().root.get_node_or_null(MOD)
	_stay_in_flight(mod)
	_take_at_start(him, mod)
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
			mod.say("%s in command" % _name(), SAY_S)
	return true


## When you go from a soldier to the mod's free camera, the mod switches its AI commander off and marks every unit as
## yours. But you can't command from there, so he switches it on again and stays. Only when a flight begins: after
## that the switch is yours.
func _stay_in_flight(mod: Node) -> void:
	var flies: bool = mod != null and mod.get("free_on") == true
	if flies and not _flew and _sits and mod.get("ai_on") == false and mod.has_method(&"set_ai"):
		mod.set_ai(true)
		_mark()
		if mod.ai_on:
			_say_in = SAY_IN_FLIGHT_S
			print("[fubarfor] side %d seat %d: %s stays in command, free camera" % [_team, _force, _name()])
	_flew = flies


## What the mod's own key for its AI commander does, once in a match and never in one that the mod wouldn't do it in.
func _take_at_start(him: Node, mod: Node) -> void:
	if not at_start or mod == null or mod.get("match_on") != true or not mod.has_method(&"set_ai") or _in_a_room(mod):
		return
	var game: Variant = mod.get("game")
	if not _may_be_led(him, game) or game._round_t <= 0.0 or game._round_t > NEW_S or game.rts_commander.get_instance_id() == _opened:
		return
	_opened = game.rts_commander.get_instance_id()
	# You may have been quicker. Then it was your doing, and he doesn't take it a second time.
	if mod.get("ai_on") != false or (mod.has_method(&"operation_mode") and mod.operation_mode()):
		return
	mod.set_ai(true)
	print("[fubarfor] auto commander: %s" % ("your side is handed over" if mod.ai_on else "Foot Soldier doesn't hand over your side in this match"))


func _hands_over(mod: Node) -> bool:
	return mod != null and mod.get("ai_on") == true and not _in_a_room(mod)


## In its own online rooms the mod hands sides over in a way that works, and FUBAR isn't for those.
func _in_a_room(mod: Node) -> bool:
	var rooms: Variant = mod.get("online")
	return is_instance_valid(rooms) and rooms.get("in_play") == true


func _name() -> String:
	return "FUBAR" if _his_seat else load(BOTS).word(_bot)


## Only in a match that FUBAR may play in, and only in a seat that is a person's.
func _may_be_led(him: Node, game: Variant) -> bool:
	if not is_instance_valid(game) or not is_instance_valid(game.rts_commander) or game.match_over or not him._allowed(game):
		return false
	var session: Variant = load(NET).session
	return session != null and game.player_team < session.ai_forces.size() \
		and load(BOTS).person(game, game.player_team, game.player_force)


## False if he can't take the seat for a reason that won't go away.
func _begin(him: Node, mod: Node) -> bool:
	if not _may_be_led(him, mod.get("game")):
		return true
	var game: Node = mod.game
	_game = game
	_team = game.player_team
	_force = game.player_force
	_key = load(BOTS).key(_team, _force)
	_had_seats = load(BOTS).sides.has(_team)
	_was_shared = load(BOTS)._shared.has(_team)
	# A bot that the game no longer has can't lead anybody.
	_his_seat = leader == HIM or load(BOTS).known(leader) == ""
	_bot = COPY_OF if _his_seat else leader
	if _his_seat and (_gives_way or not _finds(calls, INSTEAD_SAYS) or not _has_gambit()):
		_his_seat = false
		_bot = INSTEAD
	_whole = _his_seat and not _had_seats and not game.supply.split(_team) and _finds(calls_whole, "FUBAR opens your match slowly")
	_has_twin = load(BOTS).bots.get(_team, {}).values().has(COPY_OF)
	if _his_seat:
		# Whatever is left of an earlier time or in a loaded match.
		_put_away()
		_let_go()
		_note_memory()
	cmd = load(WHOLE_SIDE if _whole else COMMANDER).new()
	if _whole:
		cmd.strikes = him._parts.has("fubarfor_strikes")
	cmd.name = "RtsSeat_you"
	cmd.seat_team = _team
	cmd.seat_force = _force
	cmd.seat_id = _bot
	_sit()
	cmd.setup(game)
	# His clock would begin now, and he would open the match a second time.
	cmd.economy._t0[_team] = cmd._now() - game._round_t
	for one: Dictionary in him._seats():
		if is_same(one.cmd, cmd):
			seat = one
	if not seat.is_empty() and _his_seat:
		him._take(seat)
		_enter_whole_side()
		if _whole:
			cmd.as_whole_side(cmd.war.force.frontal.bind(_team))
		else:
			load(BOTS).begin(cmd)
			cmd.war.force.frontal(_team)
			load(BOTS).end()
		_remember()
	if seat.is_empty() or (_his_seat and not him._held.any(_is_his)):
		_leave()
		return false
	_say_in = SAY_AFTER_S
	print("[fubarfor] side %d seat %d: %s in command" % [_team, _force, _name()])
	return true


## After a script error of his: whether ECHELON is to lead your seat from now on. If he fails, too, nobody does.
func gives_way() -> bool:
	var goes: bool = _his_seat and not _gives_way
	_gives_way = true
	return goes


## Whether the game still has these, in the shape we know. If not, the log says once what that means.
func _finds(called: Dictionary, without: String) -> bool:
	for path: String in called:
		var has := {}
		if ResourceLoader.exists(path):
			for method: Dictionary in load(path).get_script_method_list():
				has[String(method.name)] = method.args.size()
		for name: String in called[path]:
			if has.get(name, -1) != called[path][name]:
				_tell("an update changed %s in %s: %s" % [name, path.get_file(), without])
				return false
		if has.is_empty():
			_tell("an update took %s away: %s" % [path.get_file(), without])
			return false
	return true


## The game can switch GAMBIT off, and then gives out another general under his id.
func _has_gambit() -> bool:
	if load(ROSTER).general(COPY_OF).id == COPY_OF:
		return true
	_tell("an update switched GAMBIT off: %s" % INSTEAD_SAYS)
	return false


func _tell(what: String) -> void:
	if not _told.has(what):
		print("[fubarfor] " + what)
	_told[what] = true


## You command again, or he may no longer play.
func end(him: Node) -> void:
	# When the game closes, the extender turns him off after he has left the tree. Nothing is saved any more then.
	_mark_again(him.get_tree().root.get_node_or_null(MOD) if him.is_inside_tree() else null)
	if cmd == null:
		_forget()
		return
	if not _sits:
		_sit()
	if _his_seat:
		load(BOTS).begin(cmd)
		for part: String in him._parts:
			him._part_gives_back(part, seat)
		load(BOTS).end()
	him._held = him._held.filter(func(his: Dictionary) -> bool: return not _is_his(his))
	_leave()
	print("[fubarfor] side %d seat %d: you are in command" % [_team, _force])


func paused(him: Node, stopped: bool) -> void:
	var mod := him.get_tree().root.get_node_or_null(MOD)
	if not stopped:
		_mark_again(mod)
	if cmd == null or not is_instance_valid(_game) or not is_instance_valid(cmd) or stopped != _sits:
		return
	if stopped:
		_get_up()
		# The mod has you down as a spectator for as long as a general leads your side. A match saved like that would take
		# you for one after loading it.
		if _game.cfg.spectator:
			_game.cfg.spectator = false
			_unmarked = _game
		return
	_sit()
	# A seat whose general is out of the match counts as lost after a second.
	if _his_seat and not him._held.any(_is_his):
		him._held.append(seat)


## Not if you took command in the pause.
func _mark_again(mod: Node) -> void:
	if is_instance_valid(_unmarked) and _hands_over(mod):
		_unmarked.cfg.spectator = true
	_unmarked = null


func _is_his(held: Dictionary) -> bool:
	return is_same(held, seat)


## Puts him in your seat, by all the lists in which the game keeps a bot's.
func _sit() -> void:
	var bots: Variant = load(BOTS)
	_sits = true
	load(NET).session.ai_forces[_team] |= 1 << _force
	# That makes your seat a bot's for "Supply" as well, which is what the AI gets a delivery. You chose it for the enemy.
	# The game can be told one side only. Against two enemies it stays with its own rule: both get it, and beside a bot
	# your seat does too.
	_supply_side = load(SUPPLY)._shell_team
	if _game.cfg.teams == 2:
		load(SUPPLY)._shell_team = 1 - _team
	bots.bots.get_or_add(_team, {})[_force] = _bot
	bots.sides[_team] = true
	if _entry != null:
		load(ROSTER)._seated[_key] = _entry
		load(ROSTER)._sheet[_key] = _sheet
		_enter_whole_side()
		_take_up()
	_game.add_child(cmd)
	bots.made.append(cmd)
	# Generals on one side take turns with the tables that have one entry a side.
	if bots._home.has(_team):
		bots._shared[_team] = true
	else:
		bots._home[_team] = cmd
		bots._make_resident(_team, cmd)
	_mark()


## In his turn the game looks for him under the side's own number.
func _enter_whole_side() -> void:
	if _whole:
		load(ROSTER)._seated[_team] = load(ROSTER)._seated[_key]
		load(ROSTER)._sheet[_team] = load(ROSTER)._sheet.get(_key, {})


## When a GAMBIT begins, the game clears what all of them remember, as they usually begin together. He comes in the middle
## of a match, so an enemy GAMBIT would forget his plans, and so would one beside him. What was in every such variable before
## he begins: [script, name, value, what the value held]. The game also takes marks off their squads then.
func _note_memory() -> void:
	var scripts := {}
	_find_scripts([load(PLAN), load(MORE)], scripts)
	for script: Script in scripts:
		for variable: Dictionary in script.get_property_list():
			if variable.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				var value: Variant = script.get(variable.name)
				_memory.append([script, variable.name, value, value.duplicate() if value is Dictionary or value is Array else null])
	_their_marks = _marks_on(false)


func _find_scripts(among: Array, found: Dictionary) -> void:
	for one: Variant in among:
		if one is Array:
			_find_scripts(one, found)
		elif one is GDScript and not found.has(one) and (one.resource_path == PLAN or one.resource_path.get_file().begins_with("gambit_")):
			found[one] = true
			_find_scripts(one.get_script_constant_map().values(), found)


## Puts it back, beside what he has noted himself by now. Beside another GAMBIT the notes under your side are that one's: the
## game keeps the two apart, but not in every list, and there that one was first.
func _remember() -> void:
	if _memory.is_empty():
		return
	var notes: Dictionary = load(MEMORY)._take(_team)
	for row: Array in _their_marks:
		if is_instance_valid(row[0]):
			row[0].set_meta(row[1], row[2])
	_their_marks = []
	var memory := _memory
	_memory = []
	for row: Array in memory:
		var now: Variant = row[0].get(row[1])
		if row[3] == null:
			if not is_same(now, row[2]):
				row[0].set(row[1], row[2])
			continue
		var his: Variant = now.duplicate() if now is Dictionary else {}
		row[2].assign(row[3])
		if row[2] is Dictionary and his.has(_team) and not _has_twin:
			row[2][_team] = his[_team]
		if not is_same(now, row[2]):
			row[0].set(row[1], row[2])
	load(MEMORY)._put(_team, notes)


## GAMBIT's marks on your squads, or on everybody else's: [squad, mark, value].
func _marks_on(yours: bool) -> Array:
	var out := []
	for sq: Variant in _game.squads:
		if is_instance_valid(sq) and _leads(sq) == yours:
			for mark: StringName in MARKS:
				if sq.has_meta(mark):
					out.append([sq, mark, sq.get_meta(mark)])
	return out


## A squad, a man, or what the man does his thinking with: GAMBIT's lists have all three.
func _leads(o: Variant) -> bool:
	var who: Variant = o if "team" in o else o.get("body")
	return is_instance_valid(who) and who.team == _team and (not _had_seats or load(BOTS).seat_of(who) == _force)


## A saved match has everything in it that he notes in lists of the game's or on squads. So while he is out of the match,
## that is, too. Beside another GAMBIT the game itself has put his notes away after his turn, and those there aren't his.
func _put_away() -> void:
	_marks = _marks_on(true)
	for row: Array in _marks:
		row[0].remove_meta(row[1])
	for list: StringName in BUSY:
		var busy: Variant = load(POSTS).get(list)
		for id: Variant in busy.keys() if busy is Dictionary else []:
			var one: Variant = instance_from_id(id)
			if one != null and _leads(one):
				_busy.append([busy, id, busy[id]])
				busy.erase(id)
	if _has_twin:
		return
	_notes = load(MEMORY)._take(_team)
	for path: String in BY_WORD:
		var list: Variant = load(path).get(BY_WORD[path]) if ResourceLoader.exists(path) else null
		for key: Variant in list.keys() if list is Dictionary else []:
			if str(key).begins_with("%d:" % _team):
				_busy.append([list, key, list[key]])
				list.erase(key)


func _take_up() -> void:
	for row: Array in _marks:
		if is_instance_valid(row[0]):
			row[0].set_meta(row[1], row[2])
	for row: Array in _busy:
		row[0][row[1]] = row[2]
	if not _notes.is_empty():
		load(MEMORY)._put(_team, _notes)
	_let_go()


func _let_go() -> void:
	_marks = []
	_busy = []
	_notes = {}


## Takes him out again, so that the lists are as they were.
func _get_up() -> void:
	var bots: Variant = load(BOTS)
	_sits = false
	if _his_seat:
		_put_away()
	load(NET).session.ai_forces[_team] &= ~(1 << _force)
	load(SUPPLY)._shell_team = _supply_side
	bots.bots[_team].erase(_force)
	if bots.bots[_team].is_empty():
		bots.bots.erase(_team)
	if not _had_seats:
		bots.sides.erase(_team)
	_entry = load(ROSTER)._seated.get(_key)
	_sheet = load(ROSTER)._sheet.get(_key, {})
	load(ROSTER)._seated.erase(_key)
	load(ROSTER)._sheet.erase(_key)
	if _whole:
		load(ROSTER)._seated.erase(_team)
		load(ROSTER)._sheet.erase(_team)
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
	_remember()
	cmd.queue_free()
	_forget()


func _forget() -> void:
	if _sits:
		# The match went with him in it. All the other lists go with a match, but this stays set for the next one.
		load(SUPPLY)._shell_team = _supply_side
	cmd = null
	seat = {}
	_let_go()
	_memory = []
	_their_marks = []
	_game = null
	_entry = null
	_sheet = null
	_sits = false
