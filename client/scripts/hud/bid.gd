class_name Bid
extends HBoxContainer
## One offer on the contract: face, name and everything it puts on the table, in full.


static func create(offer: Dictionary, data: MatchData) -> Bid:
	var bid := Bid.new()
	bid.add_theme_constant_override("separation", 11)
	bid.add_child(Portrait.create(data.person(offer["buyer"]), Vector2(44, 52)))
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = SIZE_EXPAND_FILL
	lines.add_theme_constant_override("separation", -2)
	bid.add_child(lines)
	bid._write(lines, "%s oferece" % data.you_or_name(offer["buyer"]) if int(offer["buyer"]) != data.me else "Você oferece", &"Small")
	var gives := data.describe_side(offer["terms"]["gives"], offer.get("shown", {}))
	if gives.is_empty():
		gives.append("Nada")
	for index: int in gives.size():
		var is_money := index == 0 and int(offer["terms"]["gives"].get("cash", 0)) > 0
		bid._write(lines, gives[index] if index == 0 else "+ " + gives[index], &"Money" if is_money else &"Strong")
	var extra: Dictionary = (offer["terms"]["receives"] as Dictionary).duplicate()
	extra["properties"] = []
	var wants := data.describe_side(extra, offer.get("shown", {}))
	if not wants.is_empty():
		bid._write(lines, "e quer de volta: " + ", ".join(wants), &"Small")
	return bid


func _write(lines: VBoxContainer, text: String, style: StringName) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = style
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if style == &"Money":
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.add_theme_font_size_override(&"font_size", 23)
	lines.add_child(label)
