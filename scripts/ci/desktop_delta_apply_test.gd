extends SceneTree

const Delta = preload("res://scripts/client/DesktopDelta.gd")

const MainMenuScript = preload("res://scripts/Other/MainMenu.gd")

class FallbackMenu extends MainMenuScript:
	var retried_full := false

	func _on_update_prompt_auto_update_pressed(try_delta: bool = true) -> void:
		retried_full = not try_delta

	func _write_update_log(_message: String) -> void:
		pass

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 4:
		push_error("Expected patch, output archive, install root and executable path (or -).")
		quit(2)
		return
	if args[0] == "fallback":
		var menu := FallbackMenu.new()
		menu._desktop_delta = {"patch_path": args[1], "archive_path": args[2]}
		menu._full_update_download = {"url": "full.zip", "size": 1234, "sha256": "full hash"}
		menu._pending_update_download_url = "patch.delta"
		menu._on_auto_update_failed("corrupt patch")
		var recovered := menu.retried_full and menu._desktop_delta.is_empty() \
			and menu._pending_update_download_url == "full.zip" and menu._pending_update_download_size == 1234 \
			and menu._pending_update_download_sha256 == "full hash"
		menu.free()
		quit(0 if recovered else 2)
		return
	var body := FileAccess.get_file_as_bytes(args[0] + ".json")
	var metadata: Dictionary = JSON.parse_string(body.get_string_from_utf8())
	var descriptor := Delta.parse_descriptor(body, "patch.delta", metadata.platform, metadata.base, metadata.target, 0)
	if descriptor.is_empty() or not Delta.parse_descriptor(body, "patch.delta", metadata.platform, metadata.base, metadata.target, int(metadata["size"])).is_empty():
		quit(2)
		return
	if FileAccess.get_sha256(args[0]) != str(descriptor.sha256):
		quit(1)
		return
	var success := await Delta.reconstruct(self, args[0], args[1], args[2], "" if args[3] == "-" else args[3],
		int(descriptor.archive_size), str(descriptor.archive_sha256))
	quit(0 if success else 1)
