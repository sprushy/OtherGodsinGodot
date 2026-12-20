extends SubViewportContainer

signal back_requested


func _ready() -> void:
	$Viewport/ForestCompactField/OGDuelScenario.back_requested.connect(back_requested.emit)
