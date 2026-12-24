class_name NegotiationPanel
extends VBoxContainer
## Public disputes. Every player sees the same offers; buttons depend on whose decision it is.

signal accept_pressed(negotiation: Dictionary)
signal close_pressed(negotiation: Dictionary)
signal counter_pressed(negotiation: Dictionary)
signal intervene_pressed(negotiation: Dictionary)
signal choose_pressed(negotiation: Dictionary, offer: Dictionary)
signal keep_pressed(negotiation: Dictionary)

var _deadline_ms: int = 0
var _paused_at_ms: int = 0
var _countdown: Label


func _process(_delta: float) -> void:
	if _countdown == null:
		return
	if _paused_at_ms > 0:
		_countdown.text = "Relógio parado"
		return
	var left := maxi(0, _deadline_ms - Time.get_ticks_msec())
	_countdown.text = "Alguém paga mais? %.1f s" % (left / 1000.0)


func show_view(data: MatchData) -> void:
	_countdown = null
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	for negotiation: Dictionary in data.negotiations():
		_add_card(negotiation, data)


## The server stops its clock during a pause, so the local countdown must stop too.
func set_paused(paused: bool) -> void:
	if paused and _paused_at_ms == 0:
		_paused_at_ms = Time.get_ticks_msec()
	elif not paused and _paused_at_ms > 0:
		_deadline_ms += Time.get_ticks_msec() - _paused_at_ms
		_paused_at_ms = 0


func _add_card(negotiation: Dictionary, data: MatchData) -> void:
	var card := PanelContainer.new()
	add_child(card)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	card.add_child(rows)
	var subject := data.property_names(negotiation["subject"])
	_add_label(rows, "%s, de %s" % [subject, data.player_name(negotiation["owner"])], &"Heading")

	var stage: Dictionary = negotiation["stage"]
	var i_am_owner: bool = negotiation["owner"] == data.me
	var opening: Dictionary = negotiation["offers"][0]
	match String(stage["stage"]):
		"open":
			_add_label(rows, "Esperando %s responder" % data.player_name(stage["awaiting"]), &"Muted")
		"window":
			_deadline_ms = Time.get_ticks_msec() + int(stage["remaining_ms"])
			if _paused_at_ms > 0:
				_paused_at_ms = Time.get_ticks_msec()
			_countdown = _add_label(rows, "", &"")
		"deciding":
			_add_label(rows, "%s escolhe a oferta" % data.player_name(negotiation["owner"]), &"Muted")

	for offer: Dictionary in negotiation["offers"]:
		_add_offer(rows, negotiation, offer, data)

	var buttons := HFlowContainer.new()
	rows.add_child(buttons)
	if data.is_bankrupt(data.me):
		return
	match String(stage["stage"]):
		"open":
			if stage["awaiting"] == data.me:
				_add_button(buttons, "Aceitar", accept_pressed.emit.bind(negotiation), &"ActionButton")
				_add_button(buttons, "Contrapor", counter_pressed.emit.bind(negotiation))
			if i_am_owner:
				_add_button(buttons, "Recusar", close_pressed.emit.bind(negotiation))
			elif opening["buyer"] == data.me:
				_add_button(buttons, "Retirar", close_pressed.emit.bind(negotiation))
		"window":
			if not i_am_owner:
				_add_button(buttons, "Espera, eu pago mais!", intervene_pressed.emit.bind(negotiation), &"ActionButton")
		"deciding":
			if i_am_owner:
				_add_button(buttons, "Não vender", keep_pressed.emit.bind(negotiation))


func _add_offer(rows: VBoxContainer, negotiation: Dictionary, offer: Dictionary, data: MatchData) -> void:
	var ticket := PanelContainer.new()
	ticket.theme_type_variation = &"Ticket"
	rows.add_child(ticket)
	var line := VBoxContainer.new()
	line.add_theme_constant_override("separation", 2)
	ticket.add_child(line)
	_add_label(line, "%s entrega" % data.player_name(offer["buyer"]), &"Muted")
	_add_label(line, data.describe_side(offer["terms"]["gives"]), &"")
	if offer["terms"]["receives"]["cash"] > 0:
		var change := GameClient.format_money(offer["terms"]["receives"]["cash"])
		_add_label(line, "e recebe %s de volta" % change, &"Muted")
	if negotiation["stage"]["stage"] == "deciding" and negotiation["owner"] == data.me:
		_add_button(line, "Fechar com %s" % data.player_name(offer["buyer"]), choose_pressed.emit.bind(negotiation, offer), &"ActionButton")


func _add_label(parent: Node, text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _add_button(parent: Node, text: String, action: Callable, variation: StringName = &"") -> void:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = variation
	button.pressed.connect(action)
	parent.add_child(button)
