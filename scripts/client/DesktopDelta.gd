extends RefCounted

const ReleaseInfo = preload("res://scripts/client/AppReleaseInfo.gd")
const BLOCK := 1024 * 1024
const SCRATCH_PREFIX := "desktop_delta_"

static func cleanup_abandoned_downloads() -> void:
	var folder := DirAccess.open(OS.get_user_data_dir())
	if folder == null:
		return
	for name in folder.get_files():
		if not name.begins_with(SCRATCH_PREFIX) or name.get_extension() not in ["delta", "zip"]:
			continue
		var owner := name.get_basename().trim_prefix(SCRATCH_PREFIX)
		if owner.is_valid_int() and owner.to_int() > 0 and not OS.is_process_running(owner.to_int()):
			folder.remove(name)

# The exact-tag URL also works when the lobby requires a version other than latest.
static func discover(parent: Node, platform: String, base: String, target: String, full_size: int) -> Dictionary:
	var name := "OtherGods-%s-from-%s.delta" % [platform, base]
	var url := ReleaseInfo.get_download_url_for_version(target, name)
	if url.is_empty():
		return {}
	var request := HTTPRequest.new()
	request.use_threads = true
	request.timeout = 10.0
	request.body_size_limit = 4096
	parent.add_child(request)
	if request.request(url + ".json", ["User-Agent: OtherGods"]) != OK:
		request.queue_free()
		return {}
	var response: Array = await request.request_completed
	request.queue_free()
	if response[0] != HTTPRequest.RESULT_SUCCESS or response[1] != 200:
		return {}
	return parse_descriptor(response[3], url, platform, base, target, full_size)

static func parse_descriptor(body: PackedByteArray, url: String, platform: String,
		base: String, target: String, full_size: int) -> Dictionary:
	var data = JSON.parse_string(body.get_string_from_utf8())
	if not data is Dictionary or data.get("format") != 1:
		return {}
	if data.get("base") != base or data.get("target") != target or data.get("platform") != platform:
		return {}
	for key in ["size", "archive_size"]:
		var value = data.get(key)
		if typeof(value) not in [TYPE_FLOAT, TYPE_INT] or value <= 0 or int(value) != value:
			return {}
	if full_size > 0 and data["size"] >= full_size:
		return {}
	for key in ["sha256", "archive_sha256"]:
		if not data.get(key) is String:
			return {}
		var digest: String = data[key]
		if digest.length() != 64 or not digest.is_valid_hex_number(false):
			return {}
	data["url"] = url
	return data

static func _source_path(root: String, name: String, executable: String) -> String:
	if root.is_empty() or name.contains(":") or name.contains("\\"):
		return ""
	for segment in name.split("/"):
		if segment in ["", ".", ".."]:
			return ""
	if not executable.is_empty() and name == ReleaseInfo.PREFERRED_WINDOWS_EXECUTABLE_NAME:
		return executable
	return root.path_join(name)

# Only the caller's scratch archive is writable. All installed files are read-only.
static func reconstruct(tree: SceneTree, patch_path: String, output_path: String, root: String,
		executable: String, expected_size: int, expected_sha256: String) -> bool:
	var zip := ZIPReader.new()
	if zip.open(patch_path) != OK:
		return false
	var recipe = JSON.parse_string(zip.read_file("recipe.json").get_string_from_utf8())
	if not recipe is Array or recipe.is_empty():
		return false
	var output := FileAccess.open(output_path, FileAccess.WRITE)
	if output == null:
		return false
	var hash_context := HashingContext.new()
	if hash_context.start(HashingContext.HASH_SHA256) != OK:
		return false
	var source: FileAccess
	var current_path := ""
	var last_frame := Time.get_ticks_msec()
	for operation in recipe:
		if not operation is Array or operation.size() not in [2, 3]:
			return false
		var length := int(operation.back())
		if length <= 0 or length > expected_size - output.get_position():
			return false
		var literal: bool = operation.size() == 2
		if literal:
			if length > BLOCK:
				return false
		else:
			var path := _source_path(root, str(operation[0]), executable)
			if path.is_empty():
				return false
			if path != current_path:
				source = FileAccess.open(path, FileAccess.READ)
				if source == null:
					return false
				current_path = path
			var offset := int(operation[1])
			if offset < 0 or offset > source.get_length() - length:
				return false
			source.seek(offset)
		while length > 0:
			var count := mini(length, BLOCK)
			var bytes := zip.read_file(str(operation[0])) if literal else source.get_buffer(count)
			if bytes.size() != count or hash_context.update(bytes) != OK or not output.store_buffer(bytes):
				return false
			length -= count
			if Time.get_ticks_msec() - last_frame >= 20:
				await tree.process_frame
				last_frame = Time.get_ticks_msec()
	output.flush()
	return output.get_error() == OK and output.get_position() == expected_size and hash_context.finish().hex_encode() == expected_sha256
