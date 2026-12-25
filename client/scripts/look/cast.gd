class_name Cast
extends RefCounted
## The ready-made characters. The position in the list is the number the protocol sends.
## Each one has its own colour, which marks everything that person owns, and a folder of
## pictures: one standing and one for each way of feeling.

## How the person takes things. It changes rhythm and lines, never the rules.
enum Temper { HOT, DRAMATIC, CYNIC, DREAMY }

const FOLDER := "res://art/cast/%s/%s"
## Pictures of the design sheets, pixel by pixel, and the same ones enlarged three times.
const SHEETS := "res://art/fichas/%s/%s.png"
const SHEETS_HD := "res://art/fichas_hd/%s/%s.png"
## The large scene of the choice: the scenery and, apart, the person with nothing behind.
const STAGE := "res://art/stage/%s/%s.webp"
const CALM := &"calm"
const REACTIONS: Array[StringName] = [CALM, &"wary", &"rage", &"shock", &"smug", &"loss", &"bored", &"laugh", &"sweat", &"cheer"]
const PEOPLE: Array[Dictionary] = [
	{"slug": "operario", "name": "Operário do ABC", "short": "Operário", "color": Color("5266b8"), "temper": Temper.HOT,
		"tag": "Força industrial", "note": "Pragmático, esperto e sempre disposto a negociar (ou peitar) quando preciso.", "says": "Aqui é raiz!",
		"traits": [["Trabalho", "gear"], ["Raça", "arm"], ["Resiliência", "factory"]]},
	{"slug": "ze", "name": "Zé do Pastel", "short": "Zé do Pastel", "color": Color("f0a81c"), "temper": Temper.CYNIC,
		"tag": "O ambulante oficial do ABC", "note": "Carismático, malandro, negociador e político.", "says": "Vai um pastelzinho?!",
		"traits": [["Comércio", "mall"], ["Negociação", "trade"], ["Carisma", "megaphone"]]},
	{"slug": "barao", "name": "O Barão", "short": "O Barão", "color": Color("b3202f"), "temper": Temper.CYNIC,
		"tag": "O mestre das negociações", "note": "Aristocrata enigmático, carismático e sempre um passo à frente no tabuleiro.", "says": "Tutorial? Eu faço as regras!",
		"traits": [["Estratégia", "rook"], ["Persuasão", "gossip"], ["Influência", "medal"]]},
	{"slug": "doidinho", "name": "Doidinho do Centro", "short": "Doidinho", "color": Color("1f8f77"), "temper": Temper.DREAMY,
		"tag": "O prefeito da Oliveira Lima", "note": "Conhece todo mundo, tem a chave de tudo e sempre sabe de um atalho.", "says": "Eu conheço o dono!",
		"traits": [["Contatos", "people"], ["Improviso", "bulb"], ["Lábia", "megaphone"]]},
	{"slug": "rei", "name": "O Rei do Rolê", "short": "Rei do Rolê", "color": Color("37a2c6"), "temper": Temper.HOT,
		"tag": "O playboy da Portugal", "note": "Sempre ostentando, resolvendo tudo no crédito e pronto para fechar o rolê.", "says": "Meu pai faz o Pix!",
		"traits": [["Ostentação", "star"], ["Network", "network"], ["Sorte", "dice"]]},
	{"slug": "madame", "name": "Madame da Figueiras", "short": "Madame", "color": Color("9450a0"), "temper": Temper.DRAMATIC,
		"tag": "Dona da rua", "motto": "Sofisticação e poder", "low": 36.0, "note": "Elegante, exigente e sempre pronta para arrematar o imóvel mais caro.", "says": "Eu compro a rua!",
		"traits": [["Luxo", "gem"], ["Astúcia", "mask"], ["Capital", "bag"]]},
]

## Pictures already asked for. A drawing keeps no hold on its texture, so somebody must.
static var _pictures: Dictionary[String, Texture2D] = {}
static var _rooms: Dictionary[int, Vector2] = {}


static func count() -> int:
	return PEOPLE.size()


static func is_valid(character: int) -> bool:
	return character >= 0 and character < PEOPLE.size()


static func title(character: int) -> String:
	return PEOPLE[character]["name"] if is_valid(character) else "Alguém"


## The name where there is little room.
static func short_title(character: int) -> String:
	return PEOPLE[character]["short"] if is_valid(character) else "Alguém"


## What it stands for. Most are known by the nickname.
static func motto(character: int) -> String:
	return PEOPLE[character].get("motto", tag(character)) if is_valid(character) else ""


## Three words with a drawing each. They are only personality: nobody plays better for them.
static func traits(character: int) -> Array:
	return PEOPLE[character]["traits"] if is_valid(character) else []


## The nickname under the name.
static func tag(character: int) -> String:
	return PEOPLE[character]["tag"] if is_valid(character) else ""


static func note(character: int) -> String:
	return PEOPLE[character]["note"] if is_valid(character) else ""


static func says(character: int) -> String:
	return PEOPLE[character]["says"] if is_valid(character) else ""


static func color(character: int) -> Color:
	return PEOPLE[character]["color"] if is_valid(character) else Palette.NEUTRAL


static func temper(character: int) -> Temper:
	return (PEOPLE[character]["temper"] if is_valid(character) else Temper.HOT) as Temper


## Head and shoulders with one feeling. Who has no picture for it keeps the calm one. `large` asks
## for the enlarged copy, for whoever fills the screen.
static func face(character: int, pose := CALM, large := false) -> Texture2D:
	return _picture(character, "%s.webp" % pose, "calm.webp", large)


## The whole person, standing.
static func body(character: int, large := false) -> Texture2D:
	return _picture(character, "body.svg", "body.svg", large)


## How much lower the name goes on the stage, for whoever has something to show at the waist.
static func name_drop(character: int) -> float:
	return PEOPLE[character].get("low", 0.0) if is_valid(character) else 0.0


static func scenery(character: int) -> Texture2D:
	return _kept(STAGE % [_slug(character), "back"])


## In the same frame as the scenery, twice as large.
static func hero(character: int) -> Texture2D:
	return _kept(STAGE % [_slug(character), "hero"])


static func _kept(path: String) -> Texture2D:
	if not _pictures.has(path):
		_pictures[path] = load(path)
	return _pictures[path]


## The room a large face needs. It is the same for every reaction, so nobody changes size when
## the feeling changes. A scene of joy is a wider picture and has its own.
static func face_room(character: int, pose: StringName) -> Vector2:
	if pose not in REACTIONS:
		return face(character, pose, true).get_size()
	if not _rooms.has(character):
		var room := Vector2.ZERO
		for reaction: StringName in REACTIONS:
			room = room.max(face(character, reaction, true).get_size())
		_rooms[character] = room
	return _rooms[character]


## The sheets come first; the older cut-outs answer for what the sheets do not have.
static func _picture(character: int, file: String, otherwise: String, large: bool) -> Texture2D:
	for sheet: String in ([SHEETS_HD, SHEETS] if large else [SHEETS]):
		var png := sheet % [_slug(character), file.get_basename()]
		if _pictures.has(png):
			return _pictures[png]
		if ResourceLoader.exists(png):
			_pictures[png] = load(png)
			return _pictures[png]
	var path := FOLDER % [_slug(character), file]
	if not _pictures.has(path):
		_pictures[path] = load(path if ResourceLoader.exists(path) else FOLDER % [_slug(character), otherwise])
	return _pictures[path]


static func _slug(character: int) -> String:
	return PEOPLE[character if is_valid(character) else 0]["slug"]
