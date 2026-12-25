class_name Palette
extends RefCounted
## Colours of the game. See docs/design/direcao-visual.md.
## Paper and ink carry everything. Each accent means one thing and is never decoration.

const INK := Color("131014")
const PAPER := Color("f6e5c7")
const SLATE := Color("332a2f")
## Your move, and the clock.
const CLOCK := Color("f4b025")
## Somebody interrupted: outbid, sabotage, a shout.
const STRIKE := Color("cc262e")
## Done and confirmed by the server.
const SIGNED := Color("66b89e")
## Overdue, or impossible to undo.
const DEBT := Color("8b1b2d")
## Network, movement and neutral information.
const TRANSIT := Color("8fb9cc")
const NEUTRAL := Color("948a86")
