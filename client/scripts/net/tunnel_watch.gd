class_name TunnelWatch
extends Node
## The internet link of the room, whichever way it is made. First the meeting point, which opens at
## once. If it does not answer, the tunnel: brings its program when it is missing, starts it and
## waits until the link really opens. Cloudflare gives that address minutes before it exists, and
## whoever tries it too early only sees an error. So this computer goes first: it asks the room for
## its health through the link, over and over, until there is an answer.

signal opened
## Something else about the link is different now.
signal changed
signal failed(code: String)

const EVERY_SECONDS := 5.0
const GIVE_UP_SECONDS := 8.0
const HEALTH := "/api/health"

var url := ""
var is_open := false
## From 0 to 1 while the program of the tunnel is on its way. Below zero otherwise.
var download := -1.0

var _born_ms := 0
var _client: GameClient
var _tool: TunnelTool
var _point: MeetingPoint
var _request := HTTPRequest.new()
var _again := Timer.new()


## The one of this game, which goes on watching while the invitation is closed.
static func of(client: GameClient) -> TunnelWatch:
	for child: Node in client.get_children():
		if child is TunnelWatch:
			# Another room since then: what is known of the old link says nothing about this one.
			var known := child as TunnelWatch
			if known._point == null and not known.url.is_empty() and known.url != client.mobile_public_url():
				known.stop()
			return known
	var watch := TunnelWatch.new()
	watch._client = client
	client.add_child(watch)
	client.tunnel_ready.connect(watch.start)
	client.tunnel_stopped.connect(watch.stop)
	client.tunnel_failed.connect(watch._fail)
	if not client.mobile_public_url().is_empty():
		watch.start(client.mobile_public_url())
	return watch


func _init() -> void:
	_request.timeout = GIVE_UP_SECONDS
	_request.request_completed.connect(_on_answer)
	_again.one_shot = true
	_again.timeout.connect(_ask)
	add_child(_request)
	add_child(_again)


## Asks for a link for the room that is open.
func begin() -> void:
	if is_busy():
		return
	if not MeetingPoint.is_available():
		_begin_tunnel()
		return
	if Preferences.meeting_key.length() != 32:
		Preferences.meeting_key = MeetingPoint.new_secret()
		Preferences.save()
	_point = MeetingPoint.create(_client.mobile_lan_url(), Preferences.meeting_key)
	_point.opened.connect(_on_point_open)
	_point.unreachable.connect(func() -> void:
		_drop_point()
		_begin_tunnel())
	_point.replaced.connect(_fail.bind("link_replaced"))
	add_child(_point)
	changed.emit()


## Whether there is a link, or one on the way.
func is_busy() -> bool:
	return _point != null or download >= 0.0 or _client.is_tunnel_running()


## The meeting point always gives this computer the same address.
func is_fixed() -> bool:
	return _point != null


## The host does not want the link any more.
func finish() -> void:
	if _client.is_tunnel_running():
		_client.stop_mobile_tunnel()
	else:
		stop()


func _on_point_open() -> void:
	# After a drop it opens again, at the same address.
	if is_open:
		return
	url = _point.url()
	is_open = true
	opened.emit()
	changed.emit()


func _drop_point() -> void:
	if _point != null:
		_point.leave()
		_point = null


func _begin_tunnel() -> void:
	var found := TunnelTool.find()
	if not found.is_empty():
		_start_tunnel(found)
		return
	download = 0.0
	_tool = TunnelTool.new()
	add_child(_tool)
	_tool.progressed.connect(func(share: float) -> void:
		download = share
		changed.emit())
	_tool.failed.connect(_fail)
	_tool.finished.connect(func(path: String) -> void:
		_drop_tool()
		_start_tunnel(path))
	_tool.download()
	changed.emit()


## When it does not even start, the client already said why.
func _start_tunnel(program: String) -> void:
	_client.start_mobile_tunnel(program)
	if _client.is_tunnel_running():
		changed.emit()


func start(public_url: String) -> void:
	stop()
	url = public_url
	_born_ms = Time.get_ticks_msec()
	changed.emit()
	_ask()


func stop() -> void:
	_drop_point()
	_drop_tool()
	_again.stop()
	_request.cancel_request()
	url = ""
	is_open = false
	changed.emit()


func _fail(code: String) -> void:
	stop()
	failed.emit(code)


func _drop_tool() -> void:
	download = -1.0
	if _tool != null:
		_tool.queue_free()
		_tool = null


func waited_seconds() -> int:
	return 0 if url.is_empty() else (Time.get_ticks_msec() - _born_ms) / 1000


func _ask() -> void:
	# Leaving the room closes the tunnel without a word.
	if _client.mobile_public_url() != url:
		stop()
		return
	if _request.request(url + HEALTH) != OK:
		_again.start(EVERY_SECONDS)


func _on_answer(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if url.is_empty():
		return
	var answer: Variant = null
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		answer = JSON.parse_string(body.get_string_from_utf8())
	if answer is Dictionary and (answer as Dictionary).get("ok") == true:
		is_open = true
		opened.emit()
		changed.emit()
	else:
		_again.start(EVERY_SECONDS)
