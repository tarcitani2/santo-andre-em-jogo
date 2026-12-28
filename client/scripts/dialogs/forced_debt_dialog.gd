class_name ForcedDebtDialog
extends RefCounted
## Mandatory modal shown when the table voted to skip a debtor's turn and the debtor can still
## cover the debt by selling properties to the bank. Cannot be closed with Esc or X.

const SIDE := Vector2(720, 650)
const LIST_TALL := 220.0
const TOTAL_MS := 60_000

var _modal: Modal
var _clock: Countdown
var _bankrupt_key: SolidKey
var _pay_key: SolidKey
var _can_pay := false
var _paused := false


static func open(on: Node, data: MatchData, orders: Orders, paused: bool) -> ForcedDebtDialog:
	var dialog := ForcedDebtDialog.new()
	dialog._build(on, data, orders, paused)
	return dialog


func _build(on: Node, data: MatchData, orders: Orders, paused: bool) -> void:
	_paused = paused
	var debt := data.debt()
	var amount := int(debt["amount"])
	var creditor := data.debt_creditor()
	var cash := data.my_cash()
	var missing := maxi(amount - cash, 0)

	_modal = Modal.open(on, "Dívida cobrada", &"strike", SIDE, true, false)

	var clock_wrap := CenterContainer.new()
	_clock = Countdown.new()
	_clock.start(data.debt_deadline_ms(), TOTAL_MS, paused, "Tempo para resolver")
	clock_wrap.add_child(_clock)
	_modal.body.add_child(clock_wrap)

	CardBox.words(
		_modal.body,
		"A mesa votou para não deixar você passar a vez devendo %s para %s. Venda propriedades ao banco para pagar agora ou declare falência direta. Se o tempo acabar, você fale automaticamente." % [
			GameClient.format_money(amount),
			data.name_of(creditor if creditor != MatchData.NOBODY else null),
		],
		&"Strong"
	).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var info := CardBox.create()
	info.body.add_child(FactRow.create("Na carteira", GameClient.format_money(cash)))
	info.body.add_child(FactRow.create("Falta", GameClient.format_money(missing)))
	_modal.body.add_child(info)

	var sellable: Array[int] = []
	for property: int in data.properties_of(data.me):
		if data.bank_proceeds(property) != MatchData.NO_PRICE:
			sellable.append(property)
	sellable.sort_custom(func(a: int, b: int) -> bool:
		return data.bank_proceeds(a) > data.bank_proceeds(b))

	var rows: Dictionary[int, TickRow] = {}
	var card := CardBox.create()
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = minf(LIST_TALL, maxf(1.0, sellable.size()) * TickRow.TALL)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override(&"separation", 0)
	scroll.add_child(list)
	card.body.add_child(scroll)
	_modal.body.add_child(card)

	var summary := _modal.sentence()
	var marked := func() -> Array:
		return rows.keys().filter(func(property: int) -> bool: return rows[property].button_pressed)

	var keys := _modal.keys([
		["Declarar falência", "strike", func() -> void:
			_disable_keys()
			orders.go_bankrupt(), SolidKey.Tone.RED],
		["Vender e pagar", "bank", func() -> void:
			var sold: Array = marked.call()
			_disable_keys()
			for property: int in sold:
				orders.sell_to_bank(property)
			orders.pay(), SolidKey.Tone.GOLD],
	])
	_bankrupt_key = keys[0]
	_pay_key = keys[1]

	var refresh_summary := func() -> void:
		var sold: Array = marked.call()
		var proceeds: int = sold.reduce(func(so_far: int, property: int) -> int: return so_far + data.bank_proceeds(property), 0)
		var after := cash + proceeds
		var still_short := maxi(amount - after, 0)
		var has_partner := sold.any(func(property: int) -> bool:
			return data.bank_proceeds(property) < data.bank_price(property))
		_can_pay = still_short == 0
		_sync_keys()
		if _can_pay:
			summary.text = "A venda soma %s e quita a dívida.%s" % [
				GameClient.format_money(proceeds),
				" Seus sócios levam a parte deles." if has_partner else "",
			]
		else:
			summary.text = "Venda selecionada: %s. Ainda falta %s para pagar." % [
				GameClient.format_money(proceeds),
				GameClient.format_money(still_short),
			]

	for property: int in sellable:
		var row := TickRow.create(
			data.property_short(property),
			GameClient.format_money(data.bank_proceeds(property)),
			data.property_color(property)
		)
		row.toggled.connect(refresh_summary.unbind(1))
		rows[property] = row
		list.add_child(row)

	refresh_summary.call()


func is_open() -> bool:
	return is_instance_valid(_modal) and not _modal.is_queued_for_deletion()


func hold(paused: bool) -> void:
	_paused = paused
	if is_instance_valid(_clock):
		_clock.hold(paused)
	_sync_keys()


func release() -> void:
	_sync_keys()


func close() -> void:
	if is_open():
		_modal.close()


func _disable_keys() -> void:
	if is_instance_valid(_bankrupt_key):
		_bankrupt_key.disabled = true
	if is_instance_valid(_pay_key):
		_pay_key.disabled = true


func _sync_keys() -> void:
	if is_instance_valid(_bankrupt_key):
		_bankrupt_key.disabled = _paused
	if is_instance_valid(_pay_key):
		_pay_key.disabled = _paused or not _can_pay
