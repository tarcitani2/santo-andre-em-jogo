class_name Appearance
extends RefCounted
## What a character is made of. Every field is an option number, as the protocol sends it.
## The same numbers draw the bust, the portrait and the figure that walks on the street.

enum Hair { BALD, SHORT, QUIFF, AFRO, CURLY, LONG, BUN, BRAIDS, MOHAWK, FRINGE }
enum Beard { NONE, MOUSTACHE, GOATEE, FULL, SIDEBURNS }
enum Outfit { JACKET, SUIT, TEAM, OVERALLS, TANK, HOODIE }
enum Shoes { SNEAKERS, SOCIAL, BOOTS, SANDALS }
enum Extra { NONE, GLASSES, SHADES, CAP, STRAW_HAT, HELMET, HOOPS, HEADPHONES, BERET }
## How the person takes things. It changes faces, gestures and lines, never the rules.
enum Temper { HOT, DRAMATIC, CYNIC, DREAMY }

const PARTS: Array[String] = ["skin", "face", "hair", "hair_color", "beard", "outfit", "shoes", "accessory", "temper"]
const TITLES: Dictionary[String, String] = {
	"skin": "Pele", "face": "Rosto", "hair": "Cabelo", "hair_color": "Cor do cabelo", "beard": "Barba",
	"outfit": "Roupa", "shoes": "Calçado", "accessory": "Acessório", "temper": "Temperamento",
}
const OPTIONS: Dictionary[String, Array] = {
	"skin": ["Retinta", "Ébano", "Canela", "Bronze", "Morena", "Oliva", "Clara", "Rosada"],
	"face": ["Redondo", "Comprido", "Quadrado", "Queixo fino", "Bochechudo"],
	"hair": ["Careca", "Curtinho", "Topete", "Black power", "Cacheado", "Longo", "Coque", "Tranças", "Moicano", "Franja"],
	"hair_color": ["Preto", "Castanho", "Ruivo", "Loiro", "Grisalho", "Branco", "Azul", "Cereja"],
	"beard": ["Sem barba", "Bigode", "Cavanhaque", "Barba cheia", "Costeletas"],
	"outfit": ["Jaqueta", "Terno", "Camisa de time", "Macacão", "Regata", "Moletom"],
	"shoes": ["Tênis", "Social", "Bota", "Chinelo"],
	"accessory": ["Nada", "Óculos", "Óculos escuros", "Boné", "Chapéu de palha", "Capacete", "Argolas", "Fone", "Boina"],
	"temper": ["Explosivo", "Dramático", "Debochado", "Avoado"],
}
const TEMPER_NOTES: Array[String] = [
	"Vermelho em dois segundos. Bate na mesa e some a testa.",
	"Chora por aluguel de rua barata. Comemora como final de campeonato.",
	"Sorri quando perde. Aplaude quando você erra.",
	"Só percebe o prejuízo na esquina seguinte.",
]
const SKINS: Array[Color] = [
	Color("4a2c20"), Color("6b3f2a"), Color("8f5a3a"), Color("ad7348"), Color("c98c5c"), Color("dba878"), Color("f0c39a"), Color("f7d0b8"),
]
const HAIR_COLORS: Array[Color] = [
	Color("1d1a26"), Color("4f3022"), Color("b4482a"), Color("e3b34a"), Color("8a8d99"), Color("f1ede4"), Color("3f7fd6"), Color("b5264e"),
]

var values: Dictionary[String, int] = {}


static func from(source: Dictionary) -> Appearance:
	var result := Appearance.new()
	for part: String in PARTS:
		result.values[part] = clampi(int(source.get(part, 0)), 0, OPTIONS[part].size() - 1)
	return result


static func shuffled() -> Appearance:
	var result := Appearance.new()
	for part: String in PARTS:
		result.values[part] = randi() % OPTIONS[part].size()
	return result


func to_dictionary() -> Dictionary:
	return values.duplicate()


func duplicate_look() -> Appearance:
	return Appearance.from(values)


func step(part: String, by: int) -> void:
	values[part] = posmod(values[part] + by, OPTIONS[part].size())


func label(part: String) -> String:
	return OPTIONS[part][values[part]]


func equals(other: Appearance) -> bool:
	return other != null and values == other.values


func skin() -> Color:
	return SKINS[values["skin"]]


func hair_color() -> Color:
	return HAIR_COLORS[values["hair_color"]]


func hair() -> Hair:
	return values["hair"] as Hair


func beard() -> Beard:
	return values["beard"] as Beard


func outfit() -> Outfit:
	return values["outfit"] as Outfit


func shoes() -> Shoes:
	return values["shoes"] as Shoes


func extra() -> Extra:
	return values["accessory"] as Extra


func temper() -> Temper:
	return values["temper"] as Temper
