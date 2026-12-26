class_name Season
extends RefCounted
## The holiday of the match. The server says which one it is, by the calendar of the host, and puts
## its cards in the decks: see data/cards/seasons.json. Here is only what it hangs on the table.

const NONE := ""
## Colours of the lights around the table. The quiet days hang nothing.
const LIGHTS: Dictionary[String, Array] = {
	"natal": [Color("e8483f"), Color("f6bf45"), Color("4fae62"), Color("5aa9dc")],
	"ano_novo": [Color("f6bf45"), Color("fbeecb")],
	"carnaval": [Color("d957b8"), Color("f6bf45"), Color("45c4b0"), Color("8b5fd6")],
	"festa_junina": [Color("ef7f2e"), Color("f6bf45"), Color("e8483f"), Color("fbeecb")],
	"independencia": [Color("3da35d"), Color("f6d13d")],
	"aniversario_da_cidade": [Color("5aa9dc"), Color("fbeecb"), Color("e8483f")],
}

static var current := NONE
## The developer mode may show another time of the year: its code, or null for the real one.
static var forced: Variant = null


static func lights() -> Array:
	return LIGHTS.get(current if forced == null else String(forced), [])
