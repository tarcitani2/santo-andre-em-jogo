class_name Cast
extends RefCounted
## The six characters. The position in the list is the avatar number of the protocol.

enum Top { CAP, AFRO, STRAW_HAT, BUN, HELMET, SHORT }


class Person:
	var title: String
	var coat: Color
	var skin: Color
	var hair: Color
	var top: Top
	var beard: bool
	var glasses: bool

	func _init(title_: String, coat_: String, skin_: String, hair_: String, top_: Top, beard_ := false, glasses_ := false) -> void:
		title = title_
		coat = Color(coat_)
		skin = Color(skin_)
		hair = Color(hair_)
		top = top_
		beard = beard_
		glasses = glasses_


static var _people: Array[Person] = [
	Person.new("Boné laranja", "f2711c", "b5784a", "2b1d16", Top.CAP, true),
	Person.new("Black power rosa", "e84393", "7a4a2f", "1d1512", Top.AFRO),
	Person.new("Chapéu verde", "1fa35b", "e0ac82", "6b4a2b", Top.STRAW_HAT),
	Person.new("Óculos roxo", "7a4fd0", "f0c8a4", "a04c1f", Top.BUN, false, true),
	Person.new("Capacete azul", "2fa8e0", "c68e5f", "2b1d16", Top.HELMET),
	Person.new("Terno grafite", "3b4252", "8d5a3a", "d5d8dc", Top.SHORT, true),
]
static var _nobody := Person.new("Ninguém", "8b95a5", "c9cdd4", "8b95a5", Top.SHORT)


static func count() -> int:
	return _people.size()


static func person(avatar: int) -> Person:
	return _people[avatar] if avatar >= 0 and avatar < _people.size() else _nobody
