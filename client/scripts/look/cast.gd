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
	{"slug": "operario", "name": "Seu Valdir da Vólquis", "short": "Seu Valdir", "color": Color("5266b8"), "temper": Temper.HOT,
		"tag": "35 anos de firma", "note": "Veterano da linha de montagem do ABC. Toma café no copo americano e jura que tudo era mato.", "says": "35 anos de firma!",
		"traits": [["Montagem", "gear"], ["Hora Extra", "arm"], ["Churrasco", "factory"]]},
	{"slug": "ze", "name": "Zé do Pastel", "short": "Zé do Pastel", "color": Color("f0a81c"), "temper": Temper.CYNIC,
		"tag": "O ambulante oficial do ABC", "note": "Carismático, malandro, negociador e político.", "says": "Vai um pastelzinho?!",
		"traits": [["Comércio", "mall"], ["Negociação", "trade"], ["Carisma", "megaphone"]]},
	{"slug": "barao", "name": "O Barão", "short": "O Barão", "color": Color("b3202f"), "temper": Temper.CYNIC,
		"tag": "O mestre das negociações", "note": "Aristocrata enigmático, carismático e sempre um passo à frente no tabuleiro.", "says": "Tutorial? Eu faço as regras!",
		"traits": [["Estratégia", "rook"], ["Persuasão", "gossip"], ["Influência", "medal"]]},
	{"slug": "doidinho", "name": "Doidinho do Centro", "short": "Doidinho", "color": Color("1f8f77"), "temper": Temper.DREAMY,
		"tag": "O prefeito da Oliveira Lima", "note": "Conhece todo mundo, tem a chave de tudo e sempre sabe de um atalho.", "says": "Eu conheço o dono!",
		"traits": [["Contatos", "people"], ["Matilha", "bulb"], ["Lábia", "megaphone"]]},
	{"slug": "rei", "name": "O Rei do Rolê", "short": "Rei do Rolê", "color": Color("37a2c6"), "temper": Temper.HOT,
		"tag": "O playboy da Portugal", "note": "Sempre ostentando, resolvendo tudo no crédito e pronto para fechar o rolê.", "says": "Meu pai faz o Pix!",
		"traits": [["Ostentação", "star"], ["Network", "network"], ["Sorte", "dice"]]},
	{"slug": "madame", "name": "Madame da Figueiras", "short": "Madame", "color": Color("9450a0"), "temper": Temper.DRAMATIC,
		"tag": "Dona da rua", "motto": "Sofisticação e poder", "low": 36.0, "note": "Elegante, exigente e sempre pronta para arrematar o imóvel mais caro.", "says": "Eu compro a rua!",
		"traits": [["Luxo", "gem"], ["Astúcia", "mask"], ["Capital", "bag"]]},
	{"slug": "cadu", "name": "Cadu do BCT", "short": "Cadu", "color": Color("2e7d32"), "temper": Temper.DRAMATIC,
		"tag": "O eterno quadrimestre", "note": "Militante de assembleia da UF-ABÊCÊ. Calcula o aluguel por integral tripla e ainda erra o troco.", "says": "Tô sofrendo no BCT!",
		"traits": [["Assembleia", "megaphone"], ["Bandejão", "bag"], ["BCT", "bulb"]]},
	{"slug": "tonho", "name": "Seu Tonho da C.P.T.R.E.M.", "short": "Seu Tonho", "color": Color("0097a7"), "temper": Temper.HOT,
		"tag": "Linha 10 Turquesa", "note": "Maquinista veterano. Todo negócio atrasa por falha de sinalização entre Utinga e Saladino.", "says": "Maiores intervalos!",
		"traits": [["Linha 10", "rail"], ["Apito", "megaphone"], ["Atraso", "history"]]},
	{"slug": "lurdes", "name": "Dona Lurdes da Neblina", "short": "Dona Lurdes", "color": Color("4e6e3a"), "temper": Temper.CYNIC,
		"tag": "A bruxa do cambuci", "note": "De Paranapiacaba, negocia terreno na neblina com um golinho de cambuci e um sorriso maroto.", "says": "Golinho de cambuci!",
		"traits": [["Cambuci", "sparkle"], ["Mandiga", "mask"], ["Neblina", "flood"]]},
	{"slug": "cleiton", "name": "Cleiton do Panfleto", "short": "Cleiton", "color": Color("ef6c00"), "temper": Temper.HOT,
		"tag": "Puxador da Oliveira Lima", "note": "Ninguém cruza o calçadão sem levar sete cartãozinhos no bolso e entrar na galeria.", "says": "Entra sem compromisso!",
		"traits": [["Panfleto", "cards"], ["Calçadão", "road"], ["Insistência", "megaphone"]]},
	{"slug": "ro", "name": "Rô do Beco Diana", "short": "Rô do Beco", "color": Color("c2185b"), "temper": Temper.CYNIC,
		"tag": "A dona da madrugada", "note": "Conhece todos os segredos da Travessa Diana. Ninguém tem coragem de recusar uma oferta dela.", "says": "Custa só essa rua!",
		"traits": [["Madrugada", "star"], ["Segredos", "mask"], ["Olho Clínico", "inspector"]]},
	{"slug": "gilvao", "name": "Gilvão da Obra", "short": "Gilvão", "color": Color("1976d2"), "temper": Temper.DRAMATIC,
		"tag": "O prefeito do asfalto", "note": "Corta fita até de tampa de bueiro com tesoura dourada e já grava o vídeo pro Reels.", "says": "Grava pro Reels!",
		"traits": [["Inauguração", "works"], ["Asfalto", "road"], ["Reels", "sparkle"]]},
	{"slug": "biel", "name": "Biel do Liceuzão", "short": "Biel", "color": Color("283593"), "temper": Temper.CYNIC,
		"tag": "O herdeiro do Jardim", "note": "Acha tudo cringe, nunca pegou ônibus e resolve dívida ameaçando ligar pro pai.", "says": "Fala com meu pai!",
		"traits": [["Mensalidade", "bag"], ["Cartão Black", "gem"], ["SUV", "auto"]]},
	# From here on, only for who knows the code of the menu. See SecretCode and Voices.
	{"slug": "vitor", "name": "Vitor", "short": "Vitor", "color": Color("6c7ae0"), "temper": Temper.DREAMY, "scene": SECRET_SCENE,
		"tag": "A mochila com pernas", "note": "Carrega a casa inteira nas costas e ainda derruba o dado. Pede desculpa até quando ganha.", "says": "Caraca, sou eu?!",
		"traits": [["Mochila", "bag"], ["Milkshake", "party"], ["Dado voador", "dice"]]},
	{"slug": "juninho", "name": "Juninho", "short": "Juninho", "color": Color("e5484d"), "temper": Temper.HOT, "scene": SECRET_SCENE,
		"tag": "O monstro da tortinha", "note": "Treina peito, costas e aluguel. Só larga o halter por uma tortinha de morango.", "says": "Bora, monstro!",
		"traits": [["Shape", "arm"], ["Morango", "gift"], ["Mais uma", "rate_up"]]},
	{"slug": "lucas", "name": "Lucas Alonso", "short": "Lucas", "color": Color("5b7d68"), "temper": Temper.CYNIC, "scene": SECRET_SCENE,
		"tag": "O fiscal da vírgula", "note": "Ajusta os óculos, corrige o seu português e fecha negócio entre um lámen e outro.", "says": "Tecnicamente, é meu.",
		"traits": [["Blazer", "bank"], ["Lámen", "party"], ["Tecnicamente", "doc"]]},
	{"slug": "baiano", "name": "Baiano", "short": "Baiano", "color": Color("a9794f"), "temper": Temper.DRAMATIC, "scene": SECRET_SCENE,
		"tag": "O último romântico", "note": "Coração de novela das nove. Cada aluguel é uma traição e cada compra, um casamento.", "says": "Oxe, me apaixonei!",
		"traits": [["Romance", "star"], ["Drama", "mask"], ["Filosofia", "bulb"]]},
	{"slug": "suzu", "name": "Suzu", "short": "Suzu", "color": Color("d39a4a"), "temper": Temper.CYNIC, "scene": SECRET_SCENE,
		"tag": "O dono do palco", "note": "Fala pouco e toca alto. Trata a cidade como palco e o seu aluguel como couvert.", "says": "Solta o som.",
		"traits": [["Guitarra", "music"], ["Palco", "sound"], ["Troféu", "medal"]]},
	{"slug": "matheus", "name": "Matheus Sodré", "short": "Matheus", "color": Color("1b7a50"), "temper": Temper.HOT, "scene": SECRET_SCENE,
		"tag": "O camisa dez", "note": "Leva até par ou ímpar a sério. Entra em campo para levantar a taça, nunca para competir.", "says": "Respeita o campeão!",
		"traits": [["Camisa 10", "star"], ["Dados", "dice"], ["Taça", "crown"]]},
	{"slug": "chines", "name": "Chinês", "short": "Chinês", "color": Color("5f78a8"), "temper": Temper.DREAMY, "scene": SECRET_SCENE,
		"tag": "O rei da batata", "note": "Rei coroado com batata frita. Ninguém sabe o que ele está pensando, nem ele.", "says": "Tem batata aí?",
		"traits": [["Coroa", "crown"], ["Fome", "party"], ["Caos", "sparkle"]]},
	{"slug": "stone", "name": "Stone", "short": "Stone", "color": Color("8d7bb0"), "temper": Temper.CYNIC, "scene": SECRET_SCENE,
		"tag": "O coração de pedra", "note": "Coração de pedra e ângulo perfeito. Para no meio da negociação para tirar uma foto.", "says": "Pega o meu melhor lado.",
		"traits": [["Selfie", "screen"], ["Terno lilás", "gem"], ["Pedra", "shield"]]},
	{"slug": "tarcitani", "name": "Tarcitani", "short": "Tarcitani", "color": Color("3f6a88"), "temper": Temper.CYNIC, "scene": SECRET_SCENE,
		"tag": "O dono do código", "note": "Fone no ouvido, garrafinha na mão e a calma de quem escreveu as regras do jogo.", "says": "Calma. Eu fiz o jogo.",
		"traits": [["Fone", "music"], ["Hidratado", "flood"], ["Código", "code"]]},
]
## Where the secret ones begin. They come last, so a room never deals one by itself.
const SECRET_FROM := 13
const SECRET_SCENE := "sz"

## Pictures already asked for. A drawing keeps no hold on its texture, so somebody must.
## The small ones stay. The large ones come and go.
static var _pictures: Dictionary[String, Texture2D] = {}
static var _large: Dictionary[String, Texture2D] = {}
static var _weight := 0
const MOST_WEIGHT := 256 * 1024 * 1024


static func count() -> int:
	return PEOPLE.size()


## Those that anybody may choose, right after installing.
static func open_count() -> int:
	return SECRET_FROM


static func is_secret(character: int) -> bool:
	return character >= SECRET_FROM and is_valid(character)


## Whether this computer may choose that one. Everybody sees the ones that others choose.
static func is_open(character: int) -> bool:
	return is_valid(character) and (not is_secret(character) or Preferences.secret_cast)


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
	return _kept(STAGE % [PEOPLE[character].get("scene", _slug(character)), "back"])


## The fist with the key, held out to whoever is looking. Only the secret ones have it.
static func key_picture(character: int) -> Texture2D:
	return _kept(FOLDER % [_slug(character), "key.webp"])


static func slug(character: int) -> String:
	return _slug(character)


## In the same frame as the scenery, twice as large.
static func hero(character: int) -> Texture2D:
	return _kept(STAGE % [_slug(character), "hero"])


## Large pictures leave the memory of the video when others need the room, the oldest first. Whoever
## draws one only once has to keep it.
static func _kept(path: String) -> Texture2D:
	if _large.has(path):
		var known := _large[path]
		_large.erase(path)
		_large[path] = known
		return known
	var picture := _take(path)
	_large[path] = picture
	_weight += _weight_of(picture)
	while _weight > MOST_WEIGHT and _large.size() > 1:
		var oldest: String = _large.keys()[0]
		_weight -= _weight_of(_large[oldest])
		_large.erase(oldest)
	return picture


## Bytes in the memory of the video: four for each point, and a third more for the smaller copies.
static func _weight_of(picture: Texture2D) -> int:
	return picture.get_width() * picture.get_height() * 16 / 3


## From the background when it was asked before, or at once.
static func _take(path: String) -> Texture2D:
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		return load(path)
	return ResourceLoader.load_threaded_get(path)


static func _ask(path: String) -> void:
	if not _large.has(path) and not _pictures.has(path) and ResourceLoader.exists(path) \
			and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(path)


## Brings the faces of these people in the background, before somebody makes one.
static func prepare(people: Array[int]) -> void:
	for character: int in people:
		if is_valid(character):
			for reaction: StringName in REACTIONS:
				_ask(SHEETS % [_slug(character), reaction])
				_ask(SHEETS_HD % [_slug(character), reaction])


## One small face of somebody, in the background, and whether it has arrived.
static func prepare_face(character: int, pose: StringName) -> void:
	_ask(SHEETS % [_slug(character), pose])


static func is_face_ready(character: int, pose: StringName) -> bool:
	return ResourceLoader.load_threaded_get_status(SHEETS % [_slug(character), pose]) != ResourceLoader.THREAD_LOAD_IN_PROGRESS


## What the show of the secret cast draws, one after another and in the time of the song.
static func prepare_secret() -> void:
	for character: int in range(SECRET_FROM, PEOPLE.size()):
		for file: String in ["body", "rage", "shock", "calm"]:
			_ask(SHEETS_HD % [_slug(character), file])
		_ask(FOLDER % [_slug(character), "key.webp"])


## The same for the large scene of the choice.
static func prepare_stage(character: int) -> void:
	for path: String in _stage_paths(character):
		_ask(path)


static func is_stage_ready(character: int) -> bool:
	return _stage_paths(character).all(func(path: String) -> bool:
		return _large.has(path) or ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS)


static func _stage_paths(character: int) -> Array[String]:
	return [STAGE % [PEOPLE[character].get("scene", _slug(character)), "back"], STAGE % [_slug(character), "hero"]]


## The room a large face needs. It is the same for every reaction, so nobody changes size when
## the feeling changes. A scene of joy is a wider picture and has its own.
static func face_room(character: int, pose: StringName) -> Vector2:
	return Heads.ROOMS[_slug(character)] if pose in REACTIONS else face(character, pose, true).get_size()


const BANTER_FALLBACK: Dictionary[String, String] = {
	"bored": "loss", "laugh": "smug", "sweat": "wary", "cheer": "calm",
}


## The sheets come first; the older cut-outs answer for what the sheets do not have.
static func _picture(character: int, file: String, otherwise: String, large: bool) -> Texture2D:
	var stem := file.get_basename()
	var tries: Array[String] = [stem]
	if BANTER_FALLBACK.has(stem):
		tries.append(BANTER_FALLBACK[stem])
	for candidate: String in tries:
		for sheet: String in ([SHEETS_HD, SHEETS] if large else [SHEETS]):
			var png := sheet % [_slug(character), candidate]
			if _pictures.has(png):
				return _pictures[png]
			if not ResourceLoader.exists(png):
				continue
			if sheet == SHEETS_HD:
				return _kept(png)
			_pictures[png] = _take(png)
			return _pictures[png]
	var path := FOLDER % [_slug(character), file]
	if stem == "joy" and not ResourceLoader.exists(path):
		return _picture(character, "cheer.webp", otherwise, large)
	return _kept(path if ResourceLoader.exists(path) else FOLDER % [_slug(character), otherwise])


static func _slug(character: int) -> String:
	return PEOPLE[character if is_valid(character) else 0]["slug"]
