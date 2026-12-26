class_name Season
extends RefCounted
## The holiday of the match. The server says which one it is, by the calendar of the host, and puts
## its cards in the decks: see data/cards/seasons.json. Here is only what it leaves on the table.
##
## Each holiday has a folder in art/season/ with its own things, and none borrows from another:
## `canto`, `a` and `b` lie on the table; `pende0`, `pende1`... hang from the top; `faixa` goes all
## around; `solto0`, `solto1`... are the crumbs. For the first screen, `brasao` goes behind the
## crest, `borda` on the edge of the keys and `voa0`... in the air. A piece that is not there is
## not drawn.

const NONE := ""
## Whoever dresses for the holiday: `call_group(Season.GROUP, "dress")` when it changes.
const GROUP := &"season"
const ART := "res://art/season/%s/%s.svg"
## Only Christmas has lights.
const LIGHTS: Dictionary[String, Array] = {
	"natal": [Color("e8483f"), Color("f6bf45"), Color("4fae62"), Color("5aa9dc")],
}
## What falls straight from the edge. Everything else hangs on a cord.
const LOOSE: Array[String] = ["ano_novo", "carnaval", "padroeira"]
const NEW_YEAR := "ano_novo"

static var current := NONE
## The developer mode may show another time of the year: its code, or null for the real one.
static var forced: Variant = null
## The pictures of the season on the table. What is drawn does not keep them by itself.
static var _art: Dictionary[String, Texture2D] = {}
static var _art_of := NONE


static func shown() -> String:
	return current if forced == null else String(forced)


static func lights() -> Array:
	return LIGHTS.get(shown(), [])


static func piece(name: String) -> Texture2D:
	if _art_of != shown():
		_art.clear()
		_art_of = shown()
	if not _art.has(name):
		var path := ART % [_art_of, name]
		_art[name] = load(path) if ResourceLoader.exists(path) else null
	return _art[name]


## The pieces `name0`, `name1` and so on.
static func pieces(name: String) -> Array[Texture2D]:
	var found: Array[Texture2D] = []
	while true:
		var next := piece("%s%d" % [name, found.size()])
		if next == null:
			break
		found.append(next)
	return found


## The year that the balloons welcome: in December it is still to come.
static func new_year(today: Dictionary) -> int:
	return int(today["year"]) + (1 if int(today["month"]) > 6 else 0)
