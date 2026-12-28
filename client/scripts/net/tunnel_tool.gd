class_name TunnelTool
extends Node
## Locates or downloads the pinned `cloudflared.exe` binary on demand with SHA-256 verification.

signal progressed(share: float)
signal finished(path: String)
signal failed(code: String)

const VERSION := "2026.12.2"
const URL := "https://github.com/cloudflare/cloudflared/releases/download/2026.12.2/cloudflared-windows-amd64.exe"
const SHA256 := "6957105acaf646bd45a85f651057bde93738a7124dc41d6324f8abfe530a7264"
const FILE_NAME := "cloudflared.exe"
const USER_DIR := "user://tools"
const CHUNK_BYTES := 64 * 1024

var _request: HTTPRequest
var _tmp_path := ""
var _final_path := ""
var _downloading := false


static func find() -> String:
	var candidates: Array[String] = [
		OS.get_executable_path().get_base_dir().path_join(FILE_NAME),
		ProjectSettings.globalize_path(USER_DIR).path_join(FILE_NAME),
		ProjectSettings.globalize_path("res://..").path_join(".tools/cloudflared").path_join(FILE_NAME),
	]
	for path: String in candidates:
		if FileAccess.file_exists(path):
			return path
	return ""


func download() -> void:
	if _downloading:
		return
	var dir := ProjectSettings.globalize_path(USER_DIR)
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		failed.emit("tunnel_download_failed")
		return
	_tmp_path = dir.path_join(FILE_NAME + ".tmp")
	_final_path = dir.path_join(FILE_NAME)
	_remove_if_exists(_tmp_path)
	_downloading = true
	_request = HTTPRequest.new()
	_request.use_threads = true
	_request.download_file = _tmp_path
	add_child(_request)
	_request.request_completed.connect(_on_completed)
	if _request.request(URL) != OK:
		_cleanup()
		failed.emit("tunnel_download_failed")


func _process(_delta: float) -> void:
	if not _downloading or _request == null:
		return
	var total := _request.get_body_size()
	if total > 0:
		progressed.emit(clampf(float(_request.get_downloaded_bytes()) / float(total), 0.0, 1.0))


func _on_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		_remove_if_exists(_tmp_path)
		_cleanup()
		failed.emit("tunnel_download_failed")
		return
	if _sha256_file(_tmp_path) != SHA256:
		_remove_if_exists(_tmp_path)
		_cleanup()
		failed.emit("tunnel_download_failed")
		return
	_remove_if_exists(_final_path)
	if DirAccess.rename_absolute(_tmp_path, _final_path) != OK:
		_remove_if_exists(_tmp_path)
		_cleanup()
		failed.emit("tunnel_download_failed")
		return
	var saved := _final_path
	_cleanup()
	finished.emit(saved)


func _sha256_file(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var hasher := HashingContext.new()
	if hasher.start(HashingContext.HASH_SHA256) != OK:
		return ""
	while file.get_position() < file.get_length():
		var chunk := file.get_buffer(CHUNK_BYTES)
		if hasher.update(chunk) != OK:
			return ""
	return hasher.finish().hex_encode().to_lower()


func _remove_if_exists(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _cleanup() -> void:
	_downloading = false
	if _request != null:
		_request.queue_free()
		_request = null
