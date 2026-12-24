class_name Palette
extends RefCounted
## Provisional characters: one colour each. Order matches the avatar number of the protocol.

const AVATARS: Array[Color] = [
	Color("d1432f"), Color("2f6db5"), Color("e8ab25"),
	Color("3c955a"), Color("87519f"), Color("1f9a98"),
]
const AVATAR_NAMES: Array[String] = ["Vermelho", "Azul", "Amarelo", "Verde", "Roxo", "Turquesa"]
const NEUTRAL := Color("8d918c")


static func avatar(index: int) -> Color:
	return AVATARS[index] if index >= 0 and index < AVATARS.size() else NEUTRAL
