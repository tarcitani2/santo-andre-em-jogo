class_name Updater
extends Node
## Finds out whether there is a newer version, brings only the pieces that this computer does not
## have, checks every one of them and hands the new files to the program that swaps them while the
## game is closed. It only talks to the releases of the project.

signal found(version: String, bytes: int)
## From 0 to 1.
signal advanced(share: float)
signal failed(why: String)
## The answer to whoever asked, when there is nothing to bring.
signal nothing_new(why: String)
## The game has to close now. The other program opens it again.
signal ready_to_restart

const RELEASES := "https://github.com/tarcitani2/santo-andre-em-jogo/releases/latest/download/"
const LIST := "atualizacao.json"
## Where a person downloads the installer by hand.
const PAGE := "https://github.com/tarcitani2/santo-andre-em-jogo/releases/latest"
const SWAPPER := "santo-andre-atualizador.exe"
const STAGING := "atualizacao"
const OLD := ".antigo"
## Only for tests, and only from this computer.
const SOURCE_FLAG := "--update-from="
const LOCAL := "http://127.0.0.1:"
## Pieces this close in the pack come in one request, and one request is not larger than this.
const GAP := 64 * 1024
const MOST_AT_ONCE := 8 * 1024 * 1024
const MOST_FILES := 30
const MOST_SIZE := 1024 * 1024 * 1024
const LIST_SECONDS := 15.0
## Between one look and the next, while the game stays open.
const AGAIN_MS := 5 * 60 * 1000

var _source := RELEASES
var _folder := OS.get_executable_path().get_base_dir()
var _news: Dictionary = {}
## What this computer already has. See Pieces.index.
var _here: Dictionary[String, Array] = {}
var _is_busy := false
## The new files are with the other program: nothing here may touch them any more.
var _is_handed_over := false
var _looked_at := 0
## The last version that was announced. Looking again does not insist on it.
var _announced := ""
## Somebody pressed the key and waits for an answer.
var _is_asked := false
## Why the last request brought nothing.
var _trouble := ""


## Only the installed game updates itself.
static func is_available() -> bool:
	return OS.has_feature("template") and FileAccess.file_exists(OS.get_executable_path().get_base_dir().path_join(SWAPPER))


## For a game that stays open: from time to time, and only for a version not announced yet.
func check_again() -> void:
	if Time.get_ticks_msec() - _looked_at >= AGAIN_MS:
		check(_announced)


## Somebody wants to know now: always ends in `found` or in `nothing_new`.
func ask() -> void:
	_is_asked = true
	if _is_handed_over:
		_answer("O jogo já está trocando os arquivos.")
	# A look that is already under way answers this too.
	elif not _is_busy:
		check()


func _answer(why: String) -> void:
	if _is_asked:
		_is_asked = false
		nothing_new.emit(why)


## Looks for a version newer than this one and than `known`, in silence when there is none or no network.
func check(known := "") -> void:
	if _is_busy or _is_handed_over:
		return
	_is_busy = true
	_looked_at = Time.get_ticks_msec()
	var chosen := DevMode.argument(SOURCE_FLAG)
	if chosen.begins_with(LOCAL):
		_source = chosen
	_sweep()
	var list := await _fetch(_source + LIST)
	var news: Variant = JSON.parse_string(list.get_string_from_utf8()) if not list.is_empty() else null
	if news is Dictionary and _is_sound(news as Dictionary) and is_newer(news["version"], GameClient.core_version()) and (_is_asked or is_newer(news["version"], known)):
		_news = news
		await _in_background(_look_around)
		_is_busy = false
		_is_asked = false
		_announced = _news["version"]
		if _source == RELEASES:
			found.emit(String(_news["version"]), _missing_bytes())
		else:
			# A test has nobody to ask.
			failed.connect(func(why: String) -> void: print("UPDATE FAIL ", why))
			print("UPDATE %d of %d pieces, %d bytes" % [_missing().size(), _here.size(), _missing_bytes()])
			install()
	else:
		_is_busy = false
		if list.is_empty():
			# The next look does not wait its whole time.
			_looked_at = -AGAIN_MS
			_answer(_trouble)
		elif not (news is Dictionary and _is_sound(news as Dictionary)):
			_answer("A resposta do GitHub veio estragada. Tente de novo ou baixe pelo site.")
		else:
			_answer("Você já tem a versão mais nova, a %s." % GameClient.core_version())


static func is_newer(there: String, here: String) -> bool:
	var a := there.split(".")
	var b := here.split(".")
	for place: int in 3:
		var one := int(a[place]) if place < a.size() else 0
		var other := int(b[place]) if place < b.size() else 0
		if one != other:
			return one > other
	return false


## Brings what is missing and leaves the new files ready to be swapped.
func install() -> void:
	if _is_busy or _news.is_empty():
		return
	_is_busy = true
	var why := await _build()
	_is_busy = false
	if not why.is_empty():
		_clean(_staging())
		failed.emit(why)
		return
	var arguments := [_staging(), OS.get_executable_path(), String(_news["version"])]
	if OS.create_process(_folder.path_join(SWAPPER), arguments) < 0:
		failed.emit("O Windows não deixou trocar os arquivos. Baixe o instalador na página do jogo.")
		return
	_is_handed_over = true
	ready_to_restart.emit()


## Everything of the update. Returns what went wrong, or nothing.
func _build() -> String:
	const BLOCKED := "Não deu para gravar na pasta do jogo. Baixe o instalador na página do jogo."
	_clean(_staging())
	if DirAccess.make_dir_recursive_absolute(_staging()) != OK:
		return BLOCKED
	var bytes: Dictionary[String, PackedByteArray] = {}
	var total := maxi(_missing_bytes(), 1)
	var done := 0
	for batch: Array in _batches():
		var from: int = batch[0][2]
		var to: int = int(batch[-1][2]) + int(batch[-1][3])
		var answer := await _fetch(_source + String(_news["pack"]), from, to)
		if answer.size() != to - from:
			return "O download parou no meio. Confira a internet e tente de novo."
		for piece: Array in batch:
			var at: int = int(piece[2]) - from
			var whole := answer.slice(at, at + int(piece[3])).decompress(int(piece[1]), FileAccess.COMPRESSION_ZSTD)
			if Pieces.digest(whole) != piece[0]:
				return "Um pedaço do download chegou errado. Tente de novo."
			bytes[piece[0]] = whole
			done += int(piece[3])
		advanced.emit(float(done) / total)
	var wrong := [false]
	await _in_background(func() -> void: wrong[0] = not _write(bytes))
	return BLOCKED if wrong[0] else ""


## Puts each changed file together, from old and new pieces, and checks the whole of it.
func _write(bytes: Dictionary[String, PackedByteArray]) -> bool:
	for item: Dictionary in _changed_files():
		var path := _staging().path_join(item["name"])
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			return false
		var sources: Dictionary[String, FileAccess] = {}
		for piece: Array in item["pieces"]:
			var digest: String = piece[0]
			if bytes.has(digest):
				file.store_buffer(bytes[digest])
				continue
			var place := _here[digest]
			if not sources.has(place[0]):
				sources[place[0]] = FileAccess.open(place[0], FileAccess.READ)
			sources[place[0]].seek(place[1])
			file.store_buffer(sources[place[0]].get_buffer(place[2]))
		file.close()
		if FileAccess.get_sha256(path) != item["sha256"]:
			return false
	return true


func _look_around() -> void:
	var paths: Array[String] = []
	for name: String in DirAccess.get_files_at(_folder):
		paths.append(_folder.path_join(name))
	_here = Pieces.index(paths)


func _changed_files() -> Array:
	return (_news["files"] as Array).filter(func(item: Dictionary) -> bool:
		var path := _folder.path_join(item["name"])
		return not FileAccess.file_exists(path) or FileAccess.get_sha256(path) != item["sha256"])


## Each piece that is not here yet, once, in the order of the pack.
func _missing() -> Array:
	var wanted: Dictionary[String, Array] = {}
	for item: Dictionary in _news["files"]:
		for piece: Array in item["pieces"]:
			if not _here.has(piece[0]):
				wanted[piece[0]] = piece
	var pieces: Array = wanted.values()
	pieces.sort_custom(func(one: Array, other: Array) -> bool: return one[2] < other[2])
	return pieces


func _missing_bytes() -> int:
	return _missing().reduce(func(sum: int, piece: Array) -> int: return sum + int(piece[3]), 0)


func _batches() -> Array[Array]:
	var batches: Array[Array] = []
	for piece: Array in _missing():
		var last: Array = batches[-1] if not batches.is_empty() else []
		if not last.is_empty() and int(piece[2]) - int(last[-1][2]) - int(last[-1][3]) <= GAP and int(piece[2]) + int(piece[3]) - int(last[0][2]) <= MOST_AT_ONCE:
			last.append(piece)
		else:
			batches.append([piece])
	return batches


## The list came from outside: nothing in it may point to another folder or ask for the absurd.
static func _is_sound(news: Dictionary) -> bool:
	var plain := RegEx.create_from_string("^[A-Za-z0-9][A-Za-z0-9._-]*$")
	if not (news.get("version") is String and news.get("pack") is String and news.get("files") is Array):
		return false
	var files: Array = news["files"]
	if plain.search(news["pack"]) == null or plain.search(news["version"]) == null or files.is_empty() or files.size() > MOST_FILES:
		return false
	for item: Variant in files:
		if not item is Dictionary or not item.get("name") is String or not item.get("sha256") is String or not item.get("pieces") is Array:
			return false
		if plain.search(item["name"]) == null:
			return false
		var size := 0
		for piece: Variant in item["pieces"]:
			if not piece is Array or (piece as Array).size() != 4 or not piece[0] is String:
				return false
			for number: Variant in (piece as Array).slice(1):
				if not number is float or number < 0 or number > MOST_SIZE:
					return false
			size += int(piece[1])
		if size > MOST_SIZE:
			return false
	return true


## The body of the answer, or of one part of the file. Empty when anything goes wrong.
func _fetch(url: String, from := -1, to := -1) -> PackedByteArray:
	var request := HTTPRequest.new()
	request.use_threads = true
	add_child(request)
	var headers := PackedStringArray()
	if from < 0:
		request.timeout = LIST_SECONDS
	else:
		headers.append("Range: bytes=%d-%d" % [from, to - 1])
	var answer: Array = []
	if request.request(url, headers) == OK:
		answer = await request.request_completed
	request.queue_free()
	var is_right: bool = not answer.is_empty() and answer[0] == HTTPRequest.RESULT_SUCCESS and answer[1] == (206 if from >= 0 else 200)
	_trouble = "" if is_right else _explain(answer)
	return answer[3] if is_right else PackedByteArray()


static func _explain(answer: Array) -> String:
	const HELP := " Confira a internet, o antivírus e o firewall, ou baixe pelo site."
	if answer.is_empty():
		return "O jogo não conseguiu usar a internet." + HELP
	match answer[0]:
		HTTPRequest.RESULT_CANT_RESOLVE:
			return "O computador não achou o endereço do GitHub." + HELP
		HTTPRequest.RESULT_CANT_CONNECT, HTTPRequest.RESULT_CONNECTION_ERROR, HTTPRequest.RESULT_NO_RESPONSE:
			return "O GitHub não respondeu, ou algo barrou o jogo." + HELP
		HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR:
			return "A conexão segura com o GitHub foi recusada. Veja se a data do Windows está certa e se o antivírus não barrou o jogo, ou baixe pelo site."
		HTTPRequest.RESULT_TIMEOUT:
			return "O GitHub demorou demais para responder." + HELP
		HTTPRequest.RESULT_SUCCESS:
			return "O GitHub respondeu com o erro %d. Tente mais tarde ou baixe pelo site." % answer[1]
	return "A procura falhou (código %d)." % answer[0] + HELP


func _in_background(work: Callable) -> void:
	var task := WorkerThreadPool.add_task(work)
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)


func _staging() -> String:
	return _folder.path_join(STAGING)


## What the last update left behind.
func _sweep() -> void:
	_clean(_staging())
	for name: String in DirAccess.get_files_at(_folder):
		if name.ends_with(OLD):
			DirAccess.remove_absolute(_folder.path_join(name))


static func _clean(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)
