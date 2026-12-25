class_name PlaceCard
extends VBoxContainer
## The picture of a street or company with its plate hanging over the lower edge.

## Everything but the plate.
var picture: Emblem


static func create(property: int, data: MatchData) -> PlaceCard:
	var card := PlaceCard.new()
	var space := data.deed(property)
	card.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_theme_constant_override(&"separation", -18)
	var emblem := Emblem.create(space["sector"] if data.is_company(property) else space["neighborhood"], data.property_color(property), 122.0)
	emblem.lift = 8.0
	card.picture = emblem
	card.add_child(emblem)
	var margin := MarginContainer.new()
	margin.mouse_filter = MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override(&"margin_left", 10)
	margin.add_theme_constant_override(&"margin_right", 6)
	margin.add_child(StreetPlate.create(property, data, 84.0))
	card.add_child(margin)
	return card
