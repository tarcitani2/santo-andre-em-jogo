class_name Bid
extends CardBox
## One offer on the contract: whose it is and everything it puts on the table, in full. A key to
## close with that person goes in the `body`.


static func create_for(offer: Dictionary, data: MatchData) -> Bid:
	var bid := Bid.new()
	bid.dress(9.0, Color.WHITE.lerp(Kit.CREAM, 0.4))
	var buyer: int = offer["buyer"]
	bid.head("Você oferece" if buyer == data.me else "%s oferece" % data.player_name(buyer), data.player_color(buyer), "", data.character(buyer))
	var gives := data.describe_side(offer["terms"]["gives"], offer.get("shown", {}))
	if gives.is_empty():
		gives.append("Nada")
	for index: int in gives.size():
		var is_money := index == 0 and int(offer["terms"]["gives"].get("cash", 0)) > 0
		var line := bid.write(gives[index] if index == 0 else "+ " + gives[index], &"Money" if is_money else &"Strong")
		if is_money:
			line.autowrap_mode = TextServer.AUTOWRAP_OFF
			line.add_theme_font_size_override(&"font_size", 25)
	var extra: Dictionary = (offer["terms"]["receives"] as Dictionary).duplicate()
	extra["properties"] = []
	var wants := data.describe_side(extra, offer.get("shown", {}))
	if not wants.is_empty():
		bid.write("e quer de volta: " + ", ".join(wants), &"Small")
	return bid
