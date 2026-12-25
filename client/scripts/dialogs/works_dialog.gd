class_name WorksDialog
extends RefCounted
## What to raise on a street: one sheet for each kind, with the exact numbers of the server.

const SIDE := Vector2(1060, 600)
const NARROW := Vector2(560, 600)
const MOST := 3
const NOTES: Dictionary[String, String] = {
	"residential": "Seguro. Quase não sente os eventos.",
	"commercial": "Rende bem. Sente apagão, enchente e greve.",
	"industrial": "Rende bem e desvaloriza os vizinhos.",
	"entertainment": "Rende muito. Sofre com chuva e apagão.",
}
const ICONS: Dictionary[String, String] = {"residential": "home", "commercial": "mall", "industrial": "factory", "entertainment": "party"}
const COLORS: Dictionary[String, Color] = {"residential": Palette.SIGNED, "commercial": Palette.CLOCK, "industrial": Palette.TRANSIT, "entertainment": Color("c79bff")}


static func open(on: Node, data: MatchData, orders: Orders, property: int) -> void:
	var options: Array = data.title(property).get("build_options", [])
	var modal := Modal.open(on, "Obra", &"works", SIDE if options.size() > 1 else NARROW, true)
	var plate := StreetPlate.create(property, data, 74.0)
	modal.body.add_child(plate)
	CardBox.words(modal.body, "Escolha o que levantar. O tipo vale até demolir." if options.size() > 1 else "Mais um nível do que já existe aqui.", &"Strong")
	var line := modal.columns(14)
	for option: Dictionary in options:
		line.add_child(_sheet(modal, data, orders, property, option))


static func _sheet(modal: Modal, data: MatchData, orders: Orders, property: int, option: Dictionary) -> CardBox:
	var kind: String = option["kind"]
	var card := CardBox.create(11.0)
	card.body.add_child(Emblem.create(ICONS[kind], COLORS[kind], 108.0))
	card.write(Desk.KIND_NAMES[kind], &"Heading")
	var level := HBoxContainer.new()
	level.add_theme_constant_override(&"separation", 8)
	level.add_child(LevelDots.create(int(option["level"]), MOST))
	CardBox.words(level, "Nível %d de %d" % [int(option["level"]), MOST], &"Small")
	card.body.add_child(level)
	card.write(NOTES[kind], &"Small").size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.write("Aluguel vai a", &"Small")
	var rent := card.write(GameClient.format_money(option["rent"]), &"Strong")
	rent.autowrap_mode = TextServer.AUTOWRAP_OFF
	card.body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var is_short := data.my_cash() < int(option["cost"])
	var key := SolidKey.create(GameClient.format_money(option["cost"]).trim_suffix(",00"), "bank", modal.then(orders.build.bind(property, kind)))
	key.custom_minimum_size.y = 54.0
	key.disabled = is_short
	key.tooltip_text = "Seu dinheiro não cobre esta obra." if is_short else "Pagar e construir"
	card.write("Falta dinheiro" if is_short else "Pagar", &"Small")
	card.body.add_child(key)
	return card
