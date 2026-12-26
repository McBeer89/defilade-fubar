extends Node
## FUBAR, our own skirmish general for Defilade: DEM playing under fog of war, with his
## shortcomings fixed and with aims of his own. What he does differently is in "His army" below and
## in his other parts.
##
## The mod loader (../loader) adds this script to the game at startup, or main.gd does when the Defilade
## Script Extender runs him as one of its mods. It does three jobs:
## - In the menu, it adds FUBAR to the bots a seat's button steps through, after DEM.
## - In a match, it puts him in the seats picked for him: DEM's numbers and switches under
##   an id of his own, so our changes reach only him. A seat that says DEM is the real DEM.
## - While he plays, it runs his army better than DEM does (see "His army"), with the help of
##   his other parts: a script each, beside this one (PARTS).
## With the mod Foot Soldier he also leads your own seat while you fight as a soldier (DEPUTY).
## Under the script extender the player has a few settings (CHOICES).
##
## The game only accepts the bots on its own fixed list. So the game itself still has DEM
## down for his seats, and this file remembers which ones are his (PICKS). A match you play
## runs in a process of its own, which reads that file too, unless the script extender keeps it
## in the game's window.
##
## No game file or table entry is changed. His seat gets a changed copy of its entry, and his
## switches are a copy of DEM's. The game ties DEM's opening to DEM's id, so FUBAR has one of his
## own (fubarfor_economy.gd and fubarfor_flags.gd).
##
## Offline only: he can't be picked in a multiplayer lobby, he stays out of any match he can't
## prove is yours alone, and his seat goes back to DEM if another player connects.
##
## It also prints one line a minute for every seat, tagged [fubarfor].

## The public installer shows this too. Raise it with every version that goes out.
const VERSION := "0.1.36"
## Saved matches have his id, so that keeps the name he had first, and so do the files.
const ID := "experimental_fubarfor"
const TITLE := "FUBAR"
const COPY_OF := "experimental_dem"
const PICKS := "user://mods/fubar/fubarfor_seats.json"
## He is in this group of nodes, so that a second copy of him notices.
const GROUP := &"fubar"

const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const ROSTER := "res://scripts/logistics/general_roster.gd"
const SWITCHES := "res://scripts/logistics/exp_general.gd"
const BOTS := "res://scripts/logistics/rts_seat.gd"
const ARMY_CAP := "res://scripts/logistics/army_cap.gd"
const NET := "res://scripts/core/net.gd"
const MATCH_SEATS := "res://scripts/core/match_seats.gd"
const CONFIG := "res://scripts/core/match_config.gd"
const MP_SPLIT := "res://scripts/core/mp_split.gd"
const MENU := "res://scripts/ui/tester_menu.gd"
const LOBBY_PAGE := "res://scripts/ui/lobby_page.gd"
const SETTINGS := "res://scripts/core/rts_settings.gd"
const FACILITY := "res://scripts/logistics/facility.gd"
const REFILL := "res://scripts/ai/squad_refill.gd"
const VEHICLE := "res://scripts/vehicles/vehicle.gd"
const SQUAD_BOOK := "res://scripts/core/squad_book.gd"
const MADE_FORCE := "res://scripts/core/made_force.gd"
const RETREAT := "res://scripts/ai/tactical_retreat.gd"
const FORCE := "res://scripts/logistics/rts_force.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"

## His other parts, added when their files are there. Each has run(seat, now) -> bool, called
## every second of the match like the parts below, and line(seat) -> String for the log. One with
## paused(stopped) as well hears at once when the game stops, and when it goes on. One that changes
## his numbers outside his dials needs give_back(seat), to put back DEM's when the seat goes to him.
const PARTS_DIR := "user://mods/fubar/"
const PARTS: Array[String] = ["fubarfor_strikes", "fubarfor_antiair", "fubarfor_air", "fubarfor_flags",
	"fubarfor_economy", "fubarfor_sites", "fubarfor_outposts", "fubarfor_trucks", "fubarfor_digging", "fubarfor_attacks",
	"fubarfor_hunt", "fubarfor_assault", "fubarfor_onward", "fubarfor_mend", "fubarfor_tanks", "fubarfor_relief", "fubarfor_army", "fubarfor_posts",
	"fubarfor_gunners", "fubarfor_mass", "fubarfor_ways",
	"fubarfor_stuck", "fubarfor_guards", "fubarfor_rescue", "fubarfor_alarm", "fubarfor_guns", "fubarfor_works", "fubarfor_squads",
	"fubarfor_diggers", "fubarfor_plan", "fubarfor_vehicles", "fubarfor_hold"]
const DEPUTY := PARTS_DIR + "fubarfor_deputy.gd"
const CHOICES := PARTS_DIR + "fubarfor_choices.gd"
const TUNED := PARTS_DIR + "fubarfor_tuned.gd"
## After so many ms his turn stops, and goes on in the next frame. In one piece it would hold the game up for 15 to
## 20 ms every second, and twice that with a second FUBAR in the match. No step is cut in two. Those up to TOGETHER stay
## in one frame, because two of them set the same dial, and the game could buy in between.
const FRAME_MS := 2.0
const TOGETHER := "fubarfor_economy"

## What the menu calls a seat with no bot, and the row that only its page of seats has.
const NOBODY := "EMPTY"
const SEATS_PAGE_ROW := "Teams"
## The menu's one-line summary has this before the bot's name. A seat's own button doesn't.
const SUMMARY_MARK := "·"

## The game numbers a seat 1000 and up; an entry below that is one general for a whole side.
const FIRST_SEAT_KEY := 1000
const LOOKS := 30
const LINE_EVERY_S := 60.0
## The game's match log cuts a line off a little after this many characters.
const LINE_MOST := 400

## DEM's switches he does without. With a full manpower pool, men_first buys infantry past
## every limit and starts no new base. And digger_out sends a digger along with a base party, once and
## into any danger: fubarfor_economy.gd does that better. And base_watch posts squads at quiet bases, seven men on
## average, who hardly ever saved one (fubarfor_guards.gd).
const SWITCHED_OFF: Array[String] = ["men_first", "digger_out", "base_watch"]
## The game's own fog switch, which only ECHELON has among the bots in the menu. Without it a
## general is told where every enemy is.
const SWITCHED_ON: Array[String] = ["honest"]
## His own numbers. No anti-tank missile teams: in 19 recorded matches 49 of them, at 700 each,
## destroyed two vehicles. Rocket men, at some 130 for three, destroyed 33 tanks and carriers, and he
## has up to eight of them.
const DIALS := {"ai_atgm_max": 0}
## The share of his army places meant for fighting vehicles, and for how many of those still
## missing he keeps places free. More would leave him short of the men a new base asks for.
const VEHICLE_SHARE := 0.28
const VEHICLES_KEPT := 3
## A worn squad gets one man at a time, this far apart.
const REFILL_EVERY_S := 6.0
## A base party must get this much nearer, in metres, to count as still on its way: the game's
## own measure (STAKE_GAIN).
const PARTY_STEP := 4.0
## A retreat ends when, out of contact, the squad hasn't got this much nearer in this time.
const RETREAT_STEP := 10.0
const RETREAT_STALL_S := 30.0
## With this much more in the bank than he keeps in hand or saves, defences no longer wait for
## their share of income.
const SPARE_BANK := 900.0

## The battle of a match you play runs headless, for your own window to join.
var _battle_process := DisplayServer.get_name() == "headless"
## Where the game's script for a lobby's battle process is. The tests point it elsewhere.
var _mp_split := MP_SPLIT
var _why := ""

var _menu: Node = null
var _menu_stale := false
var _menu_told := false
## The menu's seats in its own order: the bot in each, and which ones are his (by index).
var _words: Array = []
var _his: Array = []

var _commanders: Array = []
var _looks_left := 0
## The seats picked for him in this match: [side, seat], or [side, -1] for a whole side.
var _wanted: Array = []
## The seats he holds: each one as _seats() lists it, plus what to put back.
var _held: Array[Dictionary] = []
var _next_line := 0.0
var _army_ran_at := -1.0
var _frame_ms := FRAME_MS
## His turns of this second that aren't done yet, each with the steps still to come.
var _left: Array[Dictionary] = []
## What the game's running clock said when this match began.
var _began := 0.0
## The parts of his army code that failed, and so are off until the game restarts.
var _off := {}
## His other parts by name.
var _parts := {}
## Puts him in your seat while you fight as a soldier.
var _deputy: Object = null
## The player's settings in the script extender's menu.
var _choices: Object = null
## Says in the log whether the game still gives him the numbers he was tuned on.
var _tuned: Object = null


func _ready() -> void:
	if get_tree().has_group(GROUP):
		# The loader and the script extender have both started him.
		print("[fubarfor] he runs already, so this second copy does nothing")
		queue_free()
		return
	add_to_group(GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_picks()
	_load_parts()
	var timer := Timer.new()
	timer.autostart = true
	timer.timeout.connect(_on_tick)
	add_child(timer)
	add_child(PauseWatch.new())
	get_tree().node_added.connect(_on_node_added)
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
		_on_node_added(n)
	print("[fubarfor] loaded: FUBAR %s. Pick him with a seat's bot button, after DEM. Other parts: %s" % [
		VERSION, ", ".join(_parts.keys()) if not _parts.is_empty() else "none"])


func _load_parts() -> void:
	for part in PARTS:
		var made := _load_part(PARTS_DIR + part + ".gd")
		if made != null:
			_parts[part] = made
	_deputy = _load_part(DEPUTY)
	_choices = _load_part(CHOICES)
	_tuned = _load_part(TUNED)


## The script extender's menu can have lines of his. Without the extender nobody calls this.
func offer(api: Object) -> void:
	if _choices != null:
		_choices.offer(self, api)


func _load_part(path: String) -> Object:
	# Also true for one that main.gd has loaded from another folder under this path.
	if not ResourceLoader.exists(path):
		return null
	var script: Script = load(path)
	if script == null or not script.can_instantiate():
		push_error("[fubarfor] %s has errors, so he plays without it" % path)
		return null
	return script.new()


## The script extender turns him off, or is about to start him anew: his seats go to DEM.
func stop() -> void:
	_why = "he was turned off"
	# A match that ended since he last looked has nothing to give back.
	_held_now()
	_give_back()
	_left.clear()
	if not _menu_open():
		return
	var rows := _rows()
	for i: int in _his:
		if i < rows.size():
			_show_word(rows[i], _dem())
	_his = []
	if rows.is_empty():
		_show_summary()


func _on_pause(stopped: bool) -> void:
	if _deputy != null and not stopped:
		_deputy.paused(self, false)
	for part: Object in _parts.values():
		if part.has_method("paused"):
			part.paused(stopped)
	if _deputy != null and stopped:
		_deputy.paused(self, true)


func _on_node_added(n: Node) -> void:
	if n is Button and not _menu_stale and _menu_open():
		_menu_stale = true
		_read_menu.call_deferred()
	var s: Script = n.get_script()
	if s == null:
		return
	if s.resource_path == MENU:
		_menu = n
		if _choices != null:
			_choices.menu_up(n)
	elif s.resource_path == COMMANDER:
		_commanders = _commanders.filter(_is_live)
		if not _commanders.has(n):
			_commanders.append(n)
		if _commanders.size() == 1 and not (_deputy != null and _deputy.cmd == n):
			# A new match. Plan it now, before the game deals out the generals, and take his
			# seats once they are in.
			_looks_left = LOOKS
			_wanted = []
			_plan_match()
			_take_seats.call_deferred()
			if _choices != null:
				_choices.match_up()


func _on_tick() -> void:
	if _menu_open():
		_read_menu()
	if _looks_left > 0:
		_looks_left -= 1
		_take_seats()
	_resume_seats()
	if _held_now().is_empty():
		return
	if not _allowed(_held[0].cmd.game):
		_give_back()
		return
	if _rests():
		return
	var now := _match_s(_held[0].cmd.game)
	if now != _army_ran_at:
		if not _left.is_empty():
			# In a game this slow there weren't enough frames for the last ones.
			_go_on(INF)
		_army_ran_at = now
		for seat in _held:
			_left.append(_turn(seat, now))
	_go_on(_frame_ms)


func _process(delta: float) -> void:
	if _deputy != null and _deputy.look(self, delta) != true:
		print("[fubarfor] he can't lead your seat while you fight as a soldier: the script error above says why")
		_deputy.end(self)
		_deputy = null
	if _left.is_empty():
		return
	if _held_now().is_empty() or _rests():
		_left.clear()
	else:
		_go_on(_frame_ms)


## The game saves in a pause, and his parts have put away then what a save mustn't have. Once a
## match is decided the game's generals stand still, and nobody clears the dead from their books.
func _rests() -> bool:
	return get_tree().paused or _held[0].cmd.game.get("match_over")


func _say_minute(now: float) -> void:
	_next_line = now + LINE_EVERY_S
	for seat: Dictionary in _seats():
		for line: String in [_seat_line(seat, now), _job_line(seat, now)]:
			for piece in _pieces(line):
				print(piece)
	# Last, so a script error in here costs nothing else.
	for said in _defence_lines(now):
		print(said)


# --- The menu ---

## A click on a seat that says DEM makes it his, and the game never sees that click. The next
## click makes it DEM again and goes through, so the game steps on from DEM as it always does.
func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT or not _menu_open():
		return
	var under := get_viewport().gui_get_hovered_control()
	if under == null:
		return
	var rows := _rows()
	for i in rows.size():
		var b: Button = rows[i].button
		if (b != under and not b.is_ancestor_of(under)) or b.disabled:
			continue
		if rows[i].word != _dem():
			return
		_read_menu()
		if _his.has(i):
			_his.erase(i)
			_show_word(rows[i], _dem())
		else:
			_his.append(i)
			_show_word(rows[i], TITLE)
			get_viewport().set_input_as_handled()
		_save_picks()
		return


func _menu_open() -> bool:
	return is_instance_valid(_menu) and _menu.is_inside_tree() and _menu.visible


## Reads the seats the menu shows now, and puts his name back on his: the menu makes its
## buttons anew after every click. Changing the number of seats clears his picks.
func _read_menu() -> void:
	_menu_stale = false
	if not _menu_open():
		return
	if _choices != null:
		_choices.look()
	var rows := _rows()
	if rows.is_empty():
		_show_summary()
		_tell_unreadable_page()
		return
	var words := rows.map(func(r: Dictionary) -> String: return r.word)
	var his := _his.filter(func(i: int) -> bool:
		return words.size() == _words.size() and words[i] == _dem())
	if words != _words or his != _his:
		_words = words
		_his = his
		_save_picks()
	for i: int in _his:
		_show_word(rows[i], TITLE)


## Every seat button on show, in the menu's order: its button, the bot's word, and the texts
## that say it ([node, property, what comes before the word]).
func _rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not _seats_page_open():
		return out
	for b in _buttons():
		var word := ""
		var parts := []
		for t: Array in _texts(b):
			for w: String in _bot_words():
				if (t[2] == w or t[2].ends_with(" " + w)) and not t[2].contains(SUMMARY_MARK):
					word = w
					parts.append([t[0], t[1], t[2].trim_suffix(w)])
		if word != "":
			out.append({"button": b, "word": _dem() if word == TITLE else word, "parts": parts})
	return out


## The menu's buttons on show. For a moment after a click, the page it is replacing is there
## as well, marked for deletion: those don't count. Nor do a multiplayer lobby's: he isn't
## for those.
func _buttons() -> Array[Button]:
	var out: Array[Button] = []
	for b: Button in _menu.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not _is_off_limits(b):
			out.append(b)
	return out


func _is_off_limits(n: Node) -> bool:
	while n != null and n != _menu:
		var s: Script = n.get_script()
		if n.is_queued_for_deletion() or (s != null and s.resource_path == LOBBY_PAGE):
			return true
		n = n.get_parent()
	return false


## The texts on a button and on what is inside it: [node, property, text]. A script's own
## variables only count when no plain text is there, in case the button draws itself.
func _texts(b: Button) -> Array:
	var plain := []
	var own := []
	for n: Node in [b] + b.find_children("*", "", true, false):
		if "text" in n and n.text is String and n.text != "":
			plain.append([n, "text", n.text])
		var s: Script = n.get_script()
		if s != null:
			for p in s.get_script_property_list():
				if p.type == TYPE_STRING and n.get(p.name) != "":
					own.append([n, p.name, n.get(p.name)])
	return plain if not plain.is_empty() else own


func _seats_page_open() -> bool:
	return _buttons().any(func(b: Button) -> bool:
		return _texts(b).any(func(t: Array) -> bool: return t[2].begins_with(SEATS_PAGE_ROW)))


func _show_word(row: Dictionary, word: String) -> void:
	for part: Array in row.parts:
		if part[0].get(part[1]) != part[2] + word:
			part[0].set(part[1], part[2] + word)
			if part[0] is CanvasItem:
				part[0].queue_redraw()


## The front page sums up a match against one bot as "1v1 · DEM": say whose seat it is.
func _show_summary() -> void:
	if _words.filter(func(w: String) -> bool: return w != NOBODY) != [_dem()]:
		return
	var parts := []
	for b in _buttons():
		for t: Array in _texts(b):
			for w: String in [_dem(), TITLE]:
				if t[2].contains(SUMMARY_MARK) and t[2].ends_with(" " + w):
					parts.append([t[0], t[1], t[2].trim_suffix(w)])
	_show_word({"parts": parts}, _dem() if _his.is_empty() else TITLE)


func _dem() -> String:
	return load(BOTS).word(COPY_OF)


func _bot_words() -> Array:
	var bots: Variant = load(BOTS)
	return bots.ids().map(func(id: String) -> String: return bots.word(id)) + [NOBODY, TITLE]


## If the page of seats is open and none could be read, he can't be picked. Say what is there.
func _tell_unreadable_page() -> void:
	if _menu_told or not _seats_page_open():
		return
	_menu_told = true
	print("[fubarfor] can't read the menu's seat buttons, so he can't be picked. What it shows:")
	for b in _buttons():
		print("[fubarfor]   %s %s" % [b.get_path(), _texts(b).map(func(t: Array) -> String: return "%s=%s" % [t[1], t[2]])])


func _save_picks() -> void:
	DirAccess.make_dir_recursive_absolute(PICKS.get_base_dir())
	var f := FileAccess.open(PICKS, FileAccess.WRITE)
	if f == null:
		push_error("[fubarfor] can't save his seats to %s: %s" % [PICKS, error_string(FileAccess.get_open_error())])
		return
	f.store_string(JSON.stringify({"seats": _words, "his": _his}))
	if _choices != null:
		_choices.picked()


func _load_picks() -> void:
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(PICKS)) if FileAccess.file_exists(PICKS) else null
	if not saved is Dictionary or not saved.get("seats") is Array or not saved.get("his") is Array:
		return
	_words = saved.seats
	# JSON has no whole numbers, so the indexes come back as 2.0.
	_his = saved.his.map(func(i: Variant) -> int: return int(i))


# --- The match ---

## Finds his seats in the match that is starting. The game gives a side to a single general
## when all its bots are the same, so a side with both DEM and him is split into seats first. Two
## of him stay one general with both headquarters, as two ECHELONs do: split, they were weaker.
func _plan_match() -> void:
	_load_picks()
	var game: Variant = _commanders[-1].get_parent()
	if _choices != null:
		_choices.match_begins(game)
	# No session means no bot seats: the campaign, say.
	if (_his.is_empty() and (_choices == null or not _choices.his_mine)) or load(NET).session == null:
		return
	if not _allowed(game):
		print("[fubarfor] staying out of this match: %s" % _why)
		return
	var session: Variant = load(NET).session
	var places: Variant = load(MATCH_SEATS)
	var bots: Variant = load(BOTS)
	var seats: Array = session.seat_bots.keys().filter(func(s: String) -> bool: return session.seat_place.has(s))
	seats.sort_custom(func(a: String, b: String) -> bool:
		return [places.seat_side(a), places.seat_place(a)] < [places.seat_side(b), places.seat_place(b)])
	var by_side := {}
	if not Array(session.human_sides).has(true) and not seats.is_empty():
		# The menu's page leaves out the first seat: it's yours. When you only watch, a bot has it.
		var yours: String = seats.pop_front()
		if _choices != null and _choices.his_to_watch(yours, session.seat_bots[yours]):
			by_side[places.seat_side(yours)] = [int(session.seat_place[yours])]
	var here := seats.map(func(s: String) -> String: return bots.word(session.seat_bots[s]))
	var picked := _words.filter(func(w: String) -> bool: return w != NOBODY)
	if here != picked and not _his.is_empty():
		print("[fubarfor] %s: its bots are %s, and he was picked among %s" % [
			"staying out of this match" if by_side.is_empty() else "he plays only your seat in this match", here, picked])
	var nth := 0
	for i in _words.size():
		if _words[i] == NOBODY or here != picked:
			continue
		if _his.has(i):
			by_side.get_or_add(places.seat_side(seats[nth]), []).append(int(session.seat_place[seats[nth]]))
		nth += 1
	for side: int in by_side:
		if bots.side_ids.has(side):
			if by_side[side].size() == bots.bots[side].size():
				_wanted.append([side, -1])
				continue
			bots.side_ids.erase(side)
			bots.sides[side] = true
		for force: int in by_side[side]:
			_wanted.append([side, force])


func _take_seats() -> void:
	if _wanted.is_empty():
		_looks_left = 0
		return
	for seat: Dictionary in _seats():
		if _wanted.has([seat.team, seat.force]) and seat.entry.id == COPY_OF:
			_wanted.erase([seat.team, seat.force])
			_take(seat)
			if _tuned != null:
				_tuned.look(self, seat)
	if _looks_left == 0 and not _wanted.is_empty():
		print("[fubarfor] no DEM turned up in his seat (side, seat): %s" % [_wanted])
		_wanted = []


## A saved match comes back with his seats under his id already, in records of the game's own
## making, whatever the menu says now. His switches aren't in the save.
func _resume_seats() -> void:
	var held := _held_now().map(func(h: Dictionary) -> int: return h.key)
	for seat: Dictionary in _seats():
		if seat.entry.id == ID and not held.has(seat.key):
			_wanted.erase([seat.team, seat.force])
			_resume(seat)
			if _choices != null:
				_choices.resumed(seat)


## Every seated general in the running match, the game's own order kept.
func _seats() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_commanders = _commanders.filter(_is_live)
	if _commanders.is_empty():
		return out
	var seated: Dictionary = load(ROSTER)._seated
	for c: Variant in _commanders:
		if c.game == null:
			continue
		if c.seat_force >= 0:
			var key: int = load(BOTS).key(c.seat_team, c.seat_force)
			if seated.has(key):
				# On a side with one seat, like yours in a 1v1, the game doesn't number the bases: all of them are his.
				out.append({"cmd": c, "key": key, "team": c.seat_team,
					"force": c.seat_force if c.net.split(c.seat_team) else -1, "entry": seated[key]})
			continue
		for key: int in seated:
			if key < FIRST_SEAT_KEY:
				out.append({"cmd": c, "key": key, "team": key, "force": -1, "entry": seated[key]})
	return out


func _is_live(c: Variant) -> bool:
	return is_instance_valid(c) and c.is_inside_tree() and not c.is_queued_for_deletion()


## True only when no other player can be in this match: one in the game's own window without any
## networking or lobby, or one you play alone in the battle's process. A script error in here (a game
## update renamed something) ends the call early, and that also returns false: stay out.
func _allowed(game: Object) -> bool:
	_why = "the game's networking code isn't what this was written for"
	var net: Variant = load(NET)
	var players := 0
	var people := []
	if net.session != null:
		players = net.session.clients.size()
		people = Array(net.session.human_sides)
	if net.role == net.Role.CLIENT:
		_why = "this window only joined it"
		return false
	if _battle_process:
		if players > 1:
			_why = "another player is connected"
			return false
		# Players connect after the seats are dealt, so count the seats they could have. In a match that you play
		# alone nobody can take one: see _online().
		var seats: int = maxi(1, game.cfg.side_seats) * people.size()
		var open: int = maxi(seats, net.session.seat_place.size()) - net.session.seat_bots.size()
		if (open > 1 and _online()) or people.count(true) != 1:
			_why = "someone else could be playing (%d seats without a bot, people on %d sides)" % [open, people.count(true)]
			return false
	else:
		if net.role != net.Role.OFF or players > 0:
			_why = "networking is on"
			return false
		# A host's window can build a lobby's match itself, and its networking only starts once the map is there.
		# The game marks the matches that it set up without a lobby.
		if not load(MATCH_SEATS)._stood_in:
			_why = "it comes from a lobby"
			return false
		# Usually you only watch here. The script extender has the skirmishes you play here as well. In those the
		# game can have you down as a spectator too: the mod Foot Soldier does that while you fight as a soldier.
		var playing := people.count(true)
		if playing > 1 or (playing == 0 and not game.cfg.spectator):
			_why = "the game doesn't say who plays it"
			return false
		# Others that you play are always here, and nobody picked him for those.
		if playing == 1 and (game.cfg.mode != load(CONFIG).Mode.RTS or game.cfg.infantry):
			_why = "it isn't an ordinary skirmish"
			return false
	_why = ""
	return true


## Whether this battle process may be a lobby's. A lobby's match runs in a battle process too, and the game tells
## that process so before the match is built. One that was told nothing belongs to a match you play alone: it
## listens on this PC only, for its own window. If the game's script for it is gone or says it differently, it may
## be a lobby's.
func _online() -> bool:
	return not ResourceLoader.exists(_mp_split) or load(_mp_split).get(&"child") != false


func _take(seat: Dictionary) -> void:
	# His switches must exist before his id does: an id without any gets the game's default set.
	if not _make_switches():
		push_error("[fubarfor] no switches found for %s: leaving the seat to DEM" % COPY_OF)
		return
	seat.entry_was = seat.entry
	seat.entry = seat.entry_was.duplicate()
	seat.entry.id = ID
	seat.entry.name = TITLE
	load(ROSTER)._seated[seat.key] = seat.entry
	seat.sheet_was = load(ROSTER)._sheet.get(seat.key, {}).duplicate()
	seat.title_was = seat.cmd.generals[seat.team].title
	seat.cmd.generals[seat.team].title = TITLE
	_hold(seat, "plays")
	_forget_enemies(seat)


## He goes on where the save left him, knowing what he knew. What to put back if the seat ever
## goes to DEM isn't in the save, so that is made up from DEM's own entry: the save has the dials
## as he had moved them, some of which DEM doesn't set at all.
func _resume(seat: Dictionary) -> void:
	if not _make_switches():
		return
	var dem: Dictionary = load(ROSTER).general(COPY_OF)
	seat.entry_was = seat.entry.duplicate()
	seat.entry_was.id = COPY_OF
	seat.entry_was.name = dem.name
	for dial: String in DIALS:
		seat.entry.dials.erase(dial)  # DEM sets none of these.
	seat.sheet_was = {}
	for dial: String in load(ROSTER)._sheet.get(seat.key, {}):
		if seat.entry.dials.has(dial):
			seat.sheet_was[dial] = seat.entry.dials[dial]
	seat.title_was = dem.name
	# In a match saved before he was renamed he still has his old name, FUBARFOR.
	seat.entry.name = TITLE
	seat.cmd.generals[seat.team].title = TITLE
	_hold(seat, "goes on playing (a saved match)")


func _make_switches() -> bool:
	var kits: Dictionary = load(SWITCHES)._kits
	if not kits.has(COPY_OF):
		return false
	kits[ID] = kits[COPY_OF].filter(func(s: String) -> bool: return not SWITCHED_OFF.has(s)) + SWITCHED_ON
	return true


func _hold(seat: Dictionary, how: String) -> void:
	# Up to here he shares them with the entry that goes back to DEM.
	seat.entry.dials = seat.entry.dials.duplicate()
	seat.entry.dials.merge(DIALS, true)
	load(ROSTER)._sheet[seat.key].merge(DIALS, true)
	seat.kept = 0.0
	seat.floor = seat.entry.dials.get("ai_bank_floor", load(SETTINGS).i().ai_bank_floor)
	seat.refilled = 0
	seat.walk = {}
	seat.back = {}
	seat.stopped = 0
	seat.turns = []
	seat.most_ms = 0.0
	seat.longest = [0.0, ""]
	seat.took = {}
	_held.append(seat)
	_next_line = 0.0
	_began = seat.cmd.game.sim_time - seat.cmd.economy.match_t(seat.team)
	print("[fubarfor] %s %s %s: %d switches, %d dials, %d fields" % [TITLE, how, _where(seat),
		load(SWITCHES)._kits[ID].size(), seat.entry.dials.size(), seat.entry.fields.size()])


## DEM may have had a look before the seat was taken, and he sees everyone. Buildings stay
## known: that early they are the starting bases, which the game tells every general about.
func _forget_enemies(seat: Dictionary) -> void:
	var picture: Variant = seat.cmd.pictures[seat.team]
	picture.sees_all = false
	for units: Dictionary in [picture.contacts, picture.hulls, picture._men_seen, picture._hulls_seen]:
		units.clear()
	for memory: Dictionary in [seat.cmd.brain.intel._rec, seat.cmd.brain.intel._peak]:
		memory.erase(seat.team)
	# Whoever is seen in the first two minutes counts as an early attacker for the whole match.
	if seat.cmd.opponents.has(seat.team):
		seat.cmd.opponents[seat.team]._first_contact = -1.0


## The seats he still holds. A seat is gone when its match is, or when the game seats anew.
func _held_now() -> Array[Dictionary]:
	if not _held.is_empty():
		var seated: Dictionary = load(ROSTER)._seated
		_held = _held.filter(func(h: Dictionary) -> bool:
			return _is_live(h.cmd) and is_same(seated.get(h.key), h.entry))
	return _held


func _give_back() -> void:
	if _deputy != null:
		_deputy.end(self)
	for seat in _held:
		load(BOTS).begin(seat.cmd)
		for part: String in _parts:
			_part_gives_back(part, seat)
		load(BOTS).end()
		load(ROSTER)._seated[seat.key] = seat.entry_was
		load(ROSTER)._sheet[seat.key] = seat.sheet_was
		seat.cmd.generals[seat.team].title = seat.title_was
		seat.cmd.effective(seat.team).feint = seat.cmd.generals[seat.team].feint
		print("[fubarfor] %s handed back to DEM: %s" % [_where(seat), _why])
	_held.clear()


# --- His army ---

## A whole turn at once.
func _run_army(seat: Dictionary, now: float) -> void:
	_run_steps(_turn(seat, now), Time.get_ticks_usec(), INF)


## One turn of his, with its steps as [name, what runs it].
func _turn(seat: Dictionary, now: float) -> Dictionary:
	var steps: Array = [_free_builders, _keep_places, _refill_squads, _spend_spare, _keep_base_party, _end_retreats,
		_hold_feints].map(func(own: Callable) -> Array: return [own.get_method(), own])
	for part: String in _parts:
		steps.append([part, _parts[part].run])
	return {"seat": seat, "now": now, "steps": steps, "ms": 0.0}


## Every second of the match, one seat after the other, until `most` ms are used up. At least one step each time.
func _go_on(most: float) -> void:
	var start := Time.get_ticks_usec()
	# A seat may be gone since the last frame.
	_left = _left.filter(func(turn: Dictionary) -> bool:
		return _held.any(func(his: Dictionary) -> bool: return is_same(his, turn.seat)))
	while not _left.is_empty():
		_run_steps(_left[0], start, most)
		if _left[0].steps.is_empty():
			_left.pop_front()
		if _ms_since(start) >= most:
			break
	if _left.is_empty() and _army_ran_at >= _next_line:
		_say_minute(_army_ran_at)


## As the game runs a general's own turn: with his purse, his army limit and his settings in force. A part that fails
## is switched off, and the rest go on.
func _run_steps(turn: Dictionary, start: int, most: float) -> void:
	var seat: Dictionary = turn.seat
	var began := Time.get_ticks_usec()
	load(BOTS).begin(seat.cmd)
	load(ROSTER).enter(seat.team)
	while not turn.steps.is_empty():
		var step: Array = turn.steps.pop_front()
		_run_part(step[0], step[1], seat, turn.now)
		if _ms_since(start) >= most and not turn.steps.any(func(later: Array) -> bool: return later[0] == TOGETHER):
			break
	load(ROSTER).leave()
	load(BOTS).end()
	var ms := _ms_since(began)
	turn.ms += ms
	seat.most_ms = maxf(seat.most_ms, ms)
	if turn.steps.is_empty():
		seat.turns.append(turn.ms)


func _ms_since(start: int) -> float:
	return (Time.get_ticks_usec() - start) / 1000.0


func _run_part(part: String, run: Callable, seat: Dictionary, now: float) -> void:
	var start := Time.get_ticks_usec()
	if _off.has(part):
		_part_gives_back(part, seat)
	elif run.call(seat, now) != true:
		_off[part] = true
		print("[fubarfor] %s failed and is now off: the script error above says why" % part)
		# The dials it had moved would stay that way for good, and he would sit on what it was
		# saving. The parts that still work move theirs again within a second.
		for his in _held:
			load(ROSTER)._sheet[his.key] = his.entry.dials.duplicate()
	var ms := _ms_since(start)
	seat.took[part] = seat.took.get(part, 0.0) + ms
	if ms > seat.get("longest", [INF])[0]:
		seat.longest = [ms, part]


## Once for each seat, in its own turn. Squads that a part leads would stand still for the rest of the match
## once it is off.
func _part_gives_back(part: String, seat: Dictionary) -> void:
	var gave: Dictionary = seat.get_or_add("gave_back", {})
	if not gave.has(part) and _parts.has(part) and _parts[part].has_method("give_back"):
		gave[part] = true
		_parts[part].give_back(seat)


## The game never takes a squad off its list of builders, also when the building has long stood. His
## other parts leave builders alone, so after a few buildings hardly a squad was free for an alarm.
func _free_builders(seat: Dictionary, _now: float) -> bool:
	var builders: Dictionary = seat.cmd.war._pad_crew
	for id: int in builders.keys():
		var building: Variant = instance_from_id(id) if is_instance_id_valid(id) else null
		if _owns(seat, builders[id]) and (building == null or building.built or building.hp <= 0.0):
			builders.erase(id)
	return true


## DEM fills his army with infantry until no vehicle fits: his limit on men is far above his
## army limit. This moves it every second, to stop at the places kept for vehicles.
func _keep_places(seat: Dictionary, _now: float) -> bool:
	var cmd: Variant = seat.cmd
	var places: Vector2 = load(ARMY_CAP).held_cap(cmd.net, seat.team, seat.force)
	if places.y <= 0.0:
		return true
	var shape: Variant = cmd.economy.shape
	var settings: Variant = load(SETTINGS).i()
	var men: int = shape.men(seat.team)
	var vehicles: int = shape.hulls(seat.team)
	var most := 0
	if cmd.net.facility_count(seat.team, load(FACILITY).Kind.FACTORY) > 0:
		most = mini(int(places.y * VEHICLE_SHARE / settings.hull_cap_weight),
			int(cmd._bases(seat.team) * cmd.HULLS_PER_BASE))
	seat.kept = clampi(most - vehicles, 0, VEHICLES_KEPT) * settings.hull_cap_weight

	# The game scales both settings, by faction and number of seats. Undo that.
	var free_scale: float = shape.men_free(seat.team) / settings.ai_men_free
	var per_scale: float = shape.men_per_hull(seat.team) / settings.ai_men_per_hull
	var dials: Dictionary = seat.entry.dials
	var dem_men: float = dials.ai_men_free * free_scale + dials.ai_men_per_hull * per_scale * vehicles
	var allowed := minf(men + maxf(places.y - places.x - seat.kept, 0.0), dem_men)
	# He saves for a vehicle while he has more men than this for each one: true up to `most`.
	var per_vehicle := men / (maxi(most, 1) - 0.5)
	var sheet: Dictionary = load(ROSTER)._sheet[seat.key]
	sheet.ai_men_per_hull = maxf(per_vehicle / per_scale, 0.1)
	sheet.ai_men_free = maxi(floori((allowed - per_vehicle * vehicles) / free_scale), 1)
	return true


## The game replaces the dead in your squads near a barracks or a base, but not in a bot's.
## The same for his, at the same price, in the places not kept for vehicles, and also while he
## saves for something and so keeps more in hand.
func _refill_squads(seat: Dictionary, now: float) -> bool:
	for sq: Variant in seat.cmd.game.squads:
		var next := _next_man(seat, sq) if _may_refill(seat, sq, now) else {}
		if next.is_empty():
			continue
		if not _has_room(seat) or seat.cmd.net.balance(seat.team) < next.price + seat.floor:
			break
		sq.set_meta(&"fubarfor_refill", now + REFILL_EVERY_S)
		_buy_man(seat, sq, next)
		seat.refilled += 1
	return true


## A squad of his own men that isn't fighting.
func _may_refill(seat: Dictionary, sq: Variant, now: float) -> bool:
	if not _owns(seat, sq) or not sq.has_meta(&"made_men") or now < sq.get_meta(&"fubarfor_refill", 0.0):
		return false
	return not (sq.player or sq.medical or sq.has_meta(&"recon") or sq.in_contact() or sq.alive().is_empty())


## The next man a squad gets back: whose place he takes, his kind, the door he comes from and his price. Nothing if
## it is whole, counting those on their way back from a medic, or if no door is near.
func _next_man(seat: Dictionary, sq: Variant) -> Dictionary:
	var net: Variant = seat.cmd.net
	var refill: Variant = load(REFILL)
	var made: Dictionary = sq.get_meta(&"made_men")
	var gone: Dictionary = refill.lost_of(sq, made)
	if gone.is_empty() or made.size() - refill.living_of(sq).size() - refill._coming_home(net, sq) < 1:
		return {}
	var door: Vector3 = refill._door_near(net, seat.team, sq.centre())
	if door == Vector3.INF:
		return {}
	for id: int in gone:
		var card: int = refill._tool_of(gone[id])
		if card >= 0:
			return {"lost": id, "kind": gone[id], "door": door, "price": net.unit_price(seat.team, card)}
	return {}


## For one more man, in the places not kept for vehicles.
func _has_room(seat: Dictionary) -> bool:
	var net: Variant = seat.cmd.net
	var places: Vector2 = load(ARMY_CAP).held_cap(net, seat.team, seat.force, true)
	return net.has_men(seat.team, 1) and (places.y <= 0.0 or places.x + seat.kept + 1.0 <= places.y)


func _buy_man(seat: Dictionary, sq: Variant, next: Dictionary) -> void:
	var game: Variant = seat.cmd.game
	if not seat.cmd.net.spend(seat.team, next.price):
		return
	seat.cmd.net.spend_men(seat.team, 1)
	# He counts as made by whoever made the squad.
	var makers: Script = load(MADE_FORCE)
	var maker: Variant = makers.stamp(makers.of_squad(sq))
	var man: Variant = game._spawn_rts_man(seat.team, next.door, next.kind)
	makers.unstamp(maker)
	if not is_instance_valid(man):
		return
	var made: Dictionary = sq.get_meta(&"made_men")
	made.erase(next.lost)
	made[man.get_instance_id()] = next.kind
	if sq.formed:
		load(SQUAD_BOOK).join(game, sq, [man])
	elif man.squad != sq:
		game.transfer_man(man, sq)
		man.clear_order(true)


## Defences are paid from a small share of income, however full the bank is. When he is rich,
## fill that allowance up.
func _spend_spare(seat: Dictionary, _now: float) -> bool:
	var economy: Variant = seat.cmd.economy
	if economy._allow.has(seat.team) \
			and seat.cmd.net.balance(seat.team) > SPARE_BANK + load(SETTINGS).i().ai_bank_floor:
		economy._allow[seat.team].works = economy.ALLOW_CAP
	return true


## To found a base, a squad walks to the site. The game calls it off once nobody has got nearer
## for 72 seconds, but it only looks at the nearest man of all. With one man standing 84 m away,
## a party still walking in from 500 m is given up. So the party's own steps count as well. The
## game's limit for the whole walk stays: 252 seconds.
func _keep_base_party(seat: Dictionary, _now: float) -> bool:
	var stake: Dictionary = seat.cmd._stakes.get(seat.team, {})
	var party: Variant = stake.get("sq")
	if not is_instance_valid(party) or party.alive().is_empty():
		seat.walk = {}
		return true
	var left: float = party.centre().distance_to(stake.at)
	if seat.walk.get("party") != party or seat.walk.at != stake.at:
		seat.walk = {"party": party, "at": stake.at, "left": left}
	elif left < seat.walk.left - PARTY_STEP:
		seat.walk.left = left
		stake.moved = seat.cmd._now()
	return true


## The game orders a squad back once half of it is lost, and forgets to count anew when it returns:
## the first shot sends it straight back again. And a retreat lasts until the squad stands at the
## base, or for seven minutes: one slow man is enough for that. So count anew, and end a retreat
## that is out of contact and gets nowhere.
func _end_retreats(seat: Dictionary, now: float) -> bool:
	var retreat: Variant = load(RETREAT)
	var strength: Dictionary = seat.cmd.ops._peak
	var back := {}
	for sq: Variant in seat.cmd.game.squads:
		if not _owns(seat, sq) or sq.player or not retreat.retreating(sq) or sq.alive().is_empty():
			continue
		var id: int = sq.get_instance_id()
		strength[id] = sq.alive().size()
		var left: float = sq.centre().distance_to(sq.retreat.dest)
		# Walking home, a squad stops for any enemy it knows of, and only fights its way on from one
		# within 90 m. The game's own mark, good for 5 s, lets it walk on past those far off.
		if sq.retreat.phase == retreat.Phase.MARCH:
			seat.cmd.war._far_mark(sq, sq.retreat.dest, left)
		var was: Dictionary = seat.back.get(id, {})
		if was.is_empty() or left < was.left - RETREAT_STEP or retreat.in_contact(sq):
			back[id] = {"left": left, "since": now}
		elif now - was.since < RETREAT_STALL_S:
			back[id] = was
		elif retreat.stop(sq):
			seat.stopped += 1
	seat.back = back
	return true


## DEM keeps a squad out on a feint all match, also when there is no attack for it to cover. Some
## of the game's other generals wait until their main attack is on its way: the same for him. The
## setting is on a copy the game makes for each kind of enemy, so it is set again every second.
func _hold_feints(seat: Dictionary, _now: float) -> bool:
	var cmd: Variant = seat.cmd
	var own: Variant = cmd.generals[seat.team]
	var in_use: Variant = cmd.effective(seat.team)
	if is_same(own, in_use):
		return true
	var kinds: Variant = load(FORCE)
	var attacks: Array = cmd.war.force._groups.get(cmd.war.force._k(seat.team), [])
	in_use.feint = own.feint and attacks.any(func(g: Dictionary) -> bool:
		return g.phase in [kinds.Phase.MOVE, kinds.Phase.ATTACK] and g.plan != kinds.Plan.PROBE)
	return true


# --- The log ---

func _where(seat: Dictionary) -> String:
	return "side %d" % seat.team if seat.force < 0 else "side %d seat %d" % [seat.team, seat.force]


## How long this match has run. The game's sim_time runs on from one match to the next until the
## game restarts, so a second match would begin minutes in.
func _match_s(game: Object) -> float:
	return game.sim_time - _began


## A long line in pieces, each short enough for the match log.
func _pieces(line: String) -> Array[String]:
	var out: Array[String] = []
	while line.length() > LINE_MOST:
		var cut := line.rfind(", ", LINE_MOST)
		if cut <= 0:
			break
		out.append(line.left(cut + 1))
		line = "[fubarfor]   " + line.substr(cut + 2)
	out.append(line)
	return out


## What each side has dug and built. It sees through the fog, so it is for the log only.
func _defence_lines(now: float) -> Array[String]:
	var out: Array[String] = []
	var sides := {}
	if _parts.has("fubarfor_economy"):
		for seat: Dictionary in _seats():
			sides[seat.team] = seat.cmd
	var teams := sides.keys()
	teams.sort()
	for team: int in teams:
		out.append("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, team,
			_parts.fubarfor_economy.defences(sides[team], team)])
	return out


## What he has put aside for his next vehicle, and how many he bought. He wants none when he has
## enough for his men and bases. That also ends the saving, and what he had goes back in the bank.
func _vehicle_money(cmd: Variant, team: int) -> String:
	var shape: Variant = cmd.economy.shape
	var pot: Dictionary = shape._jar.get(team, {})
	var bought: int = shape.bought.get(team, 0)
	if not pot.has("kind"):
		return "wants no vehicle now (%d bought)" % bought
	var line := "vehicle money %.0f of %.0f for %s (%d bought)" % [pot.v, pot.cost, load(VEHICLE).KIND_NAME[pot.kind], bought]
	if pot.has("full_t") and pot.v >= pot.cost - 0.5:
		line += ", full for %.0f s" % (cmd._now() - pot.full_t)
	return line


## Where he plans his next base, for how long now, and who is on the way there. The squad's name says
## what it is: the game also sends the crews of guns, which can't walk.
func _base_party(cmd: Variant, team: int) -> String:
	var stake: Dictionary = cmd._stakes.get(team, {})
	if not stake.has("at"):
		return ""
	var line := ", base planned at (%.0f, %.0f) for %.0f s, " % [stake.at.x, stake.at.z, cmd._now() - stake.t]
	var party: Variant = stake.get("sq")
	if not is_instance_valid(party) or party.alive().is_empty():
		return line + "nobody on the way"
	return line + "%d men (%s) %.0f m away" % [party.alive().size(), party.name, party.centre().distance_to(stake.at)]


## Who, army places used and allowed, money, men by squad, vehicles, bases, defences built, what he
## saves for, and how many of the enemy's men he knows about.
func _seat_line(seat: Dictionary, now: float) -> String:
	var cmd: Variant = seat.cmd
	var places: Vector2 = load(ARMY_CAP).held_cap(cmd.net, seat.team, seat.force)
	var squads := PackedInt32Array()
	for sq: Variant in _squads_of(seat):
		squads.append(sq.alive().size())
	squads.sort()
	squads.reverse()
	var sizes := PackedStringArray()
	for n in squads:
		sizes.append(str(n))
	var vehicles := 0
	var fighting := 0
	for v: Variant in cmd.game.vehicles:
		if _owns(seat, v) and not v.dead:
			vehicles += 1
			fighting += int(not v.is_logistics())
	var bases: int = cmd.net.fobs.filter(func(b: Variant) -> bool: return _owns(seat, b) and b.built).size()
	var works: String = cmd.engineer.summary(seat.team).strip_edges()
	var line := "[fubarfor] %d:%02d %s %s: places %.0f of %.0f, bank %.0f, %d squads (%s), %d vehicles (%d fighting), %d bases, works %s" % [
		int(now) / 60, int(now) % 60, _where(seat), seat.entry.name, places.x, places.y,
		cmd.net.balance(seat.team, seat.force), sizes.size(), " ".join(sizes), vehicles, fighting, bases,
		works if works != "" else "none"]
	line += ", " + _vehicle_money(cmd, seat.team) + _base_party(cmd, seat.team)
	var enemies: int = cmd.game.soldiers.filter(func(s: Variant) -> bool:
		return is_instance_valid(s) and s.team != seat.team and not s.dead and not s.surrendered).size()
	var picture: Variant = cmd.pictures.get(seat.team)
	if picture != null:
		line += ", knows %d of %d enemy men (%s)" % [picture.contacts.size(), enemies,
			"sees everything" if picture.sees_all else "under fog"]
	for his in _held:
		if his.key == seat.key:
			line += ", %.0f places kept for vehicles, %d men refilled, %d stuck retreats ended" % [
				his.kept, his.refilled, his.stopped] + _own_turns(his)
			for part: String in _parts:
				var said: Variant = null if _off.has(part) else _parts[part].line(his)
				if said is String and said != "":
					line += ", " + said
	return line


## How long his own turns took since the last line, and which parts took the most of that. The game stands
## still that long, once a second.
func _own_turns(his: Dictionary) -> String:
	var took: Array = his.turns
	if took.is_empty():
		return ""
	var parts: Dictionary = his.took
	var longest := "%.1f (%s %.1f)" % [his.most_ms, his.longest[1].trim_prefix("fubarfor_"), his.longest[0]]
	his.turns = []
	his.took = {}
	his.most_ms = 0.0
	his.longest = [0.0, ""]
	var slowest := parts.keys()
	slowest.sort_custom(func(a: String, b: String) -> bool: return parts[a] > parts[b])
	return ", own turns took %.1f ms, the longest %.1f (most: %s), in one frame at most %s" % [
		took.reduce(func(sum: float, ms: float) -> float: return sum + ms, 0.0) / took.size(), took.max(),
		", ".join(slowest.slice(0, 3).map(func(part: String) -> String:
			return "%s %.1f" % [part.trim_prefix("fubarfor_"), parts[part] / took.size()])), longest]


## What a general's squads are doing, by the game's own names for their jobs, most men first.
func _job_line(seat: Dictionary, now: float) -> String:
	var plans: Dictionary = seat.cmd._plan
	var force: Variant = seat.cmd.war.force
	var names: Array = load(COMMANDER).Task.keys()
	var jobs := {}
	var away := Vector2i.ZERO
	var gathering := Vector2i.ZERO
	for sq: Variant in _squads_of(seat):
		var one := Vector2i(1, sq.alive().size())
		var plan: Dictionary = plans.get(sq.get_instance_id(), {})
		var job: String = names[plan.task] if plan.has("task") else _never_sent(sq)
		jobs[job] = jobs.get(job, Vector2i.ZERO) + one
		if force != null and force.out_with_group(sq):
			away += one
		elif force != null and force.holds_section(sq):
			gathering += one
	var order := jobs.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return jobs[a].y > jobs[b].y)
	var said := PackedStringArray()
	for job: String in order:
		said.append("%s %d (%d men)" % [job, jobs[job].x, jobs[job].y])
	return "[fubarfor] %d:%02d %s %s, squads by job: %s, in attacks: %d (%d men) away and %d (%d men) gathering" % [
		int(now) / 60, int(now) % 60, _where(seat), seat.entry.name, ", ".join(said) if said else "none",
		away.x, away.y, gathering.x, gathering.y]


## The game never sends the guards it raises at a headquarters anywhere, nor porters, crews and the
## men who carry the wounded. Any other squad without a job is one he could use.
func _never_sent(sq: Variant) -> String:
	if sq.has_meta(&"hq_guard"):
		return "headquarters guard"
	var kinds: Dictionary = load(SOLDIER).Kind
	var helpers := [kinds.PORTER, kinds.CREW, kinds.MEDEVAC]
	return "helpers" if sq.alive().all(func(man: Variant) -> bool:
		return man.body != null and man.body.cls.kind in helpers) else "no job"


## A general's squads with anyone left in them. The crew of a gun, a wreck or an outpost isn't one.
func _squads_of(seat: Dictionary) -> Array:
	return seat.cmd.game.squads.filter(func(sq: Variant) -> bool:
		return _owns(seat, sq) and not sq.alive().is_empty() \
			and not (sq.has_meta(&"wreck_crew") or sq.has_meta(&"howitzer_crew") or sq.has_meta(&"op_garrison")))


func _owns(seat: Dictionary, o: Variant) -> bool:
	return is_instance_valid(o) and o.team == seat.team \
		and (seat.force < 0 or load(BOTS).seat_of(o) == seat.force)


## The engine tells a node of a pause only if it stops then, which the one above never does.
class PauseWatch extends Node:
	func _init() -> void:
		process_mode = Node.PROCESS_MODE_PAUSABLE

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PAUSED or what == NOTIFICATION_UNPAUSED:
			get_parent()._on_pause(what == NOTIFICATION_PAUSED)
