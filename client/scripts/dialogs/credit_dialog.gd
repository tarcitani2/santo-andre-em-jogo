class_name CreditDialog
extends RefCounted
## How the bank decides: my name, what holds the loan up and what each name is worth. Every
## number comes from the server.

const SIDE := Vector2(1060, 624)
const TIERS: Dictionary[String, String] = {"bad": "Sujo", "regular": "Regular", "good": "Bom", "great": "Ótimo"}


static func open(on: Node, data: MatchData) -> void:
	var credit: Dictionary = data.view.get("my_credit", {})
	if credit.is_empty():
		return
	var modal := Modal.open(on, "Nome na praça", &"bank", SIDE, true)
	var line := modal.columns()
	var mine := CardBox.create()
	line.add_child(mine)
	mine.head("%s: %d de 100" % [title(credit), int(credit["name"])], _color(credit["tier"]), "medal")
	var gauge := Gauge.new()
	gauge.editable = false
	gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gauge.focus_mode = Control.FOCUS_NONE
	gauge.step = 0.0
	gauge.value = int(credit["name"]) / 100.0
	mine.body.add_child(gauge)
	mine.body.add_child(FactRow.create("O banco daria por suas ruas livres", GameClient.format_money(credit["power"])))
	mine.body.add_child(FactRow.create("Dívida máxima que ele aceita", GameClient.format_money(credit["ceiling"])))
	mine.body.add_child(FactRow.create("Você já deve, com os amigos", GameClient.format_money(credit["owed"])))
	mine.body.add_child(FactRow.create("Empréstimos do banco abertos", "%d de %d" % [int(credit["open_loans"]), int(credit["most_loans"])]))
	mine.body.add_child(NoteBox.create("Pode pegar agora", GameClient.format_money(credit["limit"]), "bank"))
	if credit.get("refusal") != null:
		mine.write(refusal(credit), &"Strong")
	var rules: Dictionary = data.credit_rules["name"]
	var how := CardBox.create()
	line.add_child(how)
	how.head("Como o banco pensa", Palette.CLOCK, "doc")
	how.body.add_child(FactRow.create("Parcela do banco paga na hora", "+%d" % int(rules["on_time"])))
	how.body.add_child(FactRow.create("Parcela atrasada, até de amigo", "−%d" % int(rules["late"])))
	how.body.add_child(FactRow.create("Perder a garantia", "−%d" % int(rules["foreclosed"])))
	how.write("Só melhora o nome empréstimo do banco de %s ou mais. Adiantar parcela não conta." % GameClient.format_money(rules["counts_from"]), &"Small")
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override(&"h_separation", 12)
	grid.add_theme_constant_override(&"v_separation", 7)
	for word: String in ["Nome", "Das ruas", "Sem ruas", "Juros", "Espera"]:
		_cell(grid, word, &"Small")
	for tier: Dictionary in data.credit_rules["tiers"]:
		var style := &"Strong" if tier["code"] == credit["tier"] else &"Label"
		_cell(grid, "%s (%d+)" % [TIERS.get(tier["code"], ""), int(tier["from"])], style)
		_cell(grid, "%d%%" % (int(tier["power"]) / 100), style)
		_cell(grid, GameClient.short_money(tier["personal"]), style)
		_cell(grid, _points(int(tier["surcharge"])), style)
		_cell(grid, "%d rodadas" % int(tier["wait_rounds"]), style)
	how.body.add_child(grid)
	how.write("“Das ruas” é quanto ele empresta sobre o que pagaria por elas. “Sem ruas” é só pela confiança.", &"Small")
	modal.keys([["Entendi", "check", modal.close]])


static func title(credit: Dictionary) -> String:
	return TIERS.get(credit.get("tier", ""), "Regular")


## Why there is nothing to take now.
static func refusal(credit: Dictionary) -> String:
	match credit.get("refusal"):
		"too_many_loans":
			return "Pague o que já deve ao banco antes de pedir mais."
		"credit_too_soon":
			return "O banco só ouve você de novo na rodada %d." % int(credit["next_round"])
	return "Sem ruas livres que segurem a dívida, o banco não empresta."


static func _points(bps: int) -> String:
	if bps == 0:
		return "normais"
	return ("%s%.1f%%" % ["+" if bps > 0 else "−", absi(bps) / 100.0]).replace(".", ",").replace(",0%", "%")


static func _color(tier: String) -> Color:
	return {"bad": Palette.STRIKE, "good": Palette.SIGNED, "great": Palette.SIGNED}.get(tier, Palette.CLOCK)


static func _cell(on: Control, text: String, style: StringName) -> void:
	var label := CardBox.words(on, text, style)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
