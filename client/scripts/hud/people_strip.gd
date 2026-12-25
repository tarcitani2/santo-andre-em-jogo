class_name PeopleStrip
extends VBoxContainer
## Everybody else at the table, under my own card and in the order in which they play after me.

signal person_pressed(player: int)


func _init() -> void:
	add_theme_constant_override("separation", 12)
	mouse_filter = MOUSE_FILTER_IGNORE


func start(data: MatchData) -> void:
	for card: Node in get_children():
		remove_child(card)
		card.queue_free()
	var ids: Array[int] = []
	for player: Dictionary in data.view["players"]:
		ids.append(int(player["id"]))
	var mine := ids.find(data.me)
	for step: int in range(1, ids.size()):
		var id := ids[(mine + step) % ids.size()]
		var card := SeatCard.new()
		add_child(card)
		card.setup(data, id)
		card.pressed.connect(person_pressed.emit.bind(id))
	refresh(data)


## Somebody makes a face and may say something, inside its own card.
func feel(player: int, pose: StringName, line: String, seconds: float) -> void:
	for card: SeatCard in get_children():
		if card.is_of(player):
			card.feel(pose, line, seconds)


func refresh(data: MatchData) -> void:
	for card: SeatCard in get_children():
		card.refresh(data)
