extends Node3D

const GRAVE_TRANSFERS := preload("res://assets/forest_card_test/duel/comparison/mdpro4/grave_transfers.tres")
const HIT_RING := preload("res://assets/forest_card_test/duel/comparison/mdpro4/hit_ring.png")
const GRAVE_GLOW := preload("res://assets/forest_card_test/duel/comparison/mdpro4/grave_glow.png")
const TRANSFER_START := 0.25
const GRAVE_ARRIVAL := 25.0 / 60.0
const LIFT_PITCH := deg_to_rad(-52.0)

var _hit_ring: MeshInstance3D
var _grave_glow: MeshInstance3D


func _ready() -> void:
	_hit_ring = _make_pulse("BattleImpact", HIT_RING, Vector2(0.23, 0.23))
	_grave_glow = _make_pulse("GraveArrival", GRAVE_GLOW, Vector2(0.102, 0.066))


func show_hit(point: Vector3, tint: Color, heavy: bool) -> void:
	_pulse(_hit_ring, point + Vector3.UP * 0.012, tint, 0.38, 1.16 if heavy else 0.88)


func send_to_grave(card: Node3D, grave: Vector3, variant: int, arrival_sound: Callable) -> void:
	var clip := GRAVE_TRANSFERS.get_animation(StringName("grave_%d" % variant))
	var home := card.transform
	var source := card.position
	var yaw := card.rotation.y
	# Retarget the extracted offsets between the selected card and the grave.
	var across := (source - grave).slide(Vector3.UP) * 0.80
	var entry := _transfer_position(TRANSFER_START, clip, grave, across)
	var approach := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	approach.tween_property(card, "position", entry, TRANSFER_START)
	approach.tween_property(card, "rotation", Vector3(LIFT_PITCH, yaw, 0), TRANSFER_START)
	await approach.finished

	var transfer := create_tween().set_parallel()
	transfer.tween_method(_apply_transfer.bind(card, clip, grave, across, yaw), TRANSFER_START, clip.length,
		clip.length - TRANSFER_START)
	transfer.tween_callback(_show_grave_arrival.bind(grave, arrival_sound)).set_delay(GRAVE_ARRIVAL - TRANSFER_START)
	await transfer.finished
	card.hide()
	card.transform = home


func _apply_transfer(time: float, card: Node3D, clip: Animation, grave: Vector3, across: Vector3, yaw: float) -> void:
	card.position = _transfer_position(time, clip, grave, across)
	var pitch := LIFT_PITCH - deg_to_rad(clip.bezier_track_interpolate(2, time))
	var roll := deg_to_rad(clip.bezier_track_interpolate(3, time))
	var size := clip.bezier_track_interpolate(4, time)
	var rotation_basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.UP, roll)
	card.basis = rotation_basis.scaled(Vector3.ONE * size)


func _transfer_position(time: float, clip: Animation, grave: Vector3, across: Vector3) -> Vector3:
	return grave + across * clip.bezier_track_interpolate(0, time) \
		+ Vector3.UP * clip.bezier_track_interpolate(1, time)


func _show_grave_arrival(point: Vector3, arrival_sound: Callable) -> void:
	arrival_sound.call()
	_pulse(_grave_glow, point, Color(1.0, 0.87, 0.52, 0.83), 0.40, 1.0)


func _make_pulse(node_name: String, texture: Texture2D, size: Vector2) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_texture = texture
	material.render_priority = 14
	var pulse := MeshInstance3D.new()
	pulse.name = node_name
	pulse.mesh = mesh
	pulse.material_override = material
	pulse.rotation_degrees.x = -90.0
	pulse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pulse.hide()
	add_child(pulse)
	return pulse


func _pulse(pulse: MeshInstance3D, point: Vector3, tint: Color, duration: float, end_scale: float) -> void:
	var material := pulse.material_override as StandardMaterial3D
	material.albedo_color = tint
	pulse.position = point
	pulse.scale = Vector3.ONE * 0.36
	pulse.show()
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(pulse, "scale", Vector3.ONE * end_scale, duration)
	tween.tween_property(material, "albedo_color:a", 0.0, duration).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(pulse.hide)
