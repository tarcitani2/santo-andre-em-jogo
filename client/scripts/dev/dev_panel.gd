class_name DevPanel
extends Window
## The panel of the developer mode. It is a window of its own, so it never covers the game that
## is being looked at.

const SIZE := Vector2i(470, 880)
const GAP := 8
const MARGIN := 14
## Of the largest room.
const SEATS := 8
const STRENGTHS: Array[String] = ["Como nos ajustes", "Limpo", "Leve", "Pesado"]
const PACES: Dictionary[String, float] = {"10%": 0.1, "25%": 0.25, "50%": 0.5, "100%": 1.0}
const DIALOGS: Dictionary[StringName, String] = {
	&"trade": "Negociar", &"sale": "Anunciar venda", &"counter": "Contraproposta", &"cover": "Eu cubro!", &"inbox": "Propostas", &"hand": "Cartas", &"target": "Em quem jogar",
	&"bank": "Banco", &"bank_sale": "Vender ao banco", &"pay_ahead": "Adiantar parcelas", &"debts": "Suas dívidas", &"credit": "Nome na praça", &"works": "Obras", &"permit": "Pedir licença", &"person": "Outra pessoa", &"person_me": "Eu mesmo", &"history": "Histórico",
	&"more": "Mais", &"mobile_invite": "Convite celular", &"settings": "Ajustes", &"bankruptcy": "Declarar falência",
}
const SCREENS: Dictionary[StringName, String] = {
	&"opening": "Abertura do jogo", &"curtain": "Passagem com o brasão", &"menu": "Menu", &"host": "Abrir sala", &"join": "Entrar na sala",
	&"cast": "Elenco", &"secret": "Segredo dos SZ Boys", &"settings": "Ajustes", &"news": "Novidades", &"credits": "Créditos", &"update": "Versão nova", &"ask_update": "Procurar atualização", &"lobby": "Sala de espera",
	&"guest": "Sala vista por convidado", &"offline": "Conexão caiu", &"starter": "Sorteio de quem começa", &"train": "Trem de Natal", &"train_back": "Trem indo embora", &"table": "Mesa",
}
const PARTIES: Dictionary[String, Variant] = {
	"Natal": "natal", "Ano Novo": "ano_novo", "Carnaval": "carnaval", "Páscoa": "pascoa", "Aniversário da cidade": "aniversario_da_cidade",
	"Tiradentes": "tiradentes", "Dia do Trabalho": "dia_do_trabalho", "Corpus Christi": "corpus_christi", "Festa Junina": "festa_junina",
	"Independência": "independencia", "Padroeira e crianças": "padroeira", "Finados": "finados", "República": "republica",
	"Consciência Negra": "consciencia_negra", "Sem enfeite": Season.NONE, "Pelo calendário": null,
}
const EFFECTS: Dictionary[StringName, String] = {
	&"dice": "Dados", &"step": "Passo do peão", &"cash": "Dinheiro", &"poster": "Cartaz", &"whistle": "Apito", &"tick": "Relógio", &"stamp": "Carimbo",
	&"refused": "Recusa", &"turn": "Minha vez", &"bankrupt": "Falência", &"victory": "Vitória", &"hit": "Impacto", &"card": "Carta", &"cell": "Cela", &"siren": "Sirene",
	&"gift": "Presente abre", &"gift_land": "Presente cai",
}
const ROLES: Dictionary[StringName, String] = {
	&"cursor": "Passar por cima", &"select": "Selecionar", &"choose": "Escolher", &"confirm": "Confirmar", &"back": "Voltar", &"denied": "Negado",
	&"open": "Abrir", &"character": "Personagem", &"ready": "Pronto", &"all_ready": "Todos prontos", &"room": "Sala", &"start": "Começar",
}
const KINDS: Array[String] = ["residential", "commercial", "industrial", "entertainment"]
const PHASES: Dictionary[String, String] = {
	"awaiting_roll": "vai lançar os dados", "awaiting_purchase": "decide a compra", "awaiting_payment": "tem uma dívida", "awaiting_discard": "precisa descartar",
	"awaiting_fare": "joga os dados da tarifa", "awaiting_end_turn": "pode encerrar o turno", "finished": "a partida acabou",
}

var tabs := TabContainer.new()

var _dev: DevMode
var _status := Label.new()
var _state := Label.new()
var _seats: Array[Button] = []
## The same people again, on each tab that needs somebody.
var _targets: Array[Button] = []
var _target := DevSituations.BIA
var _strength := -1
var _follow: Button
var _bots: Button
var _freeze: Button
var _paces: Dictionary[float, Button] = {}
var _street: OptionButton
var _space: OptionButton
var _dice: Array[SpinBox] = []
## Whether the choices already have the names of the board.
var _knows_board := false


static func create(dev: DevMode) -> DevPanel:
	var panel := DevPanel.new()
	panel._dev = dev
	return panel


func _init() -> void:
	title = "Modo desenvolvedor"
	visible = false
	force_native = true
	always_on_top = true
	theme = _make_theme()


func _ready() -> void:
	close_requested.connect(hide)
	window_input.connect(_dev.take_key)
	_dev.told.connect(_tell)
	_dev.changed.connect(_refresh)
	var ground := ColorRect.new()
	ground.color = Palette.SLATE.darkened(0.45)
	ground.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ground)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, MARGIN)
	add_child(margin)
	var body := _column(margin)
	_build_head(body)
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(tabs)
	_build_situations(_tab("Situações"))
	_build_pictures(_tab("Animações"))
	_build_screens(_tab("Telas"))
	_build_table(_tab("Mesa"))
	_build_sounds(_tab("Sons"))
	_refresh()


## Beside the game when it fits, on another monitor when there is one, or over its right edge.
func appear() -> void:
	var game := get_tree().root
	var monitor := game.current_screen
	var room := DisplayServer.screen_get_usable_rect(monitor)
	var grow := maxf(1.0, DisplayServer.screen_get_dpi(monitor) / 96.0)
	content_scale_factor = grow
	size = Vector2i((Vector2(SIZE) * grow).round()).min(room.size - Vector2i(0, 48))
	var beside := game.position.x + game.size.x + GAP
	if beside + size.x <= room.end.x:
		position = Vector2i(beside, maxi(game.position.y, room.position.y + 32))
	elif DisplayServer.get_screen_count() > 1:
		room = DisplayServer.screen_get_usable_rect((monitor + 1) % DisplayServer.get_screen_count())
		position = room.position + Vector2i(40, 40)
	else:
		position = Vector2i(room.end.x - size.x, room.position.y + 32)
	position.y = mini(position.y, room.end.y - size.y)
	show()


# --- Top ---

func _build_head(body: VBoxContainer) -> void:
	_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_state.theme_type_variation = &"Heading"
	body.add_child(_state)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 20.0
	body.add_child(_status)
	_text(body, "Jogar como")
	_seats = _people(body, func(player: int) -> void: _dev.become(player))
	var line := _grid(body, 2)
	_follow = _switch(line, "Virar quem está na vez", func(on: bool) -> void:
		_dev.follows_turn = on
		if on and _dev.has_match():
			_dev.become(_dev.data().turn()))
	_bots = _switch(line, "Os outros jogam sozinhos", _dev.let_bots_play)
	_text(body, "Velocidade das animações")
	line = _grid(body, PACES.size() + 2)
	for title_: String in PACES:
		var key := _switch(line, title_, func(_on: bool) -> void:
			_dev.pace = PACES[title_]
			_refresh())
		_paces[PACES[title_]] = key
	_freeze = _switch(line, "Parar", func(on: bool) -> void: _dev.is_frozen = on)
	_key(line, "Passo", _dev.step_picture).tooltip_text = "Anda um quadro e para de novo"
	_key(body, "Repetir a última ação (F2)", _dev.repeat, &"MainKey")


# --- Tabs ---

func _build_situations(body: VBoxContainer) -> void:
	var groups := DevSituations.all()
	for group: String in groups:
		_text(body, group, &"Heading")
		for item: DevSituations.Situation in groups[group]:
			var key := _key(body, "%s\n%s" % [item.title, item.note], func() -> void: _do(item.title, _dev.play_situation.bind(item)))
			key.alignment = HORIZONTAL_ALIGNMENT_LEFT


func _build_pictures(body: VBoxContainer) -> void:
	_text(body, "Personagem")
	_targets.append_array(_people(body, _aim))
	_text(body, "Força da fala")
	var strengths := _options(body, STRENGTHS)
	strengths.item_selected.connect(func(index: int) -> void: _strength = index - 1)
	_text(body, "Reações", &"Heading")
	var grid := _grid(body, 2)
	for occasion: StringName in DevMode.OCCASIONS:
		var word: String = DevMode.OCCASIONS[occasion][0]
		_key(grid, word, func() -> void: _do(word, func() -> void: _dev.show_occasion(occasion, _target, _strength)))
	_key(body, "Dois se provocam", func() -> void: _do("Rixa", func() -> void: _dev.table.banter.quarrel_now()))
	_key(body, "Mesa parada: próxima fase do tédio", func() -> void: _do("Tédio", func() -> void: _dev.table.banter.skip()))
	_text(body, "Dados", &"Heading")
	var line := _grid(body, 3)
	for pair: Array in [[3, 5], [6, 6], [1, 2]]:
		_key(line, "%d e %d" % pair, func() -> void: _do("Dados", _dev.show_dice.bind(pair[0], pair[1])))
	for family: Cards.Family in Cards.FAMILY_NAMES:
		_text(body, "Carta: %s" % Cards.FAMILY_NAMES[family], &"Heading")
		grid = _grid(body, 2)
		for code: String in Cards.codes():
			if Cards.face(code).family == family:
				_key(grid, Cards.title(code), func() -> void: _do(Cards.title(code), func() -> void: _dev.show_card(code, _target)))


func _build_screens(body: VBoxContainer) -> void:
	_text(body, "Janelas da partida", &"Heading")
	var grid := _grid(body, 2)
	for dialog: StringName in DIALOGS:
		_key(grid, DIALOGS[dialog], func() -> void: _do(DIALOGS[dialog], _dev.show_dialog.bind(dialog)))
	_text(body, "Telas", &"Heading")
	grid = _grid(body, 2)
	for which: StringName in SCREENS:
		_key(grid, SCREENS[which], func() -> void: _do(SCREENS[which], _dev.show_screen.bind(which)))
	_text(body, "Enfeites de feriado, no menu ou na mesa", &"Heading")
	grid = _grid(body, 2)
	for party: String in PARTIES:
		_key(grid, party, func() -> void: _do(party, _dev.show_season.bind(PARTIES[party])))
	_text(body, "Avisos", &"Heading")
	grid = _grid(body, 2)
	_key(grid, "Alguém caiu / voltou", func() -> void: _do("Pausa", func() -> void: _dev.show_pause(_target)))
	_key(grid, "Pedido recusado", func() -> void: _do("Recusa", _dev.table.show_refusal.bind(Messages.of("insufficient_funds"))))


func _build_table(body: VBoxContainer) -> void:
	_text(body, "Com quem")
	_targets.append_array(_people(body, _aim))
	var grid := _grid(body, 4)
	for sum: Array in [["R$ 0", 0], ["R$ 100 mil", 100], ["R$ 1 mi", 1000], ["R$ 10 mi", 10_000]]:
		_order(grid, sum[0], func() -> Array: return [DevSteps.cash(_target, sum[1])])
	grid = _grid(body, 3)
	_order(grid, "Passar a vez", func() -> Array: return [DevSteps.turn(_target)])
	_order(grid, "Prender", func() -> Array: return [DevSteps.jail(_target)])
	_order(grid, "Soltar", func() -> Array: return [DevSteps.jail(_target, false)])

	_text(body, "Rua", &"Heading")
	_street = _options(body, [])
	grid = _grid(body, 2)
	_order(grid, "Dar para a pessoa", func() -> Array: return [DevSteps.owner(_street.selected, _target)])
	_order(grid, "Devolver ao banco", func() -> Array: return [DevSteps.owner(_street.selected, MatchData.NOBODY)])
	var kinds: Array[String] = []
	kinds.assign(KINDS.map(func(kind: String) -> String: return "Obra: %s" % Desk.KIND_NAMES[kind].to_lower()))
	var kind := _options(body, kinds)
	grid = _grid(body, 4)
	for level: int in 4:
		_order(grid, "Sem obra" if level == 0 else "Nível %d" % level, func() -> Array: return [DevSteps.works(_street.selected, level, KINDS[kind.selected])])

	_text(body, "Dados e tabuleiro", &"Heading")
	grid = _grid(body, 4)
	for start: int in [3, 4]:
		var die := SpinBox.new()
		die.min_value = 1
		die.max_value = 6
		die.value = start
		_dice.append(die)
		grid.add_child(die)
	_order(grid, "Preparar", func() -> Array: return [_loaded_dice()])
	_order(grid, "Lançar", func() -> Array: return [_loaded_dice(), DevSteps.play(_dev.data().turn(), "roll_dice")])
	_space = _options(body, [])
	grid = _grid(body, 2)
	_order(grid, "Quem está na vez cai aqui", func() -> Array: return [DevSteps.land(_space.selected)])
	_order(grid, "Só pôr a pessoa aqui", func() -> Array: return [DevSteps.place(_target, _space.selected)])

	_text(body, "Cartas", &"Heading")
	var cards := _codes(body, func(family: Cards.Family) -> bool: return family not in [Cards.Family.CITY, Cards.Family.GIFT])
	grid = _grid(body, 3)
	_order(grid, "Dar", func() -> Array: return [DevSteps.card(_target, cards.get_selected_metadata())])
	_order(grid, "Tirar agora", func() -> Array: return [DevSteps.draw(cards.get_selected_metadata())])
	_order(grid, "Usar na rua", func() -> Array: return [DevSteps.use_card(_target, cards.get_selected_metadata(), _street.selected)])

	_text(body, "Cidade e relógio", &"Heading")
	var events := _codes(body, func(family: Cards.Family) -> bool: return family == Cards.Family.CITY)
	_order(body, "Acontecer agora", func() -> Array: return [DevSteps.city_event(events.get_selected_metadata())])
	_text(body, "Quem está na vez abre um presente", &"Heading")
	grid = _grid(body, 3)
	for present: Array in [["Envelope", "cash"], ["Obra", "works"], ["Aluguéis", "rents"], ["Carta", "card"], ["Carvão", "coal"], ["Dourado", "golden"]]:
		_order(grid, present[0], func() -> Array: return [DevSteps.gift(present[1])])
	_text(body, "Relógio", &"Heading")
	grid = _grid(body, 3)
	for jump: Array in [["Adiantar 10 s", 10_000], ["5 min", 300_000], ["45 min", 2_700_000]]:
		_order(grid, jump[0], func() -> Array: return [DevSteps.skip(jump[1])])
	_order(body, "A pessoa vence a partida", func() -> Array: return DevSteps.victory(_target))


func _build_sounds(body: VBoxContainer) -> void:
	_text(body, "Da partida", &"Heading")
	var grid := _grid(body, 3)
	for effect: StringName in Sounds.EFFECTS:
		_key(grid, EFFECTS.get(effect, effect), func() -> void: _do(EFFECTS.get(effect, effect), Sounds.play.bind(effect)))
	_text(body, "Trilha", &"Heading")
	grid = _grid(body, 3)
	for song: Array in [
		["Menu", Music.MENU], ["Elenco", Music.CASTING], ["Sala", Music.LOBBY],
		["Partida", Music.MATCH], ["Crise", Music.CRISIS], ["Reta final", Music.ENDGAME],
		["Vitória", Music.VICTORY], ["Silêncio", &""],
	]:
		_key(grid, song[0], func() -> void: _do(song[0], Music.play.bind(song[1])))
	for mood: Array in [["Com disputa", true], ["Sem disputa", false]]:
		_key(grid, mood[0], func() -> void: _do(mood[0], Music.set_tense.bind(mood[1])))
	_text(body, "Dos menus", &"Heading")
	grid = _grid(body, 3)
	for role: StringName in MenuSounds.ROLES:
		_key(grid, ROLES.get(role, role), func() -> void: _do(ROLES.get(role, role), MenuSounds.play.bind(role)))


# --- What is happening ---

func _refresh() -> void:
	var has_match := _dev.has_match()
	var data := _dev.data()
	_state.text = "Nenhuma mesa aberta"
	if has_match:
		_state.text = "%s %s" % [data.player_name(data.turn()), PHASES[data.phase_kind()]]
		_learn_board(data)
	for group: Array[Button] in [_seats, _targets]:
		for index: int in group.size():
			var player := index % SEATS
			var key := group[index]
			key.visible = not has_match or player < data.members().size()
			key.icon = Cast.face(data.character(player) if has_match else player)
			key.tooltip_text = data.player_name(player) if has_match else Cast.title(player)
			key.set_pressed_no_signal(player == (data.me if group == _seats else _target))
			key.disabled = group == _seats and not has_match
	_follow.set_pressed_no_signal(_dev.follows_turn)
	_bots.set_pressed_no_signal(_dev.bots_play)
	_freeze.set_pressed_no_signal(_dev.is_frozen)
	for pace: float in _paces:
		_paces[pace].set_pressed_no_signal(is_equal_approx(pace, _dev.pace))


func _learn_board(data: MatchData) -> void:
	if _knows_board:
		return
	_knows_board = true
	for property: int in data.property_count():
		_street.add_item(data.property_short(property))
	for space: int in data.spaces().size():
		_space.add_item("%02d  %s" % [space + 1, data.space_name(space)])
	_street.select(0)
	_space.select(0)


func _aim(player: int) -> void:
	_target = player
	_refresh()


func _do(what: String, action: Callable) -> void:
	_tell(what, false)
	_dev.act(action)


func _tell(text: String, is_grave: bool) -> void:
	_status.text = text
	_status.add_theme_color_override(&"font_color", Palette.STRIKE.lightened(0.35) if is_grave else Palette.TRANSIT)


func _loaded_dice() -> Dictionary:
	return DevSteps.next_dice(int(_dice[0].value), int(_dice[1].value))


# --- Pieces ---

func _tab(title_: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title_
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var body := _column(scroll)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return body


func _column(on: Control) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", GAP)
	on.add_child(column)
	return column


func _grid(on: Control, columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override(&"h_separation", 6)
	grid.add_theme_constant_override(&"v_separation", 6)
	on.add_child(grid)
	return grid


func _text(on: Control, text: String, style := &"Label") -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = style
	on.add_child(label)


func _key(on: Control, text: String, action: Callable, style := &"") -> Button:
	var key := Button.new()
	key.text = text
	key.theme_type_variation = style
	key.focus_mode = Control.FOCUS_NONE
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key.clip_text = not text.contains("\n") and on is GridContainer
	MenuSounds.mark(key, MenuSounds.SILENT)
	key.pressed.connect(action)
	on.add_child(key)
	return key


## A key that changes the table on the server.
func _order(on: Control, text: String, steps: Callable) -> void:
	_key(on, text, func() -> void:
		if _dev.has_match():
			_do(text, func() -> void: _dev.run(steps.call()))
		else:
			_tell("Escolha antes uma situação, para ter uma mesa.", true))


func _switch(on: Control, text: String, action: Callable) -> Button:
	var key := _key(on, text, func() -> void: pass)
	key.toggle_mode = true
	key.toggled.connect(action)
	return key


func _people(on: Control, action: Callable) -> Array[Button]:
	var line := _grid(on, SEATS)
	var keys: Array[Button] = []
	for player: int in SEATS:
		var key := _switch(line, "", func(_on: bool) -> void:
			action.call(player)
			_refresh())
		key.expand_icon = true
		key.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		key.custom_minimum_size.y = 58.0
		keys.append(key)
	return keys


func _options(on: Control, items: Array[String]) -> OptionButton:
	var choice := OptionButton.new()
	choice.focus_mode = Control.FOCUS_NONE
	choice.clip_text = true
	MenuSounds.mark(choice, MenuSounds.SILENT)
	for item: String in items:
		choice.add_item(item)
	on.add_child(choice)
	return choice


func _codes(on: Control, wanted: Callable) -> OptionButton:
	var choice := _options(on, [])
	for code: String in Cards.codes():
		if wanted.call(Cards.face(code).family):
			choice.add_item("%s: %s" % [Cards.FAMILY_NAMES[Cards.face(code).family], Cards.title(code)])
			choice.set_item_metadata(choice.item_count - 1, code)
	return choice


## A plain tool, apart from the look of the game on purpose.
static func _make_theme() -> Theme:
	var made := Theme.new()
	made.default_font = Kit.TEXT
	made.default_font_size = 15
	var key := func(ground: Color) -> StyleBoxFlat:
		var box := StyleBoxFlat.new()
		box.bg_color = ground
		box.set_corner_radius_all(3)
		box.set_content_margin_all(7)
		return box
	var ground := Palette.SLATE.lightened(0.06)
	for type: StringName in [&"Button", &"OptionButton"]:
		made.set_stylebox(&"normal", type, key.call(ground))
		made.set_stylebox(&"hover", type, key.call(ground.lightened(0.12)))
		made.set_stylebox(&"pressed", type, key.call(Palette.CLOCK))
		made.set_stylebox(&"hover_pressed", type, key.call(Palette.CLOCK.lightened(0.15)))
		made.set_stylebox(&"disabled", type, key.call(ground.darkened(0.3)))
		made.set_color(&"font_color", type, Palette.PAPER)
		made.set_color(&"font_hover_color", type, Color.WHITE)
		made.set_color(&"font_pressed_color", type, Palette.INK)
		made.set_color(&"font_hover_pressed_color", type, Palette.INK)
		made.set_color(&"font_disabled_color", type, Palette.NEUTRAL)
	made.set_type_variation(&"MainKey", &"Button")
	made.set_stylebox(&"normal", &"MainKey", key.call(Palette.CLOCK))
	made.set_stylebox(&"hover", &"MainKey", key.call(Palette.CLOCK.lightened(0.2)))
	made.set_color(&"font_color", &"MainKey", Palette.INK)
	made.set_color(&"font_hover_color", &"MainKey", Palette.INK)
	made.set_color(&"font_color", &"Label", Palette.PAPER.darkened(0.12))
	made.set_type_variation(&"Heading", &"Label")
	made.set_font(&"font", &"Heading", Kit.STRONG)
	made.set_font_size(&"font_size", &"Heading", 17)
	made.set_color(&"font_color", &"Heading", Palette.CLOCK)
	var gap := StyleBoxEmpty.new()
	gap.content_margin_top = 10.0
	made.set_stylebox(&"panel", &"TabContainer", gap)
	made.set_stylebox(&"tab_selected", &"TabContainer", key.call(Palette.CLOCK))
	made.set_stylebox(&"tab_unselected", &"TabContainer", key.call(ground))
	made.set_stylebox(&"tab_hovered", &"TabContainer", key.call(ground.lightened(0.12)))
	made.set_color(&"font_selected_color", &"TabContainer", Palette.INK)
	made.set_color(&"font_unselected_color", &"TabContainer", Palette.PAPER)
	return made
