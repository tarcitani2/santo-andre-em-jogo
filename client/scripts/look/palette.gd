class_name Palette
extends RefCounted
## Colours of the game. See docs/design/direcao-visual.md.
## Paper and ink carry everything. Each accent means one thing and is never decoration.

const INK := Color("141625")
const PAPER := Color("fff3da")
const SLATE := Color("343853")
## Your move, and the clock.
const CLOCK := Color("ffd34d")
## Somebody interrupted: outbid, sabotage, a shout.
const STRIKE := Color("ff493b")
## Done and confirmed by the server.
const SIGNED := Color("5de2ce")
## Overdue, or impossible to undo.
const DEBT := Color("a31c32")
## Network, movement and neutral information.
const TRANSIT := Color("98c8ff")
const NEUTRAL := Color("8b8fa6")

## One per person in the room, by the number the protocol uses.
const PEOPLE: Array[Color] = [
	Color("f58a1f"), Color("f76fb0"), Color("46b36c"), Color("8b6cf6"), Color("2e86de"), Color("a8653a"),
]
const PEOPLE_NAMES: Array[String] = ["Tangerina", "Rosa", "Verde", "Violeta", "Azul", "Barro"]


static func person(color: int) -> Color:
	return PEOPLE[color] if color >= 0 and color < PEOPLE.size() else NEUTRAL
