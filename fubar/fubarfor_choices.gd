extends RefCounted
## The player's settings on FUBAR's page of the script extender's menu (F9): which bot the enemy's seat starts with, or
## the menu's whole page of seats as you left it, who leads your side while you fight as a soldier, whether he does so from
## the start of a match, and which bot has your seat when you watch the AI play.
##
## main.gd hands over the extender's api, and the extender draws the lines and keeps what was chosen. Without it, or
## with every setting at its first option, this file changes nothing. No other part of his needs it: fubarfor.gd
## tells it of the menu, asks it who sits in your seat in a watched match, and works without it.

const HIM := "experimental_fubarfor"
const COPY_OF := "experimental_gambit"
const TITLE := "FUBAR"
const GAMES := "Game default"
const LAST := "Last picked"
## What these two were called up to 0.1.36. The extender keeps an option by its text.
const ONCE_CALLED := {"The game's choice": GAMES, "Defilade Default Bot": GAMES, "The one I picked last": LAST}
## The seat that is yours. The menu's page never has a bot for it.
const MINE := "w1"
## The page of seats as you left it: {lay: [sides, seats on each], bots: {seat: id}}, with him by his own id. The extender
## keeps it with the settings, but it isn't a line in the menu. Up to 0.1.36 only one enemy was kept.
const KEPT := "page_last"
const KEPT_ENEMY := "enemy_last"
## The teams that the game's page starts with: one against one.
const GAMES_TEAMS := Vector2i(2, 1)

## In a match to watch, a message says who plays: from this second of the match on, for this long.
const SAY_AT_S := 3.0
const SAY_FOR_S := 10.0

const NET := "res://scripts/core/net.gd"
const LOBBY := "res://scripts/core/net_lobby.gd"
const PAGE := "res://scripts/ui/seats_page.gd"
const PLACES := "res://scripts/core/match_seats.gd"
const BOTS := "res://scripts/logistics/rts_seat.gd"
const STYLE := "res://scripts/ui/menu_style.gd"
## What this file calls on the game's page of seats. If an update takes one away, the first setting does nothing.
const PAGE_CALLS: Array[String] = ["fit", "summary", "_again"]

## The game's bots that have shown in whole test matches that they can take a side over in the middle of one, and that
## an enemy of the same kind loses nothing by it. A new one has to be tried first. GAMBIT can't: whenever one of him
## begins, he clears the plans of all of them, the enemy's too, and he leaves marks on your men.
const CAN_TAKE_OVER: Array[String] = ["experimental_frontal", "experimental_v2", "experimental_dem", "experimental_player1",
	"experimental"]
## On the game's settings object for a match: he has your seat in it. A restart builds the match from the same object,
## and it is still there if he himself was loaded anew. A click on a button of the menu makes a new one, and so does
## loading a saved match. The game doesn't save it.
const HIS := &"fubar_has_your_seat"

## What is chosen: the text of the option.
var enemy := GAMES
var watched := GAMES

var _him: Node = null
var _api: Object = null
## Whether he has your seat in the match that begins.
var his_mine := false
## You have just clicked to watch a match, and he gets your seat in it.
var _next_is_his := false
## The match that starts next is one to watch with your choice in it.
var _to_say := false
## The menu's seats at the last look: who sits in each, with him by his own id, how many there were, and whether it
## was for infantry mode. No seats: your choice of the enemy is new, and the menu doesn't have it yet.
var _seats := {}
var _lay := Vector2i.ZERO
var _infantry := false
## You have made a choice for the enemy that the menu doesn't have yet.
var _chosen := false
## The page as this file last set it at a start or by your choice in the list. As long as it is like that, you have clicked
## nothing. Empty: this file hasn't set it yet.
var _as_set := []
## The page you left comes back as soon as the menu isn't in infantry mode.
var _due := false
## What the log has already been told that the game's page of seats lacks.
var _told := ""


func offer(him: Node, api: Object) -> void:
	# An extender from before it had settings.
	if not api.has_method(&"register_setting"):
		return
	_him = him
	_api = api
	var words: Array = load(BOTS).ids().map(func(id: String) -> String: return load(BOTS).word(id))
	enemy = _line("enemy_at_start", "Enemy bot", [GAMES, TITLE, LAST], _on_enemy)
	var leader := _line("leads_my_side", "Foot Soldier commander", [TITLE] + words.filter(_can_take_over), _on_leader)
	_on_leader(leader)
	var auto: bool = _api.register_setting("leads_from_start", {"type": "bool", "label": "Auto commander", "description": "Foot Soldier, Num 4",
		"default": false, "callback": _on_auto}) == true
	_on_auto(auto)
	watched = _line("watched_side", "My side as spectator", [GAMES, TITLE] + words, _on_watched)
	if [enemy, leader, auto, watched] != [GAMES, TITLE, false, GAMES]:
		print("[fubarfor] your settings: enemy %s, commander %s%s, spectator %s" % [enemy, leader, " from the start" if auto else "", watched])
	_start_anew()


## A line in the extender's menu. It keeps an option by its text: one that has another name now is written down under
## that, before the line is there, so that it isn't a choice of yours. One that is gone counts as the first.
func _line(key: String, label: String, options: Array, heard: Callable) -> String:
	var had: Variant = _api.get_setting(key)
	if ONCE_CALLED.has(had) and options.has(ONCE_CALLED[had]):
		_api.set_setting(key, ONCE_CALLED[had])
	var chosen: Variant = _api.register_setting(key, {"type": "choice", "label": label, "default": options[0], "options": options,
		"callback": heard})
	return chosen if options.has(chosen) else options[0]


func _can_take_over(word: String) -> bool:
	return CAN_TAKE_OVER.has(_id(word))


## The id of the bot with this name, or "".
func _id(word: String) -> String:
	if word == TITLE:
		return HIM
	for id: String in load(BOTS).ids():
		if load(BOTS).word(id) == word:
			return id
	return ""


# --- Who leads your side ---

func _on_leader(chosen: String) -> void:
	if _him._deputy != null:
		_him._deputy.leader = _id(chosen)


func _on_auto(chosen: bool) -> void:
	if _him._deputy != null:
		_him._deputy.at_start = chosen


# --- The enemy's seat ---

func _on_enemy(chosen: String) -> void:
	enemy = chosen
	_chosen = chosen != LAST
	_start_anew()


## Only an open menu gets your choice. A match may be running now, and its picks are in the same file.
func _start_anew() -> void:
	_lay = Vector2i.ZERO
	if _him._menu_open():
		look()


## From now on he knows the seats. Those that still say the game's choice get yours, and all of them if you have just made it.
func _begin(page: Script) -> void:
	_seats = _read(page)
	var clicked := not _untouched(page)
	_fill(page, _enemy_seats(page), _chosen)
	if _chosen or not clicked:
		_as_set = _state(page)
	_chosen = false
	if clicked:
		_keep(page)


## Whether you have clicked nothing since the page was last set, by this file or by the game.
func _untouched(page: Script) -> bool:
	if _as_set.is_empty():
		return page.lay == GAMES_TEAMS and page.bots.values().all(func(bot: String) -> bool: return bot == load(BOTS).FIRST)
	return _state(page) == _as_set


func _state(page: Script) -> Array:
	return [page.lay, page.bots.duplicate(), _him._his.duplicate()]


# --- The page as you left it ---

## Keeps the page. A match goes by the picks file of fubarfor.gd, which is always written first: this is read from the
## game's page and those picks.
func _keep(page: Script) -> void:
	if enemy == LAST and not _infantry and _kept() != [page.lay, _seats]:
		_api.set_setting(KEPT, {"lay": [page.lay.x, page.lay.y], "bots": _seats.duplicate()})


## What is kept: the sides and seats, and who sits where. Empty if there is nothing, or nothing that can be read.
func _kept() -> Array:
	var page: Variant = _api.get_setting(KEPT)
	if page is Dictionary and page.get("bots") is Dictionary and page.get("lay") is Array and page.lay.size() == 2 \
			and page.lay.all(func(n: Variant) -> bool: return n is int or n is float):
		var bots := {}
		for seat: Variant in page.bots:
			if seat is String and page.bots[seat] is String:
				bots[seat] = page.bots[seat]
		if not bots.is_empty():
			return [Vector2i(int(page.lay[0]), int(page.lay[1])), bots]
	var id: Variant = _api.get_setting(KEPT_ENEMY)
	return [GAMES_TEAMS, {"e1": id}] if id is String and id != "" else []


## Puts the page back as you left it, and the picks file is written from it. The game's page itself takes out what it no
## longer has: a bot, or that many sides. What is kept stays as it is until you click.
func _put_back(page: Script) -> bool:
	var kept := _kept()
	if kept.is_empty():
		return false
	var bots: Dictionary = kept[1]
	var accepted: bool = _accepted(page) and page.lay == kept[0] and page.bots.size() == bots.size()
	page.lay = kept[0]
	page.bots.clear()
	for seat: String in bots:
		page.bots[seat] = bots[seat] if bots[seat] != HIM else COPY_OF
	page.fit()
	_lay = page.lay
	_seats = page.bots.duplicate()
	for seat: String in _seats:
		if bots.get(seat) == HIM and _seats[seat] == COPY_OF:
			_seats[seat] = HIM
	_write(page, accepted)
	print("[fubarfor] your Seats page is back: %d sides, %d on each: %s" % [page.lay.x, page.lay.y, ", ".join(_row(page).map(
		func(seat: String) -> String: return TITLE if _seats.get(seat) == HIM else load(BOTS).word(_seats[seat]) if _seats.has(seat) else "nobody"))])
	return true


## The game's page of seats, or null if it isn't what this was written for. Then the log says so, once.
func _page() -> Script:
	var page: Script = load(PAGE) if ResourceLoader.exists(PAGE) else null
	var lacks: Array = [PAGE]
	if page != null:
		var has := page.get_script_method_list().map(func(m: Dictionary) -> String: return m.name)
		lacks = PAGE_CALLS.filter(func(call: String) -> bool: return not has.has(call))
		if not page.get(&"bots") is Dictionary:
			lacks.append("bots")
		if not page.get(&"lay") is Vector2i:
			lacks.append("lay")
	if lacks.is_empty():
		return page
	if _told != str(lacks):
		_told = str(lacks)
		print("[fubarfor] \"Enemy bot\" can't work with this version of the game, it lacks: %s" % ", ".join(lacks))
	return null


## fubarfor.gd calls this before it reads the open menu. With another number of seats, the game puts its own choice into
## a new enemy side, and FUBAR's seat says DEM. In infantry mode he doesn't play, so the game's choice stands in for him.
## That mode changes the same page, also the number of sides, so what is kept comes back after it.
func look() -> void:
	if (enemy == GAMES and not _chosen) or not _offline():
		return
	var page := _page()
	if page == null or (page.lay == _lay and _in_infantry() == _infantry):
		return
	page.fit()
	var before := _seats
	var moved := _in_infantry() != _infantry
	var first := _lay == Vector2i.ZERO
	_lay = page.lay
	_infantry = _in_infantry()
	if first or _infantry:
		_due = enemy == LAST and (_infantry or _untouched(page))
	if _due and not _infantry:
		_due = false
		if _put_back(page):
			return
	if first:
		_begin(page)
		return
	_seats = _read(page)
	var fresh := []
	for seat: String in _seats:
		var enemys := _place(seat) > 0
		if before.get(seat) == HIM and (_seats[seat] == COPY_OF or (moved and enemys and _seats[seat] == load(BOTS).FIRST)):
			_seats[seat] = HIM
		elif enemys and not before.has(seat):
			fresh.append(seat)
	_fill(page, fresh)
	if not moved:
		_keep(page)


## Puts your choice into those of these seats that have the game's own, or into all of them.
func _fill(page: Script, seats: Array, all := false) -> void:
	var accepted := _accepted(page)
	var wish := HIM if enemy == TITLE else ""
	var games: String = load(BOTS).FIRST
	for seat: String in seats:
		if all or (wish != "" and page.bots.get(seat) == games):
			_seats[seat] = wish if wish != "" else games
	for seat: String in _seats:
		if page.bots.has(seat) and _place(seat) > 0:
			page.bots[seat] = _seats[seat] if _seats[seat] != HIM else games if _infantry else COPY_OF
	_write(page, accepted)


## Tells fubarfor.gd which seats are his, which writes that down for the match, and has the menu say so.
func _write(page: Script, accepted: bool) -> void:
	var words := []
	var his := []
	for seat: String in _row(page):
		var id: String = page.bots.get(seat, "")
		if id == COPY_OF and _seats.get(seat) == HIM:
			his.append(words.size())
		words.append(load(BOTS).word(load(BOTS).in_mode(id, _infantry, page.lay)) if id != "" else _him.NOBODY)
	_him._words = words
	_him._his = his
	_him._save_picks()
	if accepted:
		_him._menu.army_accepted = page.terms(_him._menu)
	_show(page)


## Whether you have accepted the game's warning about an army of this size. It goes by the number of men, but the game
## keeps your word together with the names of the bots, and would go back to its own size when START is clicked.
func _accepted(page: Script) -> bool:
	return is_instance_valid(_him._menu) and _him._menu.get(&"army_accepted") is String and _him._menu.army_accepted != "" \
		and page.get_script_method_list().any(func(m: Dictionary) -> bool: return m.name == "terms") \
		and _him._menu.army_accepted == page.terms(_him._menu)


## fubarfor.gd calls this when a seat has changed in the menu.
func picked() -> void:
	if enemy == GAMES or _api == null or not _offline():
		return
	var page := _page()
	if page == null or page.lay != _lay:
		return
	var now := _read(page)
	for seat: String in _enemy_seats(page):
		if _infantry and _seats.get(seat) == HIM and now[seat] == load(BOTS).FIRST:
			now[seat] = HIM
	if now != _seats:
		_seats = now
		_keep(page)


## Who sits where on the page, him by his own id.
func _read(page: Script) -> Dictionary:
	var out: Dictionary = page.bots.duplicate()
	var row := _row(page)
	for i: int in _him._his:
		if _him._words.size() == row.size() and out.get(row[i]) == COPY_OF:
			out[row[i]] = HIM
	return out


## Every seat with a line of its own on the page, in the page's order: all but yours.
func _row(page: Script) -> Array:
	return Array(load(PLACES).seats(page.lay.x, page.lay.y)).filter(func(seat: String) -> bool: return seat != MINE)


func _enemy_seats(page: Script) -> Array:
	return _row(page).filter(func(seat: String) -> bool: return _place(seat) > 0 and page.bots.has(seat))


func _place(seat: String) -> int:
	return load(PLACES).seat_side(seat)


## Whether this window is in no online game and in no lobby. If an update renamed something here, that counts as no.
func _offline() -> bool:
	var net: Variant = load(NET)
	if net.role != net.Role.OFF or (net.session != null and not net.session.clients.is_empty()):
		return false
	return ResourceLoader.exists(LOBBY) and (load(LOBBY).i == null or load(LOBBY).i.lobby == 0)


func _in_infantry() -> bool:
	return is_instance_valid(_him._menu) and _him._menu.get(&"infantry") == true


func _show(page: Script) -> void:
	if not _him._menu_open():
		return
	if _him._seats_page_open():
		# The page is drawn anew and takes the keyboard. You stay on its button that you are on, or in the extender's menu.
		var on := _him.get_viewport().gui_get_focus_owner()
		var on_page := on != null and on.has_meta(&"seat_key")
		page._again(_him._menu, on.get_meta(&"seat_key") if on_page else "teams")
		if not on_page and is_instance_valid(on):
			on.grab_focus()
	elif _him._menu.get(&"_seats_btn") is Button:
		load(STYLE).set_value(_him._menu._seats_btn, page.summary(_infantry))
		_him._show_summary()


# --- A match to watch ---

func _on_watched(chosen: String) -> void:
	watched = chosen


## The game's menu is there. A match that you clicked before that didn't come about.
func menu_up(menu: Node) -> void:
	_next_is_his = false
	_to_say = false
	var click := _on_play.bind(menu)
	if menu.has_signal(&"play_pressed") and not menu.is_connected(&"play_pressed", click):
		menu.connect(&"play_pressed", click)


## The game takes over what the menu says as soon as you click, deletes the menu, and builds the match two frames later.
func _on_play(_map: int, menu: Node) -> void:
	if _api != null and watched != GAMES and menu.get(&"spectate") == true and menu.get(&"infantry") != true:
		_seat_mine.call_deferred(menu.get_parent())


## Your seat has no bot in the match's list, and the game would put its first one there.
func _seat_mine(game: Node) -> void:
	var cfg: Variant = game.get(&"cfg") if is_instance_valid(game) else null
	var seats: Variant = cfg.get(&"seat_bots") if cfg != null else null
	var id := _id(watched)
	if not seats is Dictionary or seats.is_empty() or seats.has(MINE) or id == "" or not _offline():
		return
	_next_is_his = id == HIM
	_to_say = true
	if id != HIM:
		seats[MINE] = _allowed_there(id, cfg)
		print("[fubarfor] watching: %s has your seat%s" % [load(BOTS).word(seats[MINE]),
			"" if seats[MINE] == id else ", %s can't play here" % watched])
		return
	seats[MINE] = COPY_OF
	print("[fubarfor] watching: %s has your seat" % watched)


## Who plays for this bot in such a match: the game keeps GAMBIT out of some, and asks the same for all other seats.
func _allowed_there(id: String, cfg: Object) -> String:
	var sides: Variant = cfg.get(&"page_sides")
	var on_each: Variant = cfg.get(&"page_seats")
	return load(BOTS).in_mode(id, false, Vector2i(sides, on_each) if sides is int and on_each is int else Vector2i(2, 1))


## fubarfor.gd calls this when a match begins, before it asks who has your seat.
func match_begins(game: Node) -> void:
	var cfg: Variant = game.get(&"cfg")
	if _next_is_his and cfg is Object:
		cfg.set_meta(HIS, true)
	_next_is_his = false
	his_mine = cfg is Object and cfg.has_meta(HIS)


## fubarfor.gd calls this when a saved match has come back with him in this seat. If it is yours, a restart of a match to
## watch keeps him there.
func resumed(seat: Dictionary) -> void:
	if seat.team == _place(MINE) and seat.force <= 0:
		seat.cmd.game.cfg.set_meta(HIS, true)


## fubarfor.gd calls this when a match has its first general.
func match_up() -> void:
	if _to_say:
		_to_say = false
		_say_who()


## The game shows no general's name while you watch. This names those who really have the seats.
func _say_who() -> void:
	var by_side := {}
	# The game names a side after its army, so yours isn't always BLUE. It can have six sides.
	var names := []
	for seat: Dictionary in _him._seats():
		if seat.cmd.game._round_t >= SAY_AT_S:
			by_side.get_or_add(seat.team, []).append(seat.entry.name)
			names = seat.cmd.game.TEAM_NAME
	if by_side.is_empty():
		# The match isn't running yet. One that you leave now has no general any more.
		if not _him._commanders.is_empty():
			_him.get_tree().create_timer(1.0).timeout.connect(_say_who)
		return
	by_side.sort()
	var words := by_side.keys().map(func(side: int) -> String:
		return "%s: %s" % [names[side] if side < names.size() else "SIDE %d" % (side + 1), " and ".join(by_side[side])])
	print("[fubarfor] watching %s" % ", ".join(words))
	if _api.has_method(&"notify"):
		_api.notify(",  ".join(words), "info", SAY_FOR_S)


## Whether FUBAR has this seat in the match that begins, one without a player.
func his_to_watch(seat: String, bot: String) -> bool:
	return his_mine and seat == MINE and bot == COPY_OF
