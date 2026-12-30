extends SceneTree

## Loads every project script under the pinned Godot version and fails when
## any of them cannot parse. The exporter does not compile GDScript, so an
## un-inferable `:=` or similar parse error ships silently and only surfaces
## when the exported client or dedicated server fails to boot its main scene
## (see the v0.2.495 ServerRuntimeBootstrap regression).

const SCAN_ROOTS: Array[String] = [
	"res://scripts/server",
	"res://scripts/network",
	"res://scripts/bots",
	"res://scripts/Other",
	"res://scripts/core",
	"res://scripts/audio",
	"res://scripts/fx",
	"res://scripts/cards",
	"res://scripts/ui",
	"res://scripts/client",
	"res://scripts/three_d",
	"res://scripts/story",
]

var _checked: int = 0
var _failures: Array[String] = []


func _init() -> void:
	for scan_root: String in SCAN_ROOTS:
		_scan_dir(scan_root)
	for failure: String in _failures:
		push_error("Script failed to parse: %s" % failure)
	print("script_parse_sweep_test: checked %d scripts, %d parse failures." % [_checked, _failures.size()])
	quit(0 if _failures.is_empty() else 1)


func _scan_dir(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		push_error("script_parse_sweep_test: missing scan root %s" % dir_path)
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while not name.is_empty():
		var child_path := dir_path.path_join(name)
		if dir.current_is_dir():
			_scan_dir(child_path)
		elif name.ends_with(".gd"):
			_check_script(child_path)
		name = dir.get_next()
	dir.list_dir_end()


func _check_script(script_path: String) -> void:
	_checked += 1
	# A parse failure makes the resource loader reject the script (it prints
	# "Failed to load script <path> with error 'Parse error'") and load()
	# returns null, which is exactly what an exported build hits at boot.
	var script: GDScript = load(script_path)
	if script == null:
		_failures.append(script_path)
