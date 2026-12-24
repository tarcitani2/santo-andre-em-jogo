class_name NegotiationPanel
extends VBoxContainer
## Public disputes. Every player sees the same posters; buttons depend on whose decision it is.

signal accept_pressed(negotiation: Dictionary)
signal close_pressed(negotiation: Dictionary)
signal counter_pressed(negotiation: Dictionary)
signal intervene_pressed(negotiation: Dictionary)
signal choose_pressed(negotiation: Dictionary, offer: Dictionary)
signal keep_pressed(negotiation: Dictionary)
signal last_seconds(second: int)

var _paused := false
## Posters already on the wall, so that only new ones are slapped on it.
var _seen: Dictionary[String, bool] = {}
var _window_length: Dictionary[int, int] = {}


func clear() -> void:
	_seen.clear()
	_window_length.clear()


func show_view(data: MatchData) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	for negotiation: Dictionary in data.negotiations():
		_add_card(negotiation, data)


## The server stops its clock during a pause, so the local countdown must stop too.
func set_paused(paused: bool) -> void:
	_paused = paused
	for clock: Node in find_children("*", "Countdown", true, false):
		(clock as Countdown).hold(paused)


func _add_card(negotiation: Dictionary, data: MatchData) -> void:
	var card := PanelContainer.new()
	add_child(card)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	card.add_child(rows)
	var stage: Dictionary = negotiation["stage"]
	var kind: String = stage["stage"]
	var i_am_owner: bool = negotiation["owner"] == data.me
	var owner_name := data.player_name(negotiation["owner"])
	_add_heading(rows, negotiation, data)
	match kind:
		"open":
			var waiting: int = stage["awaiting"]
			_add_label(rows, "Sua resposta?" if waiting == data.me else "Esperando %s responder" % data.player_name(waiting), &"Muted")
		"window":
			_add_countdown(rows, negotiation["id"], stage["remaining_ms"])
		"deciding":
			_add_label(rows, "Tempo esgotado. Escolha uma oferta." if i_am_owner else "Tempo esgotado. %s escolhe." % owner_name, &"Strong")

	for offer: Dictionary in negotiation["offers"]:
		var key := "%d/%d/%d" % [negotiation["id"], offer["id"], offer["version"]]
		rows.add_child(Poster.create(offer, data, not _seen.has(key)))
		_seen[key] = true
		if kind == "deciding" and i_am_owner:
			_add_button(rows, "Fechar com %s" % data.player_name(offer["buyer"]), choose_pressed.emit.bind(negotiation, offer), &"ActionButton")

	if data.is_bankrupt(data.me):
		return
	match kind:
		"open":
			var buttons := HBoxContainer.new()
			rows.add_child(buttons)
			if stage["awaiting"] == data.me:
				_add_button(buttons, "Aceitar", accept_pressed.emit.bind(negotiation), &"ActionButton")
				_add_button(buttons, "Contrapor", counter_pressed.emit.bind(negotiation))
			if i_am_owner:
				_add_button(buttons, "Recusar", close_pressed.emit.bind(negotiation))
			elif negotiation["offers"][0]["buyer"] == data.me:
				_add_button(buttons, "Retirar", close_pressed.emit.bind(negotiation))
		"window":
			if not i_am_owner:
				_add_button(rows, "Espera, eu pago mais!", intervene_pressed.emit.bind(negotiation), &"ShoutButton")
		"deciding":
			if i_am_owner:
				_add_button(rows, "Não vender", keep_pressed.emit.bind(negotiation))


## What is on sale, as a street plate, and who owns it.
func _add_heading(rows: VBoxContainer, negotiation: Dictionary, data: MatchData) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	rows.add_child(line)
	var plate := PanelContainer.new()
	plate.theme_type_variation = &"Plate"
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(plate)
	_add_label(plate, data.property_names(negotiation["subject"]), &"Strong")
	var portrait := Portrait.create(data.member(negotiation["owner"]).get("avatar", MatchData.NOBODY), 42.0)
	portrait.tooltip_text = data.player_name(negotiation["owner"])
	line.add_child(portrait)


func _add_countdown(rows: VBoxContainer, id: int, remaining_ms: int) -> void:
	_window_length[id] = maxi(_window_length.get(id, 0), remaining_ms)
	var clock := Countdown.new()
	clock.start(remaining_ms, _window_length[id], _paused)
	clock.last_seconds.connect(last_seconds.emit)
	rows.add_child(clock)


func _add_label(parent: Node, text: String, variation: StringName) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)


func _add_button(parent: Node, text: String, action: Callable, variation: StringName = &"") -> void:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = variation
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	parent.add_child(button)
