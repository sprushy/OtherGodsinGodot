extends SceneTree

const MAIN_SCENE := preload("res://scenes/mainfork.tscn")
const EnHeduAnnaScript = preload("res://scripts/cards/Creatures/EnHeduAnna.gd")

func _assert_state(condition: bool, message: String) -> void:
	if condition:
		return
	push_error(message)
	quit(1)

func _initialize() -> void:
	call_deferred("_run_probe")

func _run_probe() -> void:
	var scene: Node = MAIN_SCENE.instantiate()
	root.add_child(scene)

	var card_test: CardTestGame = scene.get_node("Control/GameContainer/CardTest")
	await card_test.start_game()
	await process_frame
	await process_frame

	var game_manager: GameManager = card_test.game_manager
	var player1: Player = card_test.player1
	var god: Card = player1.god_zone.cards[0]

	var en_hedu: EnHeduAnnaScript = EnHeduAnnaScript.new()
	card_test._place_test_board_card(player1, player1.frontline_zones[2], en_hedu, Card.CreatureMode.DEFENSIVE)

	player1.mana = 5
	en_hedu.on_friendly_god_power_activated(game_manager, god, null)
	_assert_state(en_hedu.can_activate(game_manager), "En-hedu-anna should be able to activate Exaltation after a friendly god power activation.")

	var mana_before: int = player1.mana
	en_hedu.activate(game_manager)
	_assert_state(player1.mana == mana_before - EnHeduAnnaScript.EXALTATION_COST, "Exaltation should spend its mana cost.")
	_assert_state(en_hedu.get_effective_resilience() == 12 + 7, "Exaltation should grant +7 Resilience.")
	_assert_state(en_hedu.get_effective_strength() == 12 + 7, "Exaltation should grant +7 Strength.")
	_assert_state(en_hedu.get_effective_speed() == 1 + 1, "Exaltation should grant +1 Speed.")
	_assert_state(en_hedu.has_status_effect(EnHeduAnnaScript.EXALTATION_GUARD_STATUS), "En-hedu-anna should gain its Exaltation guard status.")
	_assert_state(not en_hedu.can_activate(game_manager), "En-hedu-anna should not be able to activate Exaltation twice in one turn.")

	game_manager.end_turn()
	game_manager.end_turn()
	_assert_state(not en_hedu.has_status_effect(EnHeduAnnaScript.EXALTATION_GUARD_STATUS), "Exaltation guard should expire at the next upkeep.")

	scene.queue_free()
	print("en_hedu_anna_probe: PASS")
	quit()
