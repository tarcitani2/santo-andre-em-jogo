class_name MeetingPoint
extends Node
## Brings phones from any network to the room of this computer. One connection goes out to the
## service in ponto/, and each phone that arrives there becomes a connection to the server here,
## exactly as if it were in the same Wi-Fi. The server goes on deciding everything.

signal opened
## It never got to the service. Later drops are nobody's business: it comes back by itself.
signal unreachable
## Another game of this same computer opened a room and took the link.
signal replaced

## Where the service lives. Empty turns it off and leaves only the tunnel.
const HOME := "santo-andre.proximal-manta.workers.dev"
const LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const CODE_LENGTH := 12
const ID_LENGTH := 8
const REPLACED := 4000
const FIRST_SECONDS := 8.0
const BACK_SECONDS: Array[float] = [1.0, 2.0, 5.0, 10.0]
const PING := "{\"type\":\"ping\"}"
const PONG := "{\"type\":\"pong\"}"
## The server gives up after 15 s of silence, and the phones only say "I am here" to the service.
const PING_SECONDS := 5.0
const SWEEP_SECONDS := 15.0
const BUFFER := 1024 * 1024
const MOST_WAITING := 32
## What the server says when the room ends. The phones stop trying to come back.
const FAREWELL := "{\"type\":\"closing\",\"code\":\"room_closed\",\"server_protocol\":0}"
const FAREWELL_SECONDS := 2.0

## Tests point it to this computer.
static var home := HOME

var is_open := false

var _room := ""
var _secret := ""
var _host: WebSocketPeer
var _was_open := false
var _is_leaving := false
var _tries := 0
var _left := FIRST_SECONDS
var _ping_in := PING_SECONDS
var _sweep_in := SWEEP_SECONDS
## Of each phone, by its name in the service: the connection here and what came before it opened.
var _phones: Dictionary[String, WebSocketPeer] = {}
var _waiting: Dictionary[String, PackedStringArray] = {}


static func is_available() -> bool:
	return not home.is_empty()


## `room` is the address of the page of the room in this computer, such as http://192.168.0.8:40241.
static func create(room: String, secret: String) -> MeetingPoint:
	var point := MeetingPoint.new()
	point._room = room.replace("http://", "ws://") + "/ws"
	point._secret = secret
	return point


static func new_secret() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


## The same count as in ponto/src/index.js. Nobody goes back from the code to the secret.
static func code_of(secret: String) -> String:
	var code := ""
	for byte: int in secret.sha256_buffer().slice(0, CODE_LENGTH):
		code += LETTERS[byte & 31]
	return code


## What the phones open. The same one for every room of this computer.
func url() -> String:
	return "%s://%s/?s=%s" % ["http" if _is_local() else "https", home, code_of(_secret)]


func _ready() -> void:
	_connect_host()


## The room ended here. Tells the phones, and goes away by itself.
func leave() -> void:
	if _is_leaving:
		return
	_is_leaving = true
	set_process(true)
	_left = FAREWELL_SECONDS
	if is_open:
		for phone: String in _phones:
			_host.send_text("m%s %s" % [phone, FAREWELL])
			_host.send_text("c" + phone)
		_host.close()
	_drop_phones()


func _exit_tree() -> void:
	if _host != null:
		_host.close()
	_drop_phones()


static func _is_local() -> bool:
	return home.begins_with("127.0.0.1:")


func _connect_host() -> void:
	_host = _new_link(PackedStringArray(["X-Chave: " + _secret, "User-Agent: SantoAndreEmJogo/" + GameClient.core_version()]))
	_left = FIRST_SECONDS
	if _host.connect_to_url("%s://%s/pc?s=%s" % ["ws" if _is_local() else "wss", home, code_of(_secret)]) != OK:
		_lose_host.call_deferred()


static func _new_link(headers: PackedStringArray) -> WebSocketPeer:
	var link := WebSocketPeer.new()
	link.handshake_headers = headers
	link.inbound_buffer_size = BUFFER
	link.outbound_buffer_size = BUFFER
	return link


func _process(delta: float) -> void:
	if _is_leaving:
		_left -= delta
		if _host != null:
			_host.poll()
		if _host == null or _host.get_ready_state() == WebSocketPeer.STATE_CLOSED or _left <= 0.0:
			queue_free()
		return
	if _host == null:
		_left -= delta
		if _left <= 0.0:
			_connect_host()
		return
	_host.poll()
	match _host.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not is_open:
				is_open = true
				_was_open = true
				_tries = 0
				opened.emit()
			while _host != null and _host.get_available_packet_count() > 0:
				_read(_host.get_packet().get_string_from_utf8())
			_serve_phones(delta)
		WebSocketPeer.STATE_CLOSED:
			# Coming back would only take the link from the other one, over and over.
			if _host.get_close_code() == REPLACED:
				set_process(false)
				replaced.emit()
			else:
				_lose_host()
		_:
			_left -= delta
			if _left <= 0.0:
				_lose_host()


func _lose_host() -> void:
	_host = null
	is_open = false
	_drop_phones()
	_left = BACK_SECONDS[mini(_tries, BACK_SECONDS.size() - 1)]
	_tries += 1
	if not _was_open:
		set_process(false)
		unreachable.emit()


func _read(text: String) -> void:
	var phone := text.substr(1, ID_LENGTH)
	var rest := text.substr(2 + ID_LENGTH)
	match text.left(1):
		"o":
			# The server believes this header only when it comes from this computer.
			var link := _new_link(PackedStringArray(["CF-Connecting-IP: " + rest]) if rest.is_valid_ip_address() else PackedStringArray())
			_phones[phone] = link
			_waiting[phone] = PackedStringArray()
			if link.connect_to_url(_room) != OK:
				_end_phone(phone)
		"m":
			if not _phones.has(phone):
				return
			if _phones[phone].get_ready_state() == WebSocketPeer.STATE_OPEN:
				_phones[phone].send_text(rest)
			elif _waiting[phone].size() < MOST_WAITING:
				_waiting[phone].append(rest)
		"c":
			if _phones.has(phone):
				_phones[phone].close()
				_forget(phone)


func _serve_phones(delta: float) -> void:
	_ping_in -= delta
	var is_ping_time := _ping_in <= 0.0
	if is_ping_time:
		_ping_in = PING_SECONDS
	_sweep_in -= delta
	if _sweep_in <= 0.0:
		_sweep_in = SWEEP_SECONDS
		if not _phones.is_empty():
			_host.send_text("?")
	for phone: String in _phones.keys():
		var link := _phones[phone]
		link.poll()
		var state := link.get_ready_state()
		if state == WebSocketPeer.STATE_OPEN:
			for early: String in _waiting[phone]:
				link.send_text(early)
			_waiting[phone] = PackedStringArray()
			if is_ping_time:
				link.send_text(PING)
		# What the server said before closing still has to arrive.
		while link.get_available_packet_count() > 0:
			var text := link.get_packet().get_string_from_utf8()
			if text != PONG:
				_host.send_text("m%s %s" % [phone, text])
		if state == WebSocketPeer.STATE_CLOSED:
			_end_phone(phone)


func _end_phone(phone: String) -> void:
	_host.send_text("c" + phone)
	_forget(phone)


func _forget(phone: String) -> void:
	_phones.erase(phone)
	_waiting.erase(phone)


func _drop_phones() -> void:
	for link: WebSocketPeer in _phones.values():
		link.close()
	_phones.clear()
	_waiting.clear()
