class_name TunnelWatch
extends Node
## Waits until the internet link really opens. Cloudflare gives the address minutes before the
## address exists, and whoever tries it too early only sees an error. So this computer goes first:
## it asks the room for its health through the link, over and over, until there is an answer.

signal opened

const EVERY_SECONDS := 5.0
const GIVE_UP_SECONDS := 8.0
const HEALTH := "/api/health"

var url := ""
var is_open := false

var _born_ms := 0
var _request := HTTPRequest.new()
var _again := Timer.new()


## The one of this game, which goes on watching while the invitation is closed.
static func of(client: GameClient) -> TunnelWatch:
	for child: Node in client.get_children():
		if child is TunnelWatch:
			# Another room since then: what is known of the old link says nothing about this one.
			if (child as TunnelWatch).url != client.mobile_public_url():
				(child as TunnelWatch).stop()
			return child
	var watch := TunnelWatch.new()
	client.add_child(watch)
	client.tunnel_ready.connect(watch.start)
	client.tunnel_stopped.connect(watch.stop)
	client.tunnel_failed.connect(watch.stop.unbind(1))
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


func start(public_url: String) -> void:
	stop()
	url = public_url
	_born_ms = Time.get_ticks_msec()
	_ask()


func stop() -> void:
	_again.stop()
	_request.cancel_request()
	url = ""
	is_open = false


func waited_seconds() -> int:
	return 0 if url.is_empty() else (Time.get_ticks_msec() - _born_ms) / 1000


func _ask() -> void:
	# Leaving the room closes the tunnel without a word.
	if (get_parent() as GameClient).mobile_public_url() != url:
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
	else:
		_again.start(EVERY_SECONDS)
