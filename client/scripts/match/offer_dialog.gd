class_name OfferDialog
extends CenterContainer
## Builds the terms of a new offer, a counteroffer or an intervention.

## `context` is the negotiation being answered, or empty for a new offer.
signal submitted(context: Dictionary, wanted: Array[int], cash: int, offered: Array[int])

const CENTS_PER_THOUSAND := 100_000

var _data: MatchData
var _context: Dictionary = {}
var _wanted: Array[int] = []

@onready var title_label: Label = %DialogTitle
@onready var target: OptionButton = %Target
@onready var cash_input: SpinBox = %CashInput
@onready var offered_label: Label = %OfferedLabel
@onready var offered_list: VBoxContainer = %Offered
@onready var summary: Label = %Summary
@onready var submit_button: Button = %SubmitButton
@onready var cancel_button: Button = %CancelButton


func _ready() -> void:
	target.item_selected.connect(_on_target_selected)
	cash_input.value_changed.connect(_on_terms_changed.unbind(1))
	submit_button.pressed.connect(_submit)
	cancel_button.pressed.connect(hide)


## New offer: the player picks one property that belongs to somebody else.
func open_new(data: MatchData) -> void:
	_data = data
	_context = {}
	target.clear()
	for property: int in data.property_count():
		var holder := data.owner_of(property)
		if holder != MatchData.NOBODY and holder != data.me:
			target.add_item("%s, de %s" % [data.property_name(property), data.player_name(holder)], property)
	if target.item_count == 0:
		return
	target.show()
	_wanted = [target.get_item_id(0)]
	_open("Proposta pública", "Publicar proposta", data.me, {})


## Answer about a dispute that already exists: the property is fixed.
func open_answer(data: MatchData, negotiation: Dictionary, is_counter: bool) -> void:
	_data = data
	_context = negotiation
	target.hide()
	_wanted.assign(negotiation["subject"])
	var opening: Dictionary = negotiation["offers"][0]
	var giver: int = opening["buyer"] if is_counter else data.me
	if is_counter:
		_open("Contraproposta", "Enviar contraproposta", giver, opening["terms"]["gives"])
	else:
		_open("Espera, eu pago mais!", "Entrar na disputa", giver, opening["terms"]["gives"])


func _open(heading: String, action: String, giver: int, current: Dictionary) -> void:
	title_label.text = heading
	submit_button.text = action
	var cash: int = current.get("cash", _data.quote(_wanted[0]))
	cash_input.set_value_no_signal(cash / CENTS_PER_THOUSAND)
	for child: Node in offered_list.get_children():
		offered_list.remove_child(child)
		child.queue_free()
	var owned := _data.properties_of(giver)
	offered_label.visible = not owned.is_empty()
	offered_label.text = "Ruas que %s entrega junto" % ("você" if giver == _data.me else _data.player_name(giver))
	for property: int in owned:
		var box := CheckBox.new()
		box.text = _data.property_name(property)
		box.set_meta(&"property", property)
		box.button_pressed = giver != _data.me and property in current.get("properties", [])
		box.toggled.connect(_on_terms_changed.unbind(1))
		offered_list.add_child(box)
	_on_terms_changed()
	show()
	cash_input.get_line_edit().grab_focus()


func _cash() -> int:
	return int(cash_input.value) * CENTS_PER_THOUSAND


func _offered() -> Array[int]:
	var result: Array[int] = []
	for box: CheckBox in offered_list.get_children():
		if box.button_pressed:
			result.append(box.get_meta(&"property"))
	return result


func _on_target_selected(index: int) -> void:
	_wanted = [target.get_item_id(index)]
	_on_terms_changed()


func _on_terms_changed() -> void:
	var gives := _data.describe_side({"cash": _cash(), "properties": _offered()})
	summary.text = "Troca: %s por %s." % [gives, _data.property_names(_wanted)]


func _submit() -> void:
	hide()
	submitted.emit(_context, _wanted, _cash(), _offered())
