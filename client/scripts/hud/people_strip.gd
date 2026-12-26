class_name PeopleStrip
extends VBoxContainer
## Everybody else at the table, under my own card and in the order in which they play after me.

signal person_pressed(player: int)


## Between the cards, and what is left of it when the table is full.
const GAP := 12
const TIGHT := 5
const CROWD := 6


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func start(data: MatchData) -> void:
	for card: Node in get_children():
		remove_child(card)
		card.queue_free()
	var ids: Array[int] = []
	for player: Dictionary in data.view["players"]:
		ids.append(int(player["id"]))
	var is_full := ids.size() > CROWD
	add_theme_constant_override("separation", TIGHT if is_full else GAP)
	var mine := ids.find(data.me)
	for step: int in range(1, ids.size()):
		var id := ids[(mine + step) % ids.size()]
		var card := SeatCard.new()
		card.is_small = is_full
		add_child(card)
		card.setup(data, id)
		card.pressed.connect(person_pressed.emit.bind(id))
	refresh(data)


## Somebody makes a face and may say something, inside its own card.
func feel(player: int, pose: StringName, line: String, seconds: float, data: MatchData = null, to := MatchData.NOBODY) -> void:
	for card: SeatCard in get_children():
		if card.is_of(player):
			card.feel(pose, line, seconds, data, to)


func refresh(data: MatchData) -> void:
	for card: SeatCard in get_children():
		card.refresh(data)
