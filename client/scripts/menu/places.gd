class_name Places
extends RefCounted
## The city behind the menu. To add a place, drop the picture in art/places/ and write one line
## here: nothing else changes. Pictures are 16:9 with the subject on the right, because the
## panel of the menu covers the left.

const FOLDER := "res://art/places/%s.webp"
const ALL: Array[Dictionary] = [
	{"file": "paranapiacaba", "name": "Paranapiacaba"},
	{"file": "paco-municipal", "name": "Paço Municipal"},
	{"file": "shopping-abc", "name": "Shopping ABC"},
]


## A picture of this size takes long to open, so each one is kept.
static var _pictures: Dictionary[int, Texture2D] = {}


static func title(index: int) -> String:
	return ALL[index]["name"]


static func picture(index: int) -> Texture2D:
	if not _pictures.has(index):
		_pictures[index] = load(FOLDER % ALL[index]["file"])
	return _pictures[index]
