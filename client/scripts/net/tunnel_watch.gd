class_name TunnelWatch
extends Node
## Brings the program of the tunnel when it is missing, starts it and waits until the internet link really opens. Cloudflare gives the address minutes before the
## address exists, and whoever tries it too early only sees an error. So this computer goes first:
## it asks the room for its health through the link, over and over, until there is an answer.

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
var _request := HTTPRequest.new()
var _again := Timer.new()


## The one of this game, which goes on watching while the invitation is closed.
static func of(client: GameClient) -> TunnelWatch:
	for child: Node in client.get_children():
		if child is TunnelWatch:
			# Another room since then: what is known of the old link says nothing about this one.
			var known := child as TunnelWatch
			if not known.url.is_empty() and known.url != client.mobile_public_url():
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
	if _client.is_tunnel_running() or download >= 0.0:
		return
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
