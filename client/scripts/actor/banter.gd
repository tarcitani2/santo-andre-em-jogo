class_name Banter
extends Node
## Keeps the small faces alive. They react to what happens at the table, get bored when nobody
## plays, hurry whoever is thinking and tease each other. It only uses what everybody can see and
## never changes anything: the match does not know that it exists.
##
## What is said comes from the state of the table, so everybody reads the same thing at about the
## same time.

## Somebody makes a face for some seconds, and may say something.
signal felt(player: int, pose: StringName, line: String, seconds: float)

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
const TENSE: Array[StringName] = [&"in_debt", &"attacked", &"outbid", &"foreclosed"]

var _data: MatchData
var _is_paused := true
var _idle := 0.0
var _stage := 0
var _glance := 0.0
var _turns := 0
## What is still to be said: `[when, player, pose, line]`, with `when` in seconds of `_time`.
var _waiting: Array[Array] = []
var _time := 0.0


func start(data: MatchData) -> void:
	_data = data
	_turns = 0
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
			_later(2.2, rival, LAUGH, _line(&"mock", rival, salt))


## Goes straight to the next stage of boredom, for whoever is testing.
func skip() -> void:
	_idle = _limit(_stage)


func _process(delta: float) -> void:
	if _data == null or _data.view.is_empty() or _is_paused:
		return
	_time += delta
	for item: Array in _waiting.duplicate():
		if _time >= item[0]:
			_waiting.erase(item)
			_feel(item[1], item[2], item[3], TALK_SECONDS)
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
		# Two of them fight while the third one thinks. With two people, both do.
		var target := _other(rival, salt / 3)
		_feel(rival, TEASING, _line(&"provoke", rival, salt), TALK_SECONDS)
		_later(REPLY_AFTER, target, ANGRY, _line(&"reply", target, salt / 3))


## What that one says about it, in their own way of talking.
func _line(kind: StringName, player: int, salt: int) -> String:
	return Lines.banter(kind, _data.character(player), salt)


func _later(after: float, player: int, pose: StringName, line: String) -> void:
	_waiting.append([_time + after, player, pose, line])


func _feel(player: int, pose: StringName, line: String, seconds: float) -> void:
	felt.emit(player, pose, line if Preferences.banter else "", seconds)


## Somebody who is still playing and connected, besides these two.
func _other(but: int, salt: int, and_but := MatchData.NOBODY) -> int:
	var around: Array[int] = []
	for player: Dictionary in _data.view["players"]:
		var id := int(player["id"])
		if id not in [but, and_but] and not player["bankrupt"] and _data.is_connected_now(id):
			around.append(id)
	return MatchData.NOBODY if around.is_empty() else around[absi(salt) % around.size()]


func _salt(about: int) -> int:
	return absi(hash([_data.turn(), _data.view.get("round", 0), _turns, about]))
