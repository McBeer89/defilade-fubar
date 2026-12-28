extends RefCounted
## Writes into the log when the game wanted an air strike for him, and what came of it. fubarfor.gd, beside this file,
## runs it every second of the match, inside his own turn. It changes nothing in the match. What it remembers is in
## seat.jets.
##
## The game orders jets and guided bombs for its generals by itself, for him too: a target that is worth the price in
## sight of his men, a helipad, a research building and the money. In three matches against GAMBIT he had a target
## three times once both buildings stood, and never the money. This shows whether that changes. The game notes for
## itself why it held back, and this part only reads that. On a side with several seats each has notes of its own. A
## target that turns up while a jet for the one before is still on order doesn't get a line.

## What it is called in the log -> the game's script that plans it.
const PLANS := {
	"a jet": "res://scripts/logistics/rts_jet.gd",
	"a guided bomb": "res://scripts/logistics/rts_jdam.gd",
}
## How the game's notes begin when it had a target, and what that says in the log. Any other note says that there was
## none, or that it wasn't looking.
const NOTES := {
	"the purse": "too little money",
	"no research": "no research building",
	"no pad": "no helipad",
	"its pad refused": "the helipad took no order",
	"one ordered": "ordered",
	"its own within": "his own men too near",
	"held": "too much anti-air on the way",
	"the knot": "nobody saw the target any more",
	"the call refused": "it couldn't be called",
}
const CALLED := "called"
const NONE := "no note yet"
## The same thing again within this time is still the same target.
const SAME_S := 60.0


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("jets"):
		seat.jets = {"last": {}, "count": {}, "when": {}}
	var jets: Dictionary = seat.jets
	for what: String in PLANS:
		var note := _note(PLANS[what], seat.team)
		# The first note he reads may be from the match before: the game keeps them.
		var before: String = jets.last.get(what, note)
		if note != NONE:
			jets.last[what] = note
		if note in [NONE, before]:
			continue
		var said := CALLED if note == "" else _said(note)
		var key := "%s: %s" % [what, said]
		if said == "" or now - jets.when.get(key, -INF) < SAME_S:
			if said != "":
				jets.when[key] = now
			continue
		jets.when[key] = now
		jets.count[key] = jets.count.get(key, 0) + 1
		print("[fubarfor] %d:%02d side %d: a target for %s: %s, %d in the bank" % [int(now) / 60, int(now) % 60,
			seat.team, what, said, seat.cmd.net.balance(seat.team)])
	return true


func line(seat: Dictionary) -> String:
	var count: Dictionary = seat.get("jets", {}).get("count", {})
	if count.is_empty():
		return ""
	return "targets for air strikes: %s" % ", ".join(count.keys().map(func(key: String) -> String:
		return "%s %d" % [key, count[key]]))


## Why the game held back the last time. After an update it may not say so any more.
static func _note(path: String, team: int) -> String:
	var notes: Variant = load(path).get(&"why") if ResourceLoader.exists(path) else null
	return str(notes.get(team, NONE)) if notes is Dictionary else NONE


static func _said(note: String) -> String:
	for begins: String in NOTES:
		if note.begins_with(begins):
			return NOTES[begins]
	return ""
