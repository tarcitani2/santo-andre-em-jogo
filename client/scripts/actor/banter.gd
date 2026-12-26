class_name Banter
extends Node
## Keeps the small faces alive. They react to what happens at the table, get bored when nobody
## plays, hurry whoever is thinking and tease each other. It only uses what everybody can see and
## never changes anything: the match does not know that it exists.
##
## What is said comes from the state of the table, so everybody reads the same thing at about the
## same time.

## Somebody makes a face for some seconds, and may say something: to one person, `to`, or to nobody.
signal felt(player: int, pose: StringName, line: String, seconds: float, to: int)

const BORED := &"bored"
const THINKING := &"wary"
const TEASING := &"smug"
const ANGRY := &"rage"
const LAUGH := &"laugh"
const SWEAT := &"sweat"
const CHEER := &"cheer"
const TALK_SECONDS := 3.6
const REPLY_AFTER := 2.4
## Seconds without a move until each stage. After the last one it goes on every REPEAT.
const STAGES: Array[float] = [8.0, 17.0, 27.0, 38.0]
const REPEAT := 13.0
## Somebody looks around once in a while, without a word.
const GLANCE_EVERY := 6.5
## One bad moment in this many gets a comment from somebody else.
const TEASE_ODDS := 2
## One turn in this many starts with two people settling an old score, so long after it began.
const QUARREL_ODDS := 2
const QUARREL_AFTER := 1.8
const TENSE: Array[StringName] = [&"in_debt", &"attacked", &"outbid", &"foreclosed"]

var _data: MatchData
var _is_paused := true
var _idle := 0.0
var _stage := 0
var _glance := 0.0
var _turns := 0
## Whose turn was the last one seen.
var _turn := MatchData.NOBODY
## What is still to be said: `[when, player, pose, line, to]`, with `when` in seconds of `_time`.
var _waiting: Array[Array] = []
var _time := 0.0


func start(data: MatchData) -> void:
	_data = data
	_turns = 0
	_turn = data.turn()
	wake()


## The table moved: nobody is bored any more.
func wake() -> void:
	_idle = 0.0
	_stage = 0
	_turns += 1
	_waiting.clear()


func refresh(data: MatchData, is_paused: bool) -> void:
	_data = data
	_is_paused = is_paused
	if data.turn() == _turn:
		return
	_turn = data.turn()
	if _turn != MatchData.NOBODY and _salt(17) % QUARREL_ODDS == 0:
		_quarrel(_salt(29), QUARREL_AFTER)


## Somebody was the subject of a scene. The small face keeps the feeling, and a rival may enjoy it.
func react(player: int, occasion: StringName) -> void:
	var pose: StringName = Acting.POSES[Acting.FEELINGS[occasion]]
	if occasion in TENSE:
		pose = SWEAT
	elif pose == &"joy":
		pose = CHEER
	_feel(player, pose, "", 4.5)
	var salt := _salt(occasion.hash())
	if (occasion in TENSE or occasion in [&"pays_rent", &"jailed", &"was_refused"]) and salt % TEASE_ODDS == 0:
		var rival := _other(player, salt / 7)
		if rival != MatchData.NOBODY:
			var is_personal := _has_feud(rival, player) and salt % 3 > 0
			_later(2.2, rival, LAUGH, _against(rival, player, salt) if is_personal else _line(&"mock", rival, salt), player if is_personal else MatchData.NOBODY)


## Goes straight to the next stage of boredom, for whoever is testing.
func skip() -> void:
	_idle = _limit(_stage)


## Two people quarrel right away, for whoever is testing.
func quarrel_now() -> void:
	_quarrel(_salt(int(_time * 10.0)))


## A whole quarrel without waiting for it.
func rehearse(salt: int) -> void:
	_waiting.clear()
	_quarrel(salt)
	for item: Array in _waiting:
		_feel(item[1], item[2], item[3], 0.1, item[4])
	_waiting.clear()


func _process(delta: float) -> void:
	if _data == null or _data.view.is_empty() or _is_paused:
		return
	_time += delta
	for item: Array in _waiting.duplicate():
		if _time >= item[0]:
			_waiting.erase(item)
			# Whoever left in the meantime neither speaks nor is spoken to.
			if _is_here(item[1]) and (item[4] == MatchData.NOBODY or _is_here(item[4])):
				_feel(item[1], item[2], item[3], TALK_SECONDS, item[4])
	_idle += delta
	_glance += delta
	if _idle >= _limit(_stage):
		_get_bored(_stage)
		_stage += 1
		_glance = 0.0
	elif _glance >= GLANCE_EVERY:
		_glance = 0.0
		var somebody := _other(MatchData.NOBODY, _salt(int(_time)))
		if somebody != MatchData.NOBODY:
			_feel(somebody, [THINKING, TEASING][_salt(int(_time) + 3) % 2], "", 2.2)


func _limit(stage: int) -> float:
	return STAGES[stage] if stage < STAGES.size() else STAGES[-1] + REPEAT * (stage - STAGES.size() + 1)


func _get_bored(stage: int) -> void:
	var salt := _salt(stage * 31)
	var thinker := _data.turn()
	var rival := _other(thinker, salt)
	if stage == 0:
		_feel(thinker, THINKING, _line(&"think", thinker, salt), TALK_SECONDS)
	elif rival == MatchData.NOBODY:
		_feel(thinker, BORED, "", TALK_SECONDS)
	elif stage % 4 == 1:
		_feel(rival, TEASING, _line(&"hurry", rival, salt), TALK_SECONDS)
		_later(REPLY_AFTER, thinker, ANGRY, _line(&"excuse", thinker, salt / 3))
	elif stage % 4 == 2:
		_feel(rival, BORED, _line(&"bored", rival, salt), TALK_SECONDS + 1.5)
		var third := _other(thinker, salt / 5, rival)
		if third != MatchData.NOBODY:
			_later(1.2, third, BORED, "")
	else:
		_quarrel(salt)


## Two people at the table provoke each other over what they have against one another, or with the
## common words when their characters never met.
func _quarrel(salt: int, after := 0.0) -> void:
	var pairs: Array[Vector2i] = []
	var around := _present()
	for from: int in around:
		for to: int in around:
			if from != to and _has_feud(from, to):
				pairs.append(Vector2i(from, to))
	if pairs.is_empty():
		var rival := _other(MatchData.NOBODY, salt)
		var target := _other(rival, salt / 3)
		if target != MatchData.NOBODY:
			_later(after, rival, TEASING, _line(&"provoke", rival, salt))
			_later(after + REPLY_AFTER, target, ANGRY, _line(&"reply", target, salt / 3))
		return
	var pair := pairs[salt % pairs.size()]
	_later(after, pair.x, TEASING, _against(pair.x, pair.y, salt / 7), pair.y)
	_later(after + 0.4, pair.y, SWEAT, "")
	_later(after + REPLY_AFTER, pair.y, ANGRY, _against(pair.y, pair.x, salt / 11), pair.x)


func _has_feud(from: int, to: int) -> bool:
	return Feuds.has(_data.character(from), _data.character(to))


func _against(from: int, to: int, salt: int) -> String:
	return Feuds.line(_data.character(from), _data.character(to), salt)


## What that one says about it, in their own way of talking.
func _line(kind: StringName, player: int, salt: int) -> String:
	return Lines.banter(kind, _data.character(player), salt)


func _later(after: float, player: int, pose: StringName, line: String, to := MatchData.NOBODY) -> void:
	_waiting.append([_time + after, player, pose, line, to])


func _feel(player: int, pose: StringName, line: String, seconds: float, to := MatchData.NOBODY) -> void:
	felt.emit(player, pose, line if Preferences.banter else "", seconds, to)


## Somebody who is still playing and connected, besides these two.
func _other(but: int, salt: int, and_but := MatchData.NOBODY) -> int:
	var around := _present().filter(func(id: int) -> bool: return id not in [but, and_but])
	return MatchData.NOBODY if around.is_empty() else around[absi(salt) % around.size()]


## Everybody who is still in the match and has not lost the connection.
func _present() -> Array[int]:
	var around: Array[int] = []
	for player: Dictionary in _data.view["players"]:
		var id := int(player["id"])
		if not player["bankrupt"] and _data.is_connected_now(id):
			around.append(id)
	return around


func _is_here(player: int) -> bool:
	return player in _present()


func _salt(about: int) -> int:
	return absi(hash([_data.turn(), _data.view.get("round", 0), _turns, about]))
