extends Node
## FUBAR, our own skirmish general for Defilade. He stands on GAMBIT, the strongest of the game's own: in his seats the
## game runs GAMBIT's rules, and what is his own comes on top.
##
## The mod loader (../loader) adds this script to the game at startup, or main.gd does when the Defilade
## Script Extender runs him as one of its mods. It does three jobs:
## - In the menu, it adds FUBAR to the bots a seat's button steps through, after GAMBIT.
## - In a match, it puts him in the seats picked for him, under a name of his own. A seat that says GAMBIT is the
##   real one, and nothing of ours touches it.
## - While he plays, it runs what is his own every second: a script each, beside this one (PARTS).
## With the mod Foot Soldier he also leads your own seat while you fight as a soldier (DEPUTY).
## Under the script extender the player has a few settings (CHOICES).
##
## The game only accepts the bots on its own fixed list. So the game itself still has GAMBIT
## down for his seats, and this file remembers which ones are his (PICKS). A match you play
## runs in a process of its own, which reads that file too, unless the script extender keeps it
## in the game's window.
##
## No game file or table entry is changed. His seat gets a changed copy of its entry.
##
## Offline only: he can't be picked in a multiplayer lobby, he stays out of any match he can't
## prove is yours alone, and his seat goes back to GAMBIT if another player connects.
##
## It also prints one line a minute for every seat, tagged [fubarfor].

## The public installer shows this too. Raise it with every version that goes out.
const VERSION := "0.2.19"
## His id in matches saved with him up to 0.1.42.
const ID := "experimental_fubarfor"
const TITLE := "FUBAR"
const COPY_OF := "experimental_gambit"
## Who takes his seat in a match saved with him up to 0.1.42, when he was DEM underneath.
const BEFORE := "experimental_dem"
## What that one had moved in his profile for the whole match.
const MOVED: Array[String] = ["op_recon", "plan_air", "belt_arc", "bunkers", "towers"]
const PROFILE := "res://scripts/logistics/commander_personality.gd"
const PICKS := "user://mods/fubar/fubarfor_seats.json"
## He is in this group of nodes, so that a second copy of him notices.
const GROUP := &"fubar"

const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const ROSTER := "res://scripts/logistics/general_roster.gd"
const BOTS := "res://scripts/logistics/rts_seat.gd"
const ARMY_CAP := "res://scripts/logistics/army_cap.gd"
const NET := "res://scripts/core/net.gd"
const MATCH_SEATS := "res://scripts/core/match_seats.gd"
const CONFIG := "res://scripts/core/match_config.gd"
const MP_SPLIT := "res://scripts/core/mp_split.gd"
const MENU := "res://scripts/ui/tester_menu.gd"
const LOBBY_PAGE := "res://scripts/ui/lobby_page.gd"
const VEHICLE := "res://scripts/vehicles/vehicle.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"

## His other parts, added when their files are there. Each has run(seat, now) -> bool, called
## every second of the match like the parts below, and line(seat) -> String for the log. One with
## paused(stopped) as well hears at once when the game stops, and when it goes on. One that changes
## his numbers outside his dials needs give_back(seat), to put back GAMBIT's when the seat goes to him.
const PARTS_DIR := "user://mods/fubar/"
const PARTS: Array[String] = ["fubarfor_strikes", "fubarfor_barracks", "fubarfor_first_tank", "fubarfor_waste", "fubarfor_pad", "fubarfor_rich", "fubarfor_middle", "fubarfor_first_attack", "fubarfor_stay", "fubarfor_presses", "fubarfor_bases", "fubarfor_lift", "fubarfor_flanks", "fubarfor_missiles", "fubarfor_squad_table", "fubarfor_turn"]
const DEPUTY := PARTS_DIR + "fubarfor_deputy.gd"
const CHOICES := PARTS_DIR + "fubarfor_choices.gd"
const SPOTS := PARTS_DIR + "fubarfor_spots.gd"
const WATCH := PARTS_DIR + "fubarfor_watch.gd"
## For development, to see what each of his parts is worth. This file names some of PARTS without "fubarfor_", with spaces
## between, or says "all": those stay out of the next match. Only one written in the last quarter of an hour counts, so
## that a forgotten one changes no match, and with the word "night" in it one of the last twelve hours, for a night of
## matches. Without the file all of them play.
const LEFT_OUT := "user://modprobe/fubar_off.txt"
const LEFT_OUT_S := 900.0
const NIGHT := "night"
const NIGHT_S := 43200.0
## After so many ms his turn stops, and goes on in the next frame, so that it doesn't hold the game up. No step is cut in two.
const FRAME_MS := 2.0

## What the menu calls a seat with no bot, and the row that only its page of seats has.
const NOBODY := "EMPTY"
const SEATS_PAGE_ROW := "Teams"
## The menu's one-line summary has this before the bot's name. A seat's own button doesn't.
const SUMMARY_MARK := "·"

## The game numbers a seat 1000 and up; an entry below that is one general for a whole side.
const FIRST_SEAT_KEY := 1000
const LOOKS := 30
const LINE_EVERY_S := 60.0
## GAMBIT starts his clock in his first turn. After this long without it something has changed in the game.
const CLOCK_S := 10.0
## The game's match log cuts a line off a little after this many characters.
const LINE_MOST := 400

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
## When he took his last seat, by the game's sim_time.
var _held_at := 0.0
## The parts of his army code that failed, and so are off until the game restarts.
var _off := {}
## His other parts by name: those that play in this match, and all there are.
var _parts := {}
var _all_parts := {}
## The names of those that LEFT_OUT keeps out of this match.
var _without := PackedStringArray()
var _left_out_file := LEFT_OUT
## Puts him in your seat while you fight as a soldier.
var _deputy: Object = null
## The player's settings in the script extender's menu.
var _choices: Object = null
## Shows you on the map where a base would earn the most.
var _spots: Object = null
## Shows you both sides while you watch a match.
var _watch: Object = null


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
	print("[fubarfor] loaded: FUBAR %s. Pick him with a seat's bot button, after GAMBIT. Other parts: %s" % [
		VERSION, ", ".join(_parts.keys()) if not _parts.is_empty() else "none"])


func _load_parts() -> void:
	for part in PARTS:
		var made := _load_part(PARTS_DIR + part + ".gd")
		if made != null:
			_parts[part] = made
	_all_parts = _parts
	_deputy = _load_part(DEPUTY)
	_choices = _load_part(CHOICES)
	_spots = _load_part(SPOTS)
	_watch = _load_part(WATCH)


## The script extender's menu can have lines of his. Without the extender nobody calls this.
func offer(api: Object) -> void:
	if _choices != null:
		_choices.offer(self, api)
	if _spots != null:
		_spots.offer(api)
	if _watch != null:
		_watch.offer(api)


func _load_part(path: String) -> Object:
	# Also true for one that main.gd has loaded from another folder under this path.
	if not ResourceLoader.exists(path):
		return null
	var script: Script = load(path)
	if script == null or not script.can_instantiate():
		push_error("[fubarfor] %s has errors, so he plays without it" % path)
		return null
	return script.new()


## The script extender turns him off, or is about to start him anew: his seats go to GAMBIT.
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
			_show_word(rows[i], _gambit())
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
	elif s.resource_path == COMMANDER or (_deputy != null and _deputy.cmd == n):
		_commanders = _commanders.filter(_is_live)
		if not _commanders.has(n):
			_commanders.append(n)
		if _commanders.size() == 1 and not (_deputy != null and _deputy.cmd == n):
			# A new match. Plan it now, before the game deals out the generals, and take his
			# seats once they are in.
			_looks_left = LOOKS
			_wanted = []
			_leave_out()
			_plan_match()
			_take_seats.call_deferred()
			if _watch != null:
				_watch.begins(self, n)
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
	if _rests() or not _clock_runs(_held[0]):
		return
	var now := _match_s(_held[0].cmd.game)
	if now != _army_ran_at:
		if not _left.is_empty():
			# In a game this slow there weren't enough frames for the last ones.
			_go_on(INF)
		_army_ran_at = now
		for seat in _held:
			if not _parts.is_empty():
				_left.append(_turn(seat, now))
	_go_on(_frame_ms)


func _process(delta: float) -> void:
	if _deputy != null and _deputy.look(self, delta) != true:
		_deputy.end(self)
		var goes_on: bool = _deputy.gives_way()
		print("[fubarfor] the script error above: %s" % ("FUBAR can't lead your seat, so ECHELON does" if goes_on
			else "nobody can lead your seat while you fight as a soldier"))
		if not goes_on:
			_deputy = null
	if _spots != null and _spots.look(self) != true:
		_spots.end()
		_spots = null
		print("[fubarfor] the script error above: no base spots until the game restarts")
	if _watch != null and _watch.look(self) != true:
		_watch.end()
		_watch = null
		print("[fubarfor] the script error above: no watch view until the game restarts")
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


# --- The menu ---

## A click on a seat that says GAMBIT makes it his, and the game never sees that click. The next
## click makes it GAMBIT again and goes through, so the game steps on from GAMBIT as it always does.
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
		if rows[i].word != _gambit():
			return
		_read_menu()
		if _his.has(i):
			_his.erase(i)
			_show_word(rows[i], _gambit())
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
		return words.size() == _words.size() and words[i] == _gambit())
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
			out.append({"button": b, "word": _gambit() if word == TITLE else word, "parts": parts})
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


## The front page sums up a match against one bot as "1v1 · GAMBIT": say whose seat it is.
func _show_summary() -> void:
	if _words.filter(func(w: String) -> bool: return w != NOBODY) != [_gambit()]:
		return
	var parts := []
	for b in _buttons():
		for t: Array in _texts(b):
			for w: String in [_gambit(), TITLE]:
				if t[2].contains(SUMMARY_MARK) and t[2].ends_with(" " + w):
					parts.append([t[0], t[1], t[2].trim_suffix(w)])
	_show_word({"parts": parts}, _gambit() if _his.is_empty() else TITLE)


func _gambit() -> String:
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

## Which of his parts play in the match that is starting: all, unless LEFT_OUT names some.
func _leave_out() -> void:
	var words := _left_out()
	if words.is_empty() and _without.is_empty():
		return
	_parts = {}
	_without.clear()
	for part: String in _all_parts:
		var word := part.trim_prefix("fubarfor_")
		if words.has(word) or words.has("all"):
			_without.append(word)
		else:
			_parts[part] = _all_parts[part]
	for word in words:
		if not word in ["all", NIGHT] and not _without.has(word):
			print("[fubarfor] %s names %s, and he has no such part" % [_left_out_file, word])


func _left_out(now := Time.get_unix_time_from_system()) -> PackedStringArray:
	if not FileAccess.file_exists(_left_out_file):
		return []
	var words := FileAccess.get_file_as_string(_left_out_file).replace("\r", " ").replace("\n", " ").split(" ", false)
	var age := now - FileAccess.get_modified_time(_left_out_file)
	if age > (NIGHT_S if words.has(NIGHT) else LEFT_OUT_S):
		print("[fubarfor] %s is %.0f minutes old, so it doesn't count: all his parts play" % [_left_out_file, age / 60.0])
		return []
	return words


## Finds his seats in the match that is starting. The game gives a side to a single general
## when all its bots are the same, so a side with both GAMBIT and him is split into seats first. Two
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
		if _wanted.has([seat.team, seat.force]) and seat.entry.id == COPY_OF and seat.entry.name != TITLE:
			_wanted.erase([seat.team, seat.force])
			_take(seat)
	if _looks_left == 0 and not _wanted.is_empty():
		print("[fubarfor] no GAMBIT turned up in his seat (side, seat): %s" % [_wanted])
		_wanted = []


## A saved match comes back with his seats under his id already, in records of the game's own
## making, whatever the menu says now. His switches aren't in the save.
func _resume_seats() -> void:
	var held := _held_now().map(func(h: Dictionary) -> int: return h.key)
	for seat: Dictionary in _seats():
		if seat.entry.id == ID:
			_hand_on(seat)
		elif seat.entry.id == COPY_OF and seat.entry.name == TITLE and not held.has(seat.key):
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
			# The deputy's is there as well, but he has a general of his own.
			if key < FIRST_SEAT_KEY and c.runs(key):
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


## The seat keeps GAMBIT's id, by which the game's scripts know whose rules to play by. The name is his own: that is how
## he is told from a GAMBIT beside him or against him, whose entry is another one.
func _take(seat: Dictionary) -> void:
	seat.entry_was = seat.entry
	seat.entry = seat.entry_was.duplicate()
	seat.entry.name = TITLE
	load(ROSTER)._seated[seat.key] = seat.entry
	seat.title_was = seat.cmd.generals[seat.team].title
	seat.cmd.generals[seat.team].title = TITLE
	_hold(seat, "plays")


## A saved match has his entry as it was.
func _resume(seat: Dictionary) -> void:
	var theirs: String = load(ROSTER).general(COPY_OF).name
	seat.entry_was = seat.entry.duplicate()
	seat.entry_was.name = theirs
	seat.title_was = theirs
	seat.cmd.generals[seat.team].title = TITLE
	_hold(seat, "goes on playing (a saved match)")


## In a match saved with an older FUBAR the seat has DEM's plans, which GAMBIT can't go on with. So DEM does, with his own
## numbers: that FUBAR had moved a few of them.
func _hand_on(seat: Dictionary) -> void:
	var dem: Dictionary = load(ROSTER).general(BEFORE)
	seat.entry.merge({"id": BEFORE, "name": dem.name, "dials": dem.dials.duplicate()}, true)
	load(ROSTER)._sheet[seat.key] = dem.dials.duplicate()
	var his: Object = seat.cmd.generals[seat.team]
	his.title = dem.name
	var before: Object = load(PROFILE).make(seat.cmd._general_kind(seat.team), int(seat.cmd.game.cfg.map_seed) + seat.team)
	for field: String in MOVED:
		his.set(field, dem.fields.get(field, before.get(field)))
	print("[fubarfor] %s: saved with an older FUBAR, so DEM goes on playing here. Start a new match for this one" % _where(seat))


func _hold(seat: Dictionary, how: String) -> void:
	seat.turns = []
	seat.most_ms = 0.0
	seat.longest = [0.0, ""]
	seat.took = {}
	_held.append(seat)
	_next_line = 0.0
	_began = INF
	_held_at = seat.cmd.game.sim_time
	_clock_runs(seat)
	print("[fubarfor] %s %s %s, on GAMBIT's foundation%s" % [TITLE, how, _where(seat),
		"" if _without.is_empty() else ", without " + ", ".join(_without)])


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
		seat.cmd.generals[seat.team].title = seat.title_was
		print("[fubarfor] %s handed back to GAMBIT: %s" % [_where(seat), _why])
	_held.clear()


# --- His army ---

## A whole turn at once.
func _run_army(seat: Dictionary, now: float) -> void:
	_run_steps(_turn(seat, now), Time.get_ticks_usec(), INF)


## One turn of his, with its steps as [name, what runs it].
func _turn(seat: Dictionary, now: float) -> Dictionary:
	var steps := []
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
		if _ms_since(start) >= most:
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


# --- The log ---

func _where(seat: Dictionary) -> String:
	return "side %d" % seat.team if seat.force < 0 else "side %d seat %d" % [seat.team, seat.force]


## GAMBIT's clock begins the first time that anybody asks for it. That is to be himself, in his first turn: asked sooner, it
## ran a second or two ahead of what it is without FUBAR.
func _clock_runs(seat: Dictionary) -> bool:
	if _began != INF:
		return true
	var economy: Object = seat.cmd.economy
	var clocks: Variant = economy.get("_t0")
	if clocks is Dictionary and not clocks.has(seat.team):
		if seat.cmd.game.sim_time - _held_at < CLOCK_S:
			return false
		print("[fubarfor] %s: GAMBIT hasn't started his clock in %.0f s, so FUBAR does" % [_where(seat), CLOCK_S])
	_began = seat.cmd.game.sim_time - economy.match_t(seat.team)
	return true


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
			line += _own_turns(his)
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
