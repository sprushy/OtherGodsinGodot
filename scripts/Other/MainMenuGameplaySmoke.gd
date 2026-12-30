extends Node

const HEADLESS_MATCH_SERVER_PATH := "res://scripts/server/HeadlessMatchServer.gd"
const PRACTICE_AUTOFILL_DECK_FACTORY_PATH := "res://scripts/server/PracticeAutofillDeckFactory.gd"
const PRACTICE_FUZZ_BOT_PATH := "res://scripts/bots/PracticeFuzzPlayerBot.gd"
const BOT_GAME_INPUT_PATH := "res://scripts/bots/BotGameInput.gd"
const MatchSessionScript = preload("res://scripts/server/MatchSession.gd")

var _menu: Control
var _smoke_config: Dictionary

func run(role: String, smoke_config: Dictionary) -> void:
	_menu = get_parent() as Control
	_smoke_config = smoke_config
	match role:
		"practice_thor":
			await _run_practice_thor_smoke()
		"habrok_network_host", "habrok_network_client", "hringhorni_network_host", "hringhorni_network_client":
			await _run_card_network_smoke(role)
		"practice_thor_summon":
			await _run_practice_thor_summon_smoke()
		"practice_thor_intercept":
			await _run_practice_thor_intercept_smoke()
		"practice_thor_divine_lightning":
			await _run_practice_thor_divine_lightning_smoke()
		"practice_thor_byggvir":
			await _run_practice_thor_byggvir_smoke()
		"practice_thor_fuzz":
			await _run_practice_thor_fuzz_smoke()
		"ranked_timeout_upkeep":
			await _run_ranked_timeout_upkeep_smoke()
		"card_test_turn2":
			await _run_card_test_turn2_smoke()
		"card_test_occult_singularity":
			await _run_card_test_occult_singularity_smoke()
		"card_test_gala_tura":
			await _run_card_test_gala_tura_smoke()
		"card_test_saving_grace_baldr":
			await _run_card_test_saving_grace_baldr_smoke()
		"card_test_power_gate":
			await _run_card_test_power_gate_smoke()
		"card_test_draug_revenant":
			await _run_card_test_draug_revenant_smoke()
	# The smoke shutdown is deferred, so the embedded matches still exist here.
	_trace_board_presentation()

## A run launched with the legacy board unmounted (CombatMockGame's
## FOREST_HEADLESS_SMOKE_ENV) is meant to cover the match controller without
## that board. Record what each match presented so a run that silently fell
## back to the legacy board is visible in the trace.
func _trace_board_presentation() -> void:
	for node_name in _menu._get_embedded_game_node_names():
		var game: Node = _menu.get_node_or_null("GameContainer/" + node_name)
		if game == null or not is_instance_valid(game) or game.get("match_manager") == null:
			continue
		var presented := "forest_unmounted" if bool(game.get("_legacy_board_detached")) else "legacy"
		_menu._write_smoke_trace("board_presentation:%s:%s" % [node_name, presented])

func _run_card_network_smoke(role: String) -> void:
	var is_host := role.ends_with("_host")
	var test_hringhorni := role.begins_with("hringhorni_")
	var port := int(_smoke_config.get("match_port", 12345))
	var confirm := not bool(_smoke_config.get("habrok_decline", false))
	var match_id := "habrok-network-smoke"
	var human_session := "habrok-smoke-player"
	var human_token := "habrok-smoke-token"
	if is_host:
		var bot_session := "habrok-smoke-bot"
		var server_script := load(HEADLESS_MATCH_SERVER_PATH) as Script
		if server_script == null:
			_menu._fail_smoke_if_enabled("habrok_network_server_script_unavailable")
			return
		var server := server_script.new() as Node
		get_tree().root.add_child(server)
		if server.start_from_config({
			"match_id": match_id,
			"match_port": port,
			"server_mode": MatchSessionScript.SERVER_MODE_DEDICATED_HEADLESS,
			"is_ranked": false,
			"player_session_ids": [bot_session, human_session],
			"player_identity_by_session": {bot_session: {"is_bot": true}},
			"player_match_tokens": {human_session: human_token},
			"player_decks_by_session": {
				bot_session: {"cards": {"Thor": 1, "Brown Bear": 12}, "is_purpose_deck": true},
				human_session: {"cards": {"Thor": 1, "Brown Bear": 12}, "is_purpose_deck": true},
			},
		}) != OK:
			_menu._fail_smoke_if_enabled("habrok_network_server_start_failed")
			return
		var rules: GameManager = server.game_manager
		var bot_player := rules.players[0]
		var human_player := rules.players[1]
		rules.current_player = bot_player
		rules.other_player = human_player
		bot_player.is_turn_player = true
		human_player.is_turn_player = false
		var bear := BrownBear.new()
		bear.card_owner = bot_player
		var bear_zone: Zone = bot_player.frontline_zones[0]
		bear_zone.add_card(bear)
		if test_hringhorni:
			await _run_hringhorni_network_host(server, human_player, bear)
			return
		var habrok := HabrokParagonOfHawks.new()
		habrok.card_owner = human_player
		var habrok_zone: Zone = human_player.reserve_zones[0]
		habrok_zone.add_card(habrok)
		_menu._write_smoke_trace("habrok_network:server_ready")
		if not await _wait_for_practice_thor_smoke_condition_seconds(func() -> bool:
			return rules.current_player == human_player and rules.turn_number >= 2 \
				and habrok.current_zone == (human_player.hand_zone if confirm else habrok_zone) \
				and bear.current_zone == (bot_player.graveyard_zone if confirm else bear_zone)
		, 45.0):
			_menu._fail_smoke_if_enabled("habrok_network_server_did_not_resolve turn=%d feedback=%s" % [
				rules.turn_number, server.match_manager.last_move_failed_reason,
			])
			return
		_menu._write_smoke_trace("habrok_network:server_resolved_breakout_and_advanced")
		await get_tree().create_timer(1.0).timeout
		_menu._finish_smoke_if_enabled("PASS:habrok_network_host")
		return

	var client = _menu._show_embedded_game("MockGame")
	_menu.show_game()
	await client.start_game(false, true, "127.0.0.1", port, {
		"match_id": match_id, "session_id": human_session, "match_token": human_token,
		"server_mode": MatchSessionScript.SERVER_MODE_DEDICATED_HEADLESS,
	})
	if test_hringhorni:
		await _run_hringhorni_network_client(client)
		return
	if not await _wait_for_practice_thor_smoke_condition_seconds(func() -> bool:
		return client.game_input is NetworkedGameInput \
			and client.get("_pending_habrok_breakout") is HabrokParagonOfHawks \
			and is_instance_valid(client.get("_habrok_breakout_prompt_panel"))
	, 20.0):
		_menu._fail_smoke_if_enabled("habrok_network_client_prompt_missing")
		return
	_menu._write_smoke_trace("habrok_network:client_received_breakout_prompt")
	client._resolve_habrok_breakout_prompt(confirm)
	if not await _wait_for_practice_thor_smoke_condition_seconds(func() -> bool:
		var rules: GameManager = client.game_manager
		var human_player := rules.players[1]
		if rules.current_player != human_player or rules.turn_number < 2:
			return false
		if confirm:
			return _find_smoke_hand_card_by_name(human_player, "Habrok, Paragon of Hawks") != null \
				and not rules.players[0].graveyard_zone.cards.is_empty()
		return not human_player.reserve_zones[0].cards.is_empty() \
			and human_player.reserve_zones[0].cards[0] is HabrokParagonOfHawks \
			and rules.players[0].graveyard_zone.cards.is_empty()
	, 10.0):
		_menu._fail_smoke_if_enabled("habrok_network_client_did_not_receive_resolved_state")
		return
	_menu._finish_smoke_if_enabled("PASS:habrok_network_client")

func _run_hringhorni_network_host(server: Node, player: Player, attacker: Card) -> void:
	var rules: GameManager = server.game_manager
	rules.turn_number = 1
	attacker.creature_mode = Card.CreatureMode.AGGRESSIVE
	var warrior := HariiWarrior.new()
	warrior.card_owner = player
	warrior.creature_mode = Card.CreatureMode.DEFENSIVE
	player.frontline_zones[0].add_card(warrior)
	var charm := Hringhorni.new()
	charm.card_owner = player
	charm.is_prepared = true
	charm.is_face_down = true
	player.reserve_zones[0].add_card(charm)
	rules.prepared_charms[charm] = rules.turn_number
	var sap := Sap.new()
	sap.card_owner = player
	sap.is_prepared = true
	sap.is_face_down = true
	player.reserve_zones[1].add_card(sap)
	rules.prepared_hexes[sap] = rules.turn_number
	player.gain_mana(sap.mana_cost, false)
	var recruit := Berserker.new()
	recruit.card_owner = player
	player.deck_zone.add_card(recruit)
	_menu._write_smoke_trace("hringhorni_network:server_ready")
	if not await _wait_for_practice_thor_smoke_condition_seconds(func() -> bool:
		return warrior.current_zone == player.graveyard_zone \
			and charm.current_zone == player.graveyard_zone \
			and recruit.current_zone != null and recruit.current_zone.is_board_zone() \
			and rules.action_stack.is_empty()
	, 55.0):
		_menu._fail_smoke_if_enabled("hringhorni_network_server_unresolved turn=%d warrior=%s charm=%s feedback=%s" % [
			rules.turn_number, warrior.current_zone.zone_type, charm.current_zone.zone_type,
			server.match_manager.last_move_failed_reason,
		])
		return
	_menu._write_smoke_trace("hringhorni_network:server_recruited_berserker")
	await get_tree().create_timer(1.0).timeout
	_menu._finish_smoke_if_enabled("PASS:hringhorni_network_host")

func _run_hringhorni_network_client(client) -> void:
	client._set_priority_auto_mode("play", true, true)
	if not await _wait_for_practice_thor_smoke_condition_seconds(func() -> bool:
		var rules: GameManager = client.game_manager
		var action := rules.get_top_live_stack_action()
		var cards: Array[Card] = rules.players[1].reserve_zones[0].cards
		if not client._is_priority_prompt_visible() or action == null:
			return false
		if action.event_name == "frontline_entry":
			client._on_priority_pass_pressed()
			return false
		return action.event_name == "destroyed" and action.card is HariiWarrior \
			and not cards.is_empty() and cards[0] is Hringhorni \
			and client._is_card_usable_for_priority(cards[0])
	, 25.0):
		_menu._fail_smoke_if_enabled("hringhorni_network_client_priority_missing")
		return
	var player: Player = client.game_manager.players[1]
	_menu._write_smoke_trace("hringhorni_network:client_received_destruction_priority")
	client._on_board_card_pressed(player.reserve_zones[0].cards[0])
	var select_card: Callable = client.get("_overlay_card_selected")
	var recruit: Card = null
	for card in player.deck_zone.cards:
		if card is Berserker:
			recruit = card
			break
	if not select_card.is_valid() or recruit == null:
		_menu._fail_smoke_if_enabled("hringhorni_network_client_picker_missing")
		return
	_menu._write_smoke_trace("hringhorni_network:client_opened_deck_picker")
	select_card.call(recruit)
	if not await _wait_for_practice_thor_smoke_condition_seconds(func() -> bool:
		var rules: GameManager = client.game_manager
		var action := rules.get_top_live_stack_action()
		var cards: Array[Card] = rules.players[1].reserve_zones[1].cards
		if not client._is_priority_prompt_visible() or action == null:
			return false
		if action.event_name == "summon":
			client._on_priority_pass_pressed()
			return false
		return action.event_name == "frontline_entry" and action.card != null and action.card.uid == recruit.uid \
			and not cards.is_empty() and cards[0] is Sap and client._is_card_usable_for_priority(cards[0])
	, 12.0):
		_menu._fail_smoke_if_enabled("hringhorni_network_client_sap_priority_missing")
		return
	client._set_priority_auto_mode("play", true, true)
	await get_tree().process_frame
	if not client._is_priority_prompt_visible() or client.get("_priority_prompt_idle_deadline_msec") != 0:
		_menu._fail_smoke_if_enabled("hringhorni_network_client_play_passed_sap_priority")
		return
	_menu._write_smoke_trace("hringhorni_network:play_kept_sap_priority")
	client._set_priority_auto_mode("fast_forward", true, true)
	if not await _wait_for_practice_thor_smoke_condition_seconds(func() -> bool:
		var rules: GameManager = client.game_manager
		var resolved := rules.get_card_by_uid(recruit.uid)
		return resolved != null and resolved.current_zone != null and resolved.current_zone.is_board_zone() \
			and rules.action_stack.is_empty()
	, 12.0):
		_menu._fail_smoke_if_enabled("hringhorni_network_client_fast_forward_did_not_pass")
		return
	_menu._write_smoke_trace("hringhorni_network:fast_forward_passed_sap_priority")
	_menu._finish_smoke_if_enabled("PASS:hringhorni_network_client")

func _run_practice_thor_smoke() -> void:
	var practice_game = _menu._show_embedded_game("PracticeThor")
	if practice_game == null:
		_complete_practice_thor_smoke(false, "practice_thor_missing")
		return
	_menu.show_game()
	practice_game.set_player_practice_deck({})
	await practice_game.start_game(false, false, "127.0.0.1", 12345, {
		"player_names": ["Practice Player", "Thor"],
	})
	await get_tree().process_frame
	await get_tree().process_frame

	var setup_error := _get_practice_thor_smoke_setup_error(practice_game)
	if not setup_error.is_empty():
		_complete_practice_thor_smoke(false, setup_error)
		return
	if practice_game.player1.player_name != "Practice Player" \
			or practice_game._get_player_display_name_for_index(0) != "Practice Player" \
			or practice_game._get_player_display_name_for_index(1) != "Thor":
		_complete_practice_thor_smoke(false, "practice_thor_player_names_not_preserved")
		return

	var player_one_mana_before_draw: int = practice_game.player1.mana
	var inspect_click := InputEventMouseButton.new()
	inspect_click.button_index = MOUSE_BUTTON_RIGHT
	inspect_click.pressed = true
	practice_game.draw_button.gui_input.emit(inspect_click)
	if practice_game._deck_overlay_zone != practice_game.player1.deck_zone \
			or practice_game.game_manager.has_resolved_turn_upkeep():
		_complete_practice_thor_smoke(false, "practice_thor_upkeep_deck_inspection_failed")
		return
	practice_game._dismiss_zone_overlay()
	practice_game.draw_button.pressed.emit()
	if not await _wait_for_practice_thor_smoke_condition(
		func() -> bool:
			return practice_game.game_manager.current_player == practice_game.player1 \
				and practice_game.game_manager.has_resolved_turn_upkeep() \
				and practice_game.game_manager.action_stack.is_empty(),
		180
	):
		_complete_practice_thor_smoke(false, "practice_thor_player_one_upkeep_timeout")
		return

	if practice_game.player1.mana != player_one_mana_before_draw:
		_complete_practice_thor_smoke(false, "practice_thor_draw_choice_must_not_add_mana")
		return
	var player_one_mana_before_next_upkeep: int = practice_game.player1.mana
	if not practice_game.game_input.submit_action({type = "end_turn", discard_uids = []}):
		_complete_practice_thor_smoke(false, "practice_thor_end_turn_failed")
		return
	if not await _wait_for_practice_thor_smoke_condition(
		func() -> bool:
			return practice_game.game_manager.current_player == practice_game.player1 \
				and practice_game.game_manager.turn_number >= 3 \
				and practice_game.game_manager.action_stack.is_empty(),
		900
	):
		_complete_practice_thor_smoke(false, "practice_thor_turn_timeout")
		return

	var bot_board_count := _count_cards_in_zones(practice_game.player2.frontline_zones + practice_game.player2.reserve_zones)
	if bot_board_count <= 0 and practice_game.player1.followers >= 100:
		_complete_practice_thor_smoke(false, "practice_thor_no_bot_progress")
		return

	if practice_game.game_manager.has_resolved_turn_upkeep() \
			or practice_game.player1.mana != player_one_mana_before_next_upkeep + 1:
		_complete_practice_thor_smoke(false, "practice_thor_automatic_mana_not_granted_before_choice")
		return
	var player_one_mana_before_choice: int = practice_game.player1.mana
	if not practice_game.game_input.submit_action({type = "upkeep_choice", choice = "mana"}):
		_complete_practice_thor_smoke(false, "practice_thor_turn3_mana_choice_failed")
		return
	if practice_game.player1.mana != player_one_mana_before_choice + 4:
		_complete_practice_thor_smoke(false, "practice_thor_mana_choice_must_add_only_four")
		return

	_complete_practice_thor_smoke(true, "practice_thor")

func _get_practice_thor_smoke_setup_error(practice_game) -> String:
	if practice_game == null:
		return "practice_thor_missing"
	if practice_game.player2 == null or practice_game.player1 == null:
		return "practice_thor_players_missing"
	if practice_game.player2.player_name != "Thor":
		return "practice_thor_wrong_name"
	if practice_game.match_manager == null:
		return "practice_thor_match_manager_missing"
	if practice_game.network_manager == null or not bool(practice_game.network_manager.get("is_server")):
		return "practice_thor_not_server"
	if not _practice_thor_has_bot(practice_game):
		return "practice_thor_bot_missing"
	if practice_game.player2.god_zone.cards.size() != 1 or not (practice_game.player2.god_zone.cards[0] is Thor):
		return "practice_thor_wrong_god"
	if practice_game.game_manager.current_player != practice_game.player1:
		return "practice_thor_wrong_start_player"
	if practice_game.game_manager.has_resolved_turn_upkeep():
		return "practice_thor_upkeep_already_resolved"
	if practice_game.player2.mana != 2:
		return "practice_thor_wrong_starting_mana"
	var regular_zones := [practice_game.player2.hand_zone, practice_game.player2.deck_zone]
	if _count_cards_of_type_in_zones(regular_zones, EnkiLordOfEridu) != 2:
		return "practice_thor_wrong_enki_count"
	if _count_cards_of_type_in_zones(regular_zones, MeadOfPoetry) != 1:
		return "practice_thor_wrong_mead_count"
	if _count_cards_of_type_in_zones(regular_zones, HariiWarrior) != 3:
		return "practice_thor_wrong_harii_count"
	if _count_cards_of_type_in_zones(regular_zones, BrownBear) != 3:
		return "practice_thor_wrong_brown_bear_count"
	if _count_cards_of_type_in_zones(regular_zones, FallOfTheMighty) != 3:
		return "practice_thor_wrong_fall_count"
	if _count_cards_of_type_in_zones(regular_zones, VoidShield) != 3:
		return "practice_thor_wrong_void_shield_count"
	if _count_cards_of_type_in_zones(regular_zones, DivineLightning) != 3:
		return "practice_thor_wrong_divine_lightning_count"
	if _count_cards_of_type_in_zones(regular_zones, VisionOfOdin) != 2:
		return "practice_thor_wrong_vision_count"
	if _count_cards_of_type_in_zones(regular_zones, Askelladen) != 2:
		return "practice_thor_wrong_askelladen_count"
	return ""

func _get_practice_thor_bot(practice_game) -> Variant:
	if practice_game == null:
		return null
	if practice_game.has_method("get_thor_bot"):
		return practice_game.call("get_thor_bot")
	return practice_game.get("_thor_bot")

func _practice_thor_has_bot(practice_game) -> bool:
	if practice_game == null:
		return false
	if practice_game.has_method("has_thor_bot"):
		return bool(practice_game.call("has_thor_bot"))
	return practice_game.get("_thor_bot") != null

func _count_cards_in_zones(zones: Array) -> int:
	var count := 0
	for zone in zones:
		if zone != null:
			count += zone.cards.size()
	return count

func _count_cards_of_type_in_zones(zones: Array, script_type, prepared_only: bool = false) -> int:
	var count := 0
	for zone in zones:
		if zone == null:
			continue
		for card in zone.cards:
			if prepared_only and not card.is_prepared:
				continue
			if is_instance_of(card, script_type):
				count += 1
	return count

func _wait_for_practice_thor_smoke_condition(predicate: Callable, max_frames: int) -> bool:
	for _frame in range(max_frames):
		if predicate.call():
			return true
		await get_tree().process_frame
	return false

func _wait_for_practice_thor_smoke_condition_seconds(predicate: Callable, timeout_seconds: float) -> bool:
	var deadline_msec := Time.get_ticks_msec() + int(timeout_seconds * 1000.0)
	while Time.get_ticks_msec() < deadline_msec:
		if predicate.call():
			return true
		await get_tree().process_frame
	return bool(predicate.call())

func _resolve_practice_thor_smoke_player_prompts(practice_game) -> void:
	if practice_game == null:
		return
	var pending_card = practice_game.get("_pending_resurrection_card")
	if pending_card != null:
		practice_game._submit_resurrection_choice(pending_card, false)
		return
	if practice_game.get("_pending_blessed_knights") != null:
		practice_game._resolve_blessed_knights_impact("creature_abilities")
		return
	practice_game._submit_visible_intercept_choice("")

func _complete_practice_thor_smoke(success: bool, message: String) -> void:
	if success:
		_menu._finish_smoke_if_enabled("PASS:%s" % message)
	else:
		_menu._fail_smoke_if_enabled(message)

func _run_practice_thor_summon_smoke() -> void:
	_menu._write_smoke_trace("practice_thor_summon:start")
	var practice_game = _menu._show_embedded_game("PracticeThor")
	if practice_game == null:
		_menu._fail_smoke_if_enabled("practice_thor_summon_missing")
		return
	_menu.show_game()
	practice_game.set_player_practice_deck({})
	await practice_game.start_game()
	await get_tree().process_frame
	await get_tree().process_frame
	_menu._write_smoke_trace("practice_thor_summon:started_game")

	var setup_error := _get_practice_thor_smoke_setup_error(practice_game)
	if not setup_error.is_empty():
		_menu._fail_smoke_if_enabled("practice_thor_summon_setup_%s" % setup_error)
		return
	_menu._write_smoke_trace("practice_thor_summon:setup_ok")
	practice_game._set_priority_auto_mode("play", false, true, false)
	if bool(practice_game.get("_priority_auto_mode_visual_active")):
		_menu._fail_smoke_if_enabled("practice_thor_summon_auto_pass_started_on")
		return
	_menu._write_smoke_trace("practice_thor_summon:auto_pass_initially_off")
	practice_game._set_priority_auto_mode("play", false, true, true)
	_menu._write_smoke_trace("practice_thor_summon:auto_pass_enabled")

	if not practice_game.game_input.submit_action({type = "upkeep_choice", choice = "draw"}):
		_menu._fail_smoke_if_enabled("practice_thor_summon_upkeep_choice_failed")
		return
	if not await _wait_for_practice_thor_smoke_condition(
		func() -> bool:
			return practice_game.game_manager.current_player == practice_game.player1 \
				and practice_game.game_manager.has_resolved_turn_upkeep() \
				and practice_game.game_manager.action_stack.is_empty(),
		180
	):
		_menu._fail_smoke_if_enabled("practice_thor_summon_player_one_upkeep_timeout")
		return
	_menu._write_smoke_trace("practice_thor_summon:turn1_upkeep_ok")

	if not practice_game.game_input.submit_action({type = "end_turn", discard_uids = []}):
		_menu._fail_smoke_if_enabled("practice_thor_summon_end_turn_failed")
		return
	if not await _wait_for_practice_thor_smoke_condition_seconds(
		func() -> bool:
			_resolve_practice_thor_smoke_player_prompts(practice_game)
			return practice_game.game_manager.current_player == practice_game.player1 \
				and practice_game.game_manager.turn_number >= 3 \
				and practice_game.game_manager.action_stack.is_empty(),
		10.0
	):
		var top_action: CardAction = practice_game.game_manager.action_stack.back() if not practice_game.game_manager.action_stack.is_empty() else null
		var pending_prompt_types: Array[String] = []
		var pending_interactions = practice_game.match_manager.get("_pending_ui_interactions")
		if pending_interactions is Array:
			for entry in pending_interactions:
				if entry is Dictionary:
					pending_prompt_types.append(str((entry as Dictionary).get("type", "")))
		var thor_bot: Variant = _get_practice_thor_bot(practice_game)
		_menu._fail_smoke_if_enabled("practice_thor_summon_turn_timeout turn=%d current=%d priority=%d stack=%d top=%s resolving=%d pending_resolution=%s pending_ui=%s targeting=%s bot_step=%s bot_retry=%s label=%s" % [
			practice_game.game_manager.turn_number,
			practice_game.game_manager.players.find(practice_game.game_manager.current_player),
			practice_game.game_manager.players.find(practice_game.game_manager.priority_player),
			practice_game.game_manager.action_stack.size(),
			("%s:%s" % [str(top_action.type), str(top_action.event_name)]) if top_action != null else "none",
			practice_game.game_manager.resolving_stack_actions.size(),
			str(practice_game.match_manager.is_authoritative_stack_resolution_pending()),
			",".join(pending_prompt_types),
			str(practice_game.match_manager.is_targeting_active()),
			str(thor_bot.get("_step_queued") if thor_bot != null else false),
			str(thor_bot.get("_retry_poll_queued") if thor_bot != null else false),
			str(practice_game.action_label.text).replace("\n", " "),
		])
		return
	_menu._write_smoke_trace("practice_thor_summon:turn3_entry_ok")

	if not practice_game.game_input.submit_action({type = "upkeep_choice", choice = "mana"}):
		_menu._fail_smoke_if_enabled("practice_thor_summon_turn3_upkeep_choice_failed")
		return
	if not await _wait_for_practice_thor_smoke_condition(
		func() -> bool:
			return practice_game.game_manager.current_player == practice_game.player1 \
				and practice_game.game_manager.turn_number >= 3 \
				and practice_game.game_manager.has_resolved_turn_upkeep() \
				and practice_game.game_manager.action_stack.is_empty(),
		240
	):
		_menu._fail_smoke_if_enabled("practice_thor_summon_turn3_upkeep_timeout")
		return
	_menu._write_smoke_trace("practice_thor_summon:turn3_upkeep_ok mana=%d hand=%s" % [
		practice_game.player1.mana,
		_describe_smoke_hand(practice_game.player1),
	])

	var summon_zone: Zone = _find_first_open_smoke_summon_zone(practice_game.player1)
	var summon_card := _find_smoke_hand_card_by_name(practice_game.player1, "Blessed Knights") as BlessedKnights
	if summon_zone != null and summon_card == null:
		summon_card = BlessedKnights.new()
		summon_card.card_owner = practice_game.player1
		practice_game.player1.hand_zone.add_card(summon_card)
	if summon_zone == null or not practice_game.game_manager.can_play_card(practice_game.player1, summon_card, summon_zone):
		_menu._fail_smoke_if_enabled("practice_thor_summon_no_playable_creature hand=%s mana=%d" % [
			_describe_smoke_hand(practice_game.player1),
			practice_game.player1.mana,
		])
		return
	_menu._write_smoke_trace("practice_thor_summon:selected card=%s zone=%d mana=%d" % [
		summon_card.card_name,
		summon_zone.zone_index,
		practice_game.player1.mana,
	])

	if not practice_game.game_input.submit_action({
		type = "play_creature",
		card_uid = summon_card.uid,
		player_index = practice_game.game_manager.players.find(practice_game.player1),
		zone_type = summon_zone.zone_type,
		zone_index = summon_zone.zone_index,
		mode = Card.CreatureMode.AGGRESSIVE,
		stealth = false,
		sacrifice_uids = [],
		altar_void_uids = [],
	}):
		_menu._fail_smoke_if_enabled("practice_thor_summon_submit_failed card=%s hand=%s mana=%d" % [
			summon_card.card_name,
			_describe_smoke_hand(practice_game.player1),
			practice_game.player1.mana,
		])
		return
	_menu._write_smoke_trace("practice_thor_summon:submitted card=%s zone=%d" % [
		summon_card.card_name,
		summon_zone.zone_index,
	])

	if not await _wait_for_practice_thor_smoke_condition_seconds(
		func() -> bool:
			_resolve_practice_thor_smoke_player_prompts(practice_game)
			return summon_card.current_zone == summon_zone \
				and practice_game.game_manager.current_player == practice_game.player1 \
				and practice_game.game_manager.action_stack.is_empty() \
				and not practice_game._stack_resolution_paused \
				and not practice_game._executing_stack_action,
		10.0
	):
		var top_action: CardAction = practice_game.game_manager.action_stack.back() if not practice_game.game_manager.action_stack.is_empty() else null
		var top_label := "none"
		if top_action != null:
			top_label = "%s:%s" % [str(top_action.type), str(top_action.event_name)]
		_menu._fail_smoke_if_enabled("practice_thor_summon_stalled card=%s zone=%d stack=%d top=%s paused=%s executing=%s label=%s" % [
			summon_card.card_name,
			summon_zone.zone_index,
			practice_game.game_manager.action_stack.size(),
			top_label,
			str(practice_game._stack_resolution_paused),
			str(practice_game._executing_stack_action),
			str(practice_game.action_label.text).replace("\n", " "),
		])
		return

	var ward := summon_card.get_status_effect(BlessedKnights.BLESSED_WARD_STATUS)
	if ward.get("ward_kind") != "creature_abilities":
		_menu._fail_smoke_if_enabled("practice_thor_summon_blessed_ward_missing")
		return
	_menu._write_smoke_trace("practice_thor_summon:blessed_ward_applied")

	if not practice_game.game_input.submit_action({type = "end_turn", discard_uids = []}):
		_menu._fail_smoke_if_enabled("practice_thor_summon_auto_pass_end_turn_failed")
		return
	_menu._write_smoke_trace("practice_thor_summon:auto_pass_end_turn_submitted")
	if not await _wait_for_practice_thor_smoke_condition_seconds(
		func() -> bool:
			_resolve_practice_thor_smoke_player_prompts(practice_game)
			return practice_game.game_manager.current_player == practice_game.player1 \
				and practice_game.game_manager.turn_number >= 5 \
				and practice_game.game_manager.action_stack.is_empty(),
		15.0
	):
		var top_action: CardAction = practice_game.game_manager.action_stack.back() if not practice_game.game_manager.action_stack.is_empty() else null
		var pending_prompt_types: Array[String] = []
		var pending_interactions = practice_game.match_manager.get("_pending_ui_interactions")
		if pending_interactions is Array:
			for entry in pending_interactions:
				if entry is Dictionary:
					pending_prompt_types.append(str((entry as Dictionary).get("type", "")))
		var thor_bot: Variant = _get_practice_thor_bot(practice_game)
		_menu._fail_smoke_if_enabled("practice_thor_summon_auto_pass_turn_timeout turn=%d current=%d priority=%d stack=%d top=%s resolving=%d pending_resolution=%s pending_ui=%s targeting=%s bot_step=%s bot_retry=%s label=%s" % [
			practice_game.game_manager.turn_number,
			practice_game.game_manager.players.find(practice_game.game_manager.current_player),
			practice_game.game_manager.players.find(practice_game.game_manager.priority_player),
			practice_game.game_manager.action_stack.size(),
			("%s:%s" % [str(top_action.type), str(top_action.event_name)]) if top_action != null else "none",
			practice_game.game_manager.resolving_stack_actions.size(),
			str(practice_game.match_manager.is_authoritative_stack_resolution_pending()),
			",".join(pending_prompt_types),
			str(practice_game.match_manager.is_targeting_active()),
			str(thor_bot.get("_step_queued") if thor_bot != null else false),
			str(thor_bot.get("_retry_poll_queued") if thor_bot != null else false),
			str(practice_game.action_label.text).replace("\n", " "),
		])
		return

	_menu._finish_smoke_if_enabled("PASS:practice_thor_summon")

func _run_practice_thor_intercept_smoke() -> void:
	_menu._write_smoke_trace("practice_thor_intercept:start")
	var practice_game = _menu._show_embedded_game("PracticeThor")
	if practice_game == null:
		_menu._fail_smoke_if_enabled("practice_thor_intercept_missing")
		return
	_menu.show_game()
	practice_game.set_player_practice_deck({})
	await practice_game.start_game()
	await get_tree().process_frame
	await get_tree().process_frame
	_menu._write_smoke_trace("practice_thor_intercept:started_game")

	var setup_error := _get_practice_thor_smoke_setup_error(practice_game)
	if not setup_error.is_empty():
		_menu._fail_smoke_if_enabled("practice_thor_intercept_setup_%s" % setup_error)
		return
	practice_game._shutdown_thor_bot()

	if not practice_game.game_input.submit_action({type = "upkeep_choice", choice = "draw"}):
		_menu._fail_smoke_if_enabled("practice_thor_intercept_upkeep_choice_failed")
		return
	if not await _wait_for_practice_thor_smoke_condition(
		func() -> bool:
			return practice_game.game_manager.current_player == practice_game.player1 \
				and practice_game.game_manager.has_resolved_turn_upkeep() \
				and practice_game.game_manager.action_stack.is_empty(),
		180
	):
		_menu._fail_smoke_if_enabled("practice_thor_intercept_upkeep_timeout")
		return

	practice_game.game_manager.current_player = practice_game.player2
	practice_game.game_manager.turn_number = 2
	practice_game.game_manager._upkeep_started_turn = 2
	practice_game.game_manager._upkeep_resolved_turn = 2

	var attacker_zone: Zone = _find_first_open_smoke_frontline_zone(practice_game.player2)
	var interceptor_zone: Zone = _find_first_open_smoke_frontline_zone(practice_game.player1)
	if attacker_zone == null or interceptor_zone == null:
		_menu._fail_smoke_if_enabled("practice_thor_intercept_missing_frontline_zone")
		return

	var attacker := HariiWarrior.new()
	attacker.card_owner = practice_game.player2
	attacker.creature_mode = Card.CreatureMode.AGGRESSIVE
	attacker.is_sleeping = false
	attacker_zone.add_card(attacker)

	var interceptor := StoneMonkey.new()
	interceptor.card_owner = practice_game.player1
	interceptor.creature_mode = Card.CreatureMode.DEFENSIVE
	interceptor.is_sleeping = false
	interceptor_zone.add_card(interceptor)

	await get_tree().process_frame
	await get_tree().process_frame
	practice_game.update_ui()

	if not practice_game.match_manager.can_attack(attacker):
		_menu._fail_smoke_if_enabled("practice_thor_intercept_attacker_invalid:%s" % practice_game.match_manager.get_attack_invalid_reason(attacker))
		return
	if interceptor not in practice_game.match_manager._get_possible_interceptors(attacker, practice_game.player1):
		_menu._fail_smoke_if_enabled("practice_thor_intercept_no_interceptor")
		return

	practice_game.match_manager.last_move_failed_reason = ""
	practice_game.match_manager.request_attack(attacker, practice_game.player1)
	if not await _wait_for_practice_thor_smoke_condition(
		func() -> bool:
			return _is_smoke_intercept_prompt_visible(practice_game) \
				and _count_pending_smoke_prompts_of_type(practice_game.match_manager, "intercept") == 1,
		120
	):
		_menu._fail_smoke_if_enabled("practice_thor_intercept_prompt_missing reason=%s pending=%d" % [
			practice_game.match_manager.last_move_failed_reason,
			_count_pending_smoke_prompts_of_type(practice_game.match_manager, "intercept"),
		])
		return
	_menu._write_smoke_trace("practice_thor_intercept:prompt_visible")
	practice_game._sync_turn_activity_timers()
	if practice_game._move_timer_player_index != practice_game.game_manager.players.find(practice_game.player1) \
			or not practice_game._move_timer_running:
		_menu._fail_smoke_if_enabled("practice_thor_intercept_defender_clock_not_running")
		return
	var attacker_index: int = practice_game.game_manager.players.find(practice_game.player2)
	var attacker_budget: Dictionary = practice_game._move_timer_player_budgets.get(attacker_index, {})
	if attacker_budget.is_empty():
		_menu._fail_smoke_if_enabled("practice_thor_intercept_attacker_clock_not_saved")
		return
	var attacker_remaining := int(attacker_budget.get("remaining_msec", -1))
	var defender_remaining: int = practice_game._get_move_timer_remaining_msec()
	await get_tree().process_frame
	await get_tree().process_frame
	practice_game._sync_turn_activity_timers()
	if practice_game._get_move_timer_remaining_msec() >= defender_remaining \
			or int(practice_game._move_timer_player_budgets[attacker_index]["remaining_msec"]) != attacker_remaining:
		_menu._fail_smoke_if_enabled("practice_thor_intercept_clock_charged_wrong_player")
		return
	_menu._write_smoke_trace("practice_thor_intercept:defender_clock_running attacker_clock_preserved")
	var pending_intercept_prompt: Dictionary = {}
	for idx in range(practice_game.match_manager._pending_ui_interactions.size() - 1, -1, -1):
		var entry: Dictionary = practice_game.match_manager._pending_ui_interactions[idx]
		if str(entry.get("type", "")) == "intercept":
			pending_intercept_prompt = entry
			break
	var intercept_prompt_data: Dictionary = pending_intercept_prompt.get("data", {})
	if str(intercept_prompt_data.get("attacker_uid", "")) != attacker.uid:
		_menu._fail_smoke_if_enabled("practice_thor_intercept_missing_attacker_uid")
		return
	if str(intercept_prompt_data.get("target_uid", "")) != str(practice_game.game_manager.players.find(practice_game.player1)):
		_menu._fail_smoke_if_enabled("practice_thor_intercept_missing_target_uid")
		return

	var prompt_id_before_duplicate := int(pending_intercept_prompt.get("prompt_id", -1))
	var next_prompt_id_before_duplicate := int(practice_game.match_manager.get("_next_ui_interaction_id"))
	practice_game.match_manager.emit_ui_interaction_for_player(
		pending_intercept_prompt.get("player", practice_game.player1),
		"intercept",
		intercept_prompt_data
	)
	await get_tree().process_frame
	if _count_pending_smoke_prompts_of_type(practice_game.match_manager, "intercept") != 1:
		_menu._fail_smoke_if_enabled("practice_thor_intercept_duplicate_prompt_count")
		return
	var duplicate_check_prompt: Dictionary = {}
	for idx in range(practice_game.match_manager._pending_ui_interactions.size() - 1, -1, -1):
		var entry: Dictionary = practice_game.match_manager._pending_ui_interactions[idx]
		if str(entry.get("type", "")) == "intercept":
			duplicate_check_prompt = entry
			break
	if int(duplicate_check_prompt.get("prompt_id", -1)) != prompt_id_before_duplicate \
			or int(practice_game.match_manager.get("_next_ui_interaction_id")) != next_prompt_id_before_duplicate:
		_menu._fail_smoke_if_enabled("practice_thor_intercept_duplicate_prompt_reoffered")
		return
	_menu._write_smoke_trace("practice_thor_intercept:duplicate_offer_suppressed prompt_id=%d" % prompt_id_before_duplicate)

	var validation: Dictionary = practice_game.match_manager._validate_pending_ui_interaction_for_command({
		type = "intercept_decision",
		interceptor_uid = interceptor.uid,
	})
	var validation_error := str(validation.get("error", ""))
	if not validation_error.is_empty():
		var selected_uid: String = practice_game.match_manager.selected_attacker.uid if practice_game.match_manager.selected_attacker != null else "<none>"
		var pending_target = practice_game.match_manager.pending_attack_target
		var pending_target_label := "<none>"
		if pending_target is Card:
			pending_target_label = "card:%s" % (pending_target as Card).uid
		elif pending_target is Player:
			pending_target_label = "player:%d" % practice_game.game_manager.players.find(pending_target)
		_menu._fail_smoke_if_enabled("practice_thor_intercept_validation_failed:%s selected=%s pending=%s pending_ui=%s" % [
			validation_error,
			selected_uid,
			pending_target_label,
			practice_game.match_manager._get_pending_ui_debug_summary(),
		])
		return
	var prompt_id := int(validation.get("prompt_id", -1))
	if prompt_id < 0:
		_menu._fail_smoke_if_enabled("practice_thor_intercept_missing_prompt_id")
		return
	if not practice_game._try_submit_visible_interceptor_card(interceptor):
		_menu._fail_smoke_if_enabled("practice_thor_intercept_card_click_submit_failed")
		return
	if not await _wait_for_practice_thor_smoke_condition(
		func() -> bool:
			return not _is_smoke_intercept_prompt_visible(practice_game) \
				and _count_pending_smoke_prompts_of_type(practice_game.match_manager, "intercept") == 0,
		30
	):
		_menu._fail_smoke_if_enabled("practice_thor_intercept_consumption_stuck prompt_id=%d pending=%d visible=%s" % [
			prompt_id,
			_count_pending_smoke_prompts_of_type(practice_game.match_manager, "intercept"),
			str(_is_smoke_intercept_prompt_visible(practice_game)),
		])
		return
	if practice_game.game_manager.action_stack.is_empty():
		_menu._fail_smoke_if_enabled("practice_thor_intercept_no_attack_on_stack")
		return
	var attack_action: CardAction = practice_game.game_manager.action_stack.back()
	if attack_action == null or attack_action.type != CardAction.Type.ATTACK:
		_menu._fail_smoke_if_enabled("practice_thor_intercept_wrong_stack_action")
		return
	if attack_action.interceptor != interceptor:
		_menu._fail_smoke_if_enabled("practice_thor_intercept_wrong_interceptor")
		return
	_menu._write_smoke_trace("practice_thor_intercept:accepted prompt_id=%d interceptor=%s" % [prompt_id, interceptor.uid])
	if not await _wait_for_practice_thor_smoke_condition(
		func() -> bool:
			return practice_game.game_manager.action_stack.is_empty() \
				and not practice_game.match_manager.is_authoritative_stack_resolution_pending(),
		1200
	):
		var stuck_action: CardAction = practice_game.game_manager.action_stack.back() if not practice_game.game_manager.action_stack.is_empty() else null
		var stuck_summary: String = practice_game.match_manager._get_action_debug_summary(stuck_action) if stuck_action != null else "<none>"
		_menu._fail_smoke_if_enabled("practice_thor_intercept_resolution_stuck stack=%d pending=%s label=%s" % [
			practice_game.game_manager.action_stack.size(),
			str(practice_game.match_manager.is_authoritative_stack_resolution_pending()),
			str(practice_game.action_label.text).replace("\n", " ") + " action=" + stuck_summary,
		])
		return
	if not attacker.creature_major_action_used or not attacker.has_attacked_this_turn:
		_menu._fail_smoke_if_enabled("practice_thor_intercept_attacker_action_not_spent")
		return
	if interceptor.current_zone == null or not interceptor.current_zone.is_board_zone():
		_menu._fail_smoke_if_enabled("practice_thor_intercept_stone_monkey_left_board")
		return
	if _is_smoke_intercept_prompt_visible(practice_game) \
			or _count_pending_smoke_prompts_of_type(practice_game.match_manager, "intercept") != 0:
		_menu._fail_smoke_if_enabled("practice_thor_intercept_prompt_returned")
		return
	_menu._write_smoke_trace("practice_thor_intercept:resolved attacker_spent=%s interceptor_zone=%d" % [
		str(attacker.creature_major_action_used),
		interceptor.current_zone.zone_index,
	])
	practice_game._sync_turn_activity_timers()
	if practice_game._move_timer_player_index != attacker_index or not practice_game._move_timer_running \
			or practice_game._get_move_timer_remaining_msec() > attacker_remaining:
		_menu._fail_smoke_if_enabled("practice_thor_intercept_attacker_clock_not_resumed")
		return

	_menu._finish_smoke_if_enabled("PASS:practice_thor_intercept")

func _run_practice_thor_divine_lightning_smoke() -> void:
	_menu._write_smoke_trace("practice_thor_divine_lightning:start")
	var practice_game = _menu._show_embedded_game("PracticeThor")
	if practice_game == null:
		_menu._fail_smoke_if_enabled("practice_thor_divine_lightning_missing")
		return
	_menu.show_game()
	practice_game.set_player_practice_deck({})
	await practice_game.start_game()
	await get_tree().process_frame
	await get_tree().process_frame
	_menu._write_smoke_trace("practice_thor_divine_lightning:started_game")

	var setup_error := _get_practice_thor_smoke_setup_error(practice_game)
	if not setup_error.is_empty():
		_menu._fail_smoke_if_enabled("practice_thor_divine_lightning_setup_%s" % setup_error)
		return

	if not practice_game.has_method("find_thor_hand_divine_lightning") \
			or not practice_game.has_method("submit_thor_priority_response"):
		_menu._fail_smoke_if_enabled("practice_thor_divine_lightning_bot_missing")
		return

	var divine_lightning: Card = practice_game.call("find_thor_hand_divine_lightning") as Card
	if divine_lightning == null:
		divine_lightning = DivineLightning.new()
		divine_lightning.card_owner = practice_game.player2
		practice_game.player2.hand_zone.add_card(divine_lightning)

	var target_zone: Zone = _find_first_open_smoke_summon_zone(practice_game.player1)
	if target_zone == null:
		_menu._fail_smoke_if_enabled("practice_thor_divine_lightning_target_zone_missing")
		return
	var target := Hringhorni.new()
	target.card_owner = practice_game.player1
	target_zone.add_card(target)

	var top_action := CardAction.new()
	top_action.type = CardAction.Type.EVENT
	top_action.event_name = "smoke_priority"
	top_action.source_player = practice_game.player1
	top_action.initial_priority_player = practice_game.player2
	top_action.card = target
	practice_game.game_manager.action_stack.append(top_action)
	practice_game.game_manager.priority_player = practice_game.player2

	await get_tree().process_frame

	var smoke_targets: Array[Card] = divine_lightning.get_priority_targets(practice_game.game_manager, top_action)
	if smoke_targets.is_empty():
		_menu._fail_smoke_if_enabled("practice_thor_divine_lightning_no_targets")
		return
	if practice_game.game_manager.can_card_respond_to_priority(divine_lightning, practice_game.player2):
		_menu._fail_smoke_if_enabled("practice_thor_divine_lightning_illegal_hand_response_offered")
		return

	var submitted: bool = bool(practice_game.call("submit_thor_priority_response", divine_lightning))
	_menu._write_smoke_trace("practice_thor_divine_lightning:submit_result=%s target=%s" % [str(submitted), target.uid])
	if submitted:
		_menu._fail_smoke_if_enabled("practice_thor_divine_lightning_illegal_hand_response_accepted")
		return

	_menu._finish_smoke_if_enabled("PASS:practice_thor_divine_lightning")

func _run_practice_thor_byggvir_smoke() -> void:
	_menu._write_smoke_trace("practice_thor_byggvir:start")
	var practice_game = _menu._show_embedded_game("PracticeThor")
	if practice_game == null:
		_menu._fail_smoke_if_enabled("practice_thor_byggvir_missing")
		return
	_menu.show_game()
	practice_game.set_player_practice_deck({})
	await practice_game.start_game()
	await get_tree().process_frame
	await get_tree().process_frame
	_menu._write_smoke_trace("practice_thor_byggvir:started_game")

	var setup_error := _get_practice_thor_smoke_setup_error(practice_game)
	if not setup_error.is_empty():
		_menu._fail_smoke_if_enabled("practice_thor_byggvir_setup_%s" % setup_error)
		return

	var byggvir := Byggvir.new()
	byggvir.card_owner = practice_game.player1
	var raw_options: Array = [
		{
			"kind": "flip",
			"label": "Unlock Mead of Poetry",
			"power_uid": "smoke_power_uid",
		},
		{
			"kind": "return",
			"label": "Return Mead of Poetry to hand",
			"card_uid": "smoke_card_uid",
		},
	]

	practice_game._show_byggvir_reveal_prompt(byggvir, raw_options)
	# State/prompt refreshes can replace the panel before deferred deletion runs.
	practice_game._show_byggvir_reveal_prompt(byggvir, raw_options)
	await get_tree().process_frame

	var panel: Control = practice_game.get_node_or_null("ByggvirPromptPanel") as Control
	var pending_options = practice_game.get("_pending_byggvir_options")
	if panel == null or not panel.visible:
		_menu._fail_smoke_if_enabled("practice_thor_byggvir_prompt_missing")
		return
	if not (pending_options is Array) or (pending_options as Array).size() != 2:
		_menu._fail_smoke_if_enabled("practice_thor_byggvir_options_missing")
		return
	_menu._write_smoke_trace("practice_thor_byggvir:prompt_visible options=%d" % (pending_options as Array).size())

	# Resolve a real Brewing choice through the command boundary, then verify
	# that no renamed replacement panel or pending choice survives completion.
	practice_game._hide_byggvir_reveal_prompt()
	practice_game.player1.hand_zone.add_card(byggvir)
	var mead := BerserkerMead.new()
	mead.card_owner = practice_game.player1
	practice_game.player1.graveyard_zone.add_card(mead)
	var return_option := byggvir.serialize_brewing_option({"kind": "return", "card": mead})
	practice_game.match_manager.emit_ui_interaction_for_player(practice_game.player1, "byggvir_reveal", {
		"source_uid": byggvir.uid,
		"options": [return_option],
	})
	practice_game._show_byggvir_reveal_prompt(byggvir, [return_option])
	practice_game._resolve_byggvir_reveal_option(return_option)
	if mead.current_zone != practice_game.player1.hand_zone:
		_menu._fail_smoke_if_enabled("practice_thor_byggvir_choice_not_resolved")
		return
	await get_tree().process_frame
	for child in practice_game.get_children():
		if child is PanelContainer:
			for label in child.find_children("*", "Label", true, false):
				if label.text == "Choose a Brewing effect to resolve on reveal.":
					_menu._fail_smoke_if_enabled("practice_thor_byggvir_panel_survived_resolution")
					return
	if practice_game.get("_pending_byggvir") != null \
			or not (practice_game.get("_pending_byggvir_options") as Array).is_empty() \
			or _count_pending_smoke_prompts_of_type(practice_game.match_manager, "byggvir_reveal") != 0:
		_menu._fail_smoke_if_enabled("practice_thor_byggvir_choice_survived_resolution")
		return
	_menu._write_smoke_trace("practice_thor_byggvir:choice_resolved prompt_cleared")

	_menu._finish_smoke_if_enabled("PASS:practice_thor_byggvir")

func _run_practice_thor_fuzz_smoke() -> void:
	_menu._write_smoke_trace("practice_thor_fuzz:start")
	var practice_game = _menu._show_embedded_game("PracticeThor")
	if practice_game == null:
		_menu._fail_smoke_if_enabled("practice_thor_fuzz_missing")
		return
	_menu.show_game()
	var deck_factory = load(PRACTICE_AUTOFILL_DECK_FACTORY_PATH).new()
	var total_games := maxi(1, int(_smoke_config.get("games", 20)))
	var ranked_decks := bool(_smoke_config.get("ranked_bot_decks", false))
	var base_seed := int(_smoke_config.get("seed", 1337))
	var stall_frames := maxi(60, int(_smoke_config.get("stall_frames", 360)))
	var match_frames := maxi(stall_frames + 60, int(_smoke_config.get("match_frames", 12000)))
	var player_wins := 0
	var thor_wins := 0
	for game_index in range(total_games):
		var player_seed := base_seed + game_index * 2
		var thor_seed := base_seed + game_index * 2 + 1
		var player_deck = deck_factory.build_random_deck(player_seed, "", ranked_decks)
		if player_deck.is_empty():
			_menu._fail_smoke_if_enabled("practice_thor_fuzz_player_deck_failed index=%d seed=%d" % [game_index, player_seed])
			return
		var thor_deck = deck_factory.build_random_deck(thor_seed, "Thor", ranked_decks)
		if thor_deck.is_empty():
			_menu._fail_smoke_if_enabled("practice_thor_fuzz_thor_deck_failed index=%d seed=%d" % [game_index, thor_seed])
			return
		_menu._write_smoke_trace("practice_thor_fuzz:match=%d player_seed=%d thor_seed=%d player_god=%s thor_god=%s" % [
			game_index,
			player_seed,
			thor_seed,
			str(player_deck.get("god_name", "")),
			str(thor_deck.get("god_name", "")),
		])
		var match_result := await _run_single_practice_thor_fuzz_game(
			practice_game,
			player_deck,
			thor_deck,
			game_index,
			player_seed,
			thor_seed,
			stall_frames,
			match_frames
		)
		if not bool(match_result.get("ok", false)):
			if practice_game.has_method("cleanup"):
				practice_game.cleanup()
			await get_tree().process_frame
			await get_tree().process_frame
			_menu._fail_smoke_if_enabled(str(match_result.get("message", "practice_thor_fuzz_match_failed")))
			return
		var winner_name := str(match_result.get("winner", "")).strip_edges()
		if winner_name == "Player 1":
			player_wins += 1
		elif winner_name == "Thor":
			thor_wins += 1
	if practice_game.has_method("cleanup"):
		practice_game.cleanup()
	await get_tree().process_frame
	await get_tree().process_frame
	_menu._write_smoke_trace("practice_thor_fuzz:complete games=%d player_wins=%d thor_wins=%d" % [total_games, player_wins, thor_wins])
	_menu._finish_smoke_if_enabled("PASS:practice_thor_fuzz games=%d player_wins=%d thor_wins=%d seed=%d" % [
		total_games,
		player_wins,
		thor_wins,
		base_seed,
	])

func _run_ranked_timeout_upkeep_smoke() -> void:
	_menu._write_smoke_trace("ranked_timeout_upkeep:start")
	var mock_game = _menu._show_embedded_game("MockGame")
	if mock_game == null:
		_menu._fail_smoke_if_enabled("ranked_timeout_upkeep_missing")
		return
	_menu.show_game()
	var deck_factory = load(PRACTICE_AUTOFILL_DECK_FACTORY_PATH).new()
	var host_session_id := "ranked_timeout_host"
	var guest_session_id := "ranked_timeout_guest"
	var match_session := MatchSessionScript.new(
		"ranked-timeout-smoke",
		"ranked-timeout-room",
		"127.0.0.1",
		0,
		[host_session_id, guest_session_id],
		{
			host_session_id: deck_factory.build_random_deck(70101, "Thor"),
			guest_session_id: deck_factory.build_random_deck(70102, "Thor"),
		},
		{
			host_session_id: {"player_name": "Smoke Host"},
			guest_session_id: {"player_name": "Smoke Guest"},
		}
	)
	match_session.is_ranked = true
	match_session.server_mode = MatchSessionScript.SERVER_MODE_IN_PROCESS_HOST
	match_session.mark_active()
	var match_info := match_session.to_match_info(host_session_id)
	if mock_game.has_method("_prepare_for_match_launch"):
		mock_game._prepare_for_match_launch("Connecting to match...")
	mock_game.start_game(true, false, "127.0.0.1", 0, match_info, match_session)
	if not await _wait_for_practice_thor_smoke_condition(
		func() -> bool:
			return mock_game.game_manager != null \
				and mock_game.player1 != null \
				and mock_game.player2 != null \
				and mock_game.game_manager.current_player == mock_game.player1 \
				and not mock_game.game_manager.has_resolved_turn_upkeep() \
				and bool(mock_game._current_match_info.get("is_ranked", false)),
		120
	):
		_menu._fail_smoke_if_enabled("ranked_timeout_upkeep_setup_failed")
		return
	mock_game._move_timer_remaining_msec = 0
	mock_game._move_timer_turn_number = mock_game.game_manager.turn_number
	mock_game._move_timer_player_index = mock_game.game_manager.players.find(mock_game.game_manager.current_player)
	mock_game._move_timer_active_started_msec = mock_game._now_msec()
	mock_game._move_timer_running = true
	mock_game._move_timer_timeout_pending = false
	mock_game._sync_turn_activity_timers()
	if not await _wait_for_practice_thor_smoke_condition(
		func() -> bool:
			return mock_game.game_manager != null \
				and mock_game.game_manager.current_player == mock_game.player2 \
				and mock_game.game_manager.turn_number == 2,
		240
	):
		_menu._fail_smoke_if_enabled("ranked_timeout_upkeep_turn_not_passed current=%d turn=%d upkeep=%s label=%s" % [
			mock_game.game_manager.players.find(mock_game.game_manager.current_player) if mock_game.game_manager != null else -1,
			mock_game.game_manager.turn_number if mock_game.game_manager != null else -1,
			str(mock_game.game_manager.has_resolved_turn_upkeep() if mock_game.game_manager != null else false),
			str(mock_game.action_label.text if mock_game.action_label != null else ""),
		])
		return
	_menu._finish_smoke_if_enabled("PASS:ranked_timeout_upkeep")

func _run_single_practice_thor_fuzz_game(
	practice_game,
	player_deck: Dictionary,
	thor_deck: Dictionary,
	game_index: int,
	player_seed: int,
	thor_seed: int,
	stall_frames: int,
	match_frames: int
) -> Dictionary:
	if practice_game == null:
		return {"ok": false, "message": "practice_thor_fuzz_missing_game"}
	if practice_game.has_method("cleanup"):
		practice_game.cleanup()
	await get_tree().process_frame
	await get_tree().process_frame
	practice_game.set_player_practice_deck(player_deck)
	if practice_game.has_method("set_thor_practice_deck"):
		practice_game.set_thor_practice_deck(thor_deck)
	await practice_game.start_game()
	await get_tree().process_frame
	await get_tree().process_frame
	var setup_error := _get_practice_thor_fuzz_setup_error(practice_game)
	if not setup_error.is_empty():
		return {
			"ok": false,
			"message": "practice_thor_fuzz_setup_%s index=%d player_seed=%d thor_seed=%d" % [
				setup_error,
				game_index,
				player_seed,
				thor_seed,
			],
		}
	var player_bot = load(PRACTICE_FUZZ_BOT_PATH).new()
	var player_bot_input = load(BOT_GAME_INPUT_PATH).new(practice_game.match_manager, 0)
	player_bot.attach(practice_game.game_manager, practice_game.match_manager, player_bot_input, 0)
	player_bot.poll()
	var validated_trace := func(command: Dictionary) -> void:
		_menu._write_smoke_trace("practice_thor_fuzz:validated index=%d type=%s current=%d turn=%d" % [
			game_index,
			str(command.get("type", "")),
			practice_game.game_manager.players.find(practice_game.game_manager.current_player) if practice_game.game_manager != null else -1,
			practice_game.game_manager.turn_number if practice_game.game_manager != null else -1,
		])
	var failed_trace := func(reason: String) -> void:
		_menu._write_smoke_trace("practice_thor_fuzz:move_failed index=%d reason=%s" % [game_index, reason])
	if not practice_game.match_manager.move_validated.is_connected(validated_trace):
		practice_game.match_manager.move_validated.connect(validated_trace)
	if not practice_game.match_manager.move_failed.is_connected(failed_trace):
		practice_game.match_manager.move_failed.connect(failed_trace)
	var last_snapshot := _build_practice_thor_fuzz_snapshot(practice_game)
	var unchanged_frames := 0
	for frame_index in range(match_frames):
		if practice_game.game_manager != null and practice_game.game_manager.is_game_over:
			if practice_game.match_manager.move_validated.is_connected(validated_trace):
				practice_game.match_manager.move_validated.disconnect(validated_trace)
			if practice_game.match_manager.move_failed.is_connected(failed_trace):
				practice_game.match_manager.move_failed.disconnect(failed_trace)
			player_bot.detach()
			var winner_name := _get_practice_thor_fuzz_winner_name(practice_game)
			_menu._write_smoke_trace("practice_thor_fuzz:match=%d winner=%s frames=%d turn=%d" % [
				game_index,
				winner_name,
				frame_index,
				practice_game.game_manager.turn_number if practice_game.game_manager != null else -1,
			])
			return {"ok": true, "winner": winner_name}
		await get_tree().process_frame
		var snapshot := _build_practice_thor_fuzz_snapshot(practice_game)
		if snapshot == last_snapshot:
			unchanged_frames += 1
		else:
			last_snapshot = snapshot
			unchanged_frames = 0
		if unchanged_frames >= stall_frames:
			if practice_game.match_manager.move_validated.is_connected(validated_trace):
				practice_game.match_manager.move_validated.disconnect(validated_trace)
			if practice_game.match_manager.move_failed.is_connected(failed_trace):
				practice_game.match_manager.move_failed.disconnect(failed_trace)
			player_bot.detach()
			_menu._write_smoke_trace("practice_thor_fuzz:stall index=%d player_seed=%d thor_seed=%d state=%s" % [
				game_index,
				player_seed,
				thor_seed,
				snapshot,
			])
			_menu._write_smoke_trace("practice_thor_fuzz:player_deck=%s" % JSON.stringify(player_deck))
			_menu._write_smoke_trace("practice_thor_fuzz:thor_deck=%s" % JSON.stringify(thor_deck))
			return {
				"ok": false,
				"message": "practice_thor_fuzz_stall index=%d player_seed=%d thor_seed=%d" % [
					game_index,
					player_seed,
					thor_seed,
				],
			}
	if practice_game.match_manager.move_validated.is_connected(validated_trace):
		practice_game.match_manager.move_validated.disconnect(validated_trace)
	if practice_game.match_manager.move_failed.is_connected(failed_trace):
		practice_game.match_manager.move_failed.disconnect(failed_trace)
	player_bot.detach()
	_menu._write_smoke_trace("practice_thor_fuzz:timeout index=%d player_seed=%d thor_seed=%d state=%s" % [
		game_index,
		player_seed,
		thor_seed,
		last_snapshot,
	])
	_menu._write_smoke_trace("practice_thor_fuzz:player_deck=%s" % JSON.stringify(player_deck))
	_menu._write_smoke_trace("practice_thor_fuzz:thor_deck=%s" % JSON.stringify(thor_deck))
	return {
		"ok": false,
		"message": "practice_thor_fuzz_timeout index=%d player_seed=%d thor_seed=%d" % [
			game_index,
			player_seed,
			thor_seed,
		],
	}

func _get_practice_thor_fuzz_setup_error(practice_game) -> String:
	if practice_game == null:
		return "missing"
	if practice_game.player1 == null or practice_game.player2 == null:
		return "players_missing"
	if practice_game.match_manager == null:
		return "match_manager_missing"
	if practice_game.network_manager == null or not bool(practice_game.network_manager.get("is_server")):
		return "not_server"
	if not _practice_thor_has_bot(practice_game):
		return "thor_bot_missing"
	if practice_game.player2.player_name != "Thor":
		return "wrong_enemy_name"
	if practice_game.game_manager == null:
		return "game_manager_missing"
	return ""

func _get_practice_thor_fuzz_winner_name(practice_game) -> String:
	if practice_game == null or practice_game.player1 == null or practice_game.player2 == null:
		return ""
	if practice_game.player1.is_defeated and not practice_game.player2.is_defeated:
		return "Thor"
	if practice_game.player2.is_defeated and not practice_game.player1.is_defeated:
		return "Player 1"
	if practice_game.player1.followers > practice_game.player2.followers:
		return "Player 1"
	if practice_game.player2.followers > practice_game.player1.followers:
		return "Thor"
	return "draw"

func _build_practice_thor_fuzz_snapshot(practice_game) -> String:
	if practice_game == null or practice_game.game_manager == null:
		return "missing"
	var game_manager: GameManager = practice_game.game_manager
	var match_manager: MatchManager = practice_game.match_manager
	var player1: Player = practice_game.player1
	var player2: Player = practice_game.player2
	var snapshot := {
		"turn": game_manager.turn_number,
		"current_player": game_manager.players.find(game_manager.current_player),
		"priority_player": game_manager.players.find(game_manager.priority_player),
		"upkeep_resolved": game_manager.has_resolved_turn_upkeep(),
		"stack": game_manager.action_stack.size(),
		"resolving": game_manager.resolving_stack_actions.size(),
		"pending_prompts": _count_pending_smoke_prompts(match_manager),
		"pending_prompt_types": _list_pending_smoke_prompt_types(match_manager),
		"authoritative_pending": bool(match_manager.get("_authoritative_stack_resolution_pending")) if match_manager != null else false,
		"p1_followers": player1.followers if player1 != null else -1,
		"p2_followers": player2.followers if player2 != null else -1,
		"p1_mana": player1.mana if player1 != null else -1,
		"p2_mana": player2.mana if player2 != null else -1,
		"p1_hand": player1.hand_zone.cards.size() if player1 != null and player1.hand_zone != null else -1,
		"p2_hand": player2.hand_zone.cards.size() if player2 != null and player2.hand_zone != null else -1,
		"p1_deck": player1.deck_zone.cards.size() if player1 != null and player1.deck_zone != null else -1,
		"p2_deck": player2.deck_zone.cards.size() if player2 != null and player2.deck_zone != null else -1,
		"p1_board": _count_board_cards_for_player(player1),
		"p2_board": _count_board_cards_for_player(player2),
		"targeting": match_manager.is_targeting_active() if match_manager != null else false,
		"targeting_name": str(match_manager.get_targeting_name()) if match_manager != null and match_manager.is_targeting_active() else "",
		"click_selection_mandatory": bool(match_manager.pending_click_selection_confirm.is_valid() and not match_manager.pending_click_selection_allows_cancel) if match_manager != null else false,
		"stack_top": _describe_smoke_stack_top(game_manager),
	}
	return JSON.stringify(snapshot)

func _count_pending_smoke_prompts(match_manager: MatchManager) -> int:
	if match_manager == null:
		return 0
	var pending_prompts = match_manager.get("_pending_ui_interactions")
	return (pending_prompts as Array).size() if pending_prompts is Array else 0

func _describe_smoke_stack_top(game_manager: GameManager) -> String:
	if game_manager == null or game_manager.action_stack.is_empty():
		return ""
	var top_action: CardAction = game_manager.action_stack.back()
	if top_action == null:
		return ""
	var parts: Array[String] = [
		str(top_action.type),
		str(top_action.event_name),
	]
	var source := top_action.card
	if source != null:
		parts.append("source=" + source.card_name)
	var completion := str(top_action.event_data.get("deferred_authoritative_completion_command", "")).strip_edges()
	if not completion.is_empty():
		parts.append("deferred=" + completion)
	var prompt_uids = top_action.event_data.get("pending_authoritative_prompt_uids", [])
	if prompt_uids is Array and not (prompt_uids as Array).is_empty():
		parts.append("prompt_uids=%s" % str((prompt_uids as Array).size()))
	return "_".join(parts)

func _list_pending_smoke_prompt_types(match_manager: MatchManager) -> Array:
	var types: Array = []
	var pending_prompts = match_manager.get("_pending_ui_interactions") if match_manager != null else null
	if not (pending_prompts is Array):
		return types
	for entry in pending_prompts:
		if entry is Dictionary and not str((entry as Dictionary).get("type", "")).is_empty():
			types.append(str((entry as Dictionary).get("type", "")))
	return types

func _count_board_cards_for_player(player: Player) -> int:
	if player == null:
		return 0
	var total := 0
	for zone in player.frontline_zones + player.reserve_zones:
		if zone != null:
			total += zone.cards.size()
	return total

func _find_first_open_smoke_frontline_zone(player: Player) -> Zone:
	if player == null:
		return null
	for zone in player.frontline_zones:
		if zone != null and zone.cards.is_empty():
			return zone
	return null

func _find_first_open_smoke_summon_zone(player: Player) -> Zone:
	if player == null:
		return null
	for zone in player.frontline_zones:
		if zone != null and zone.cards.is_empty():
			return zone
	for zone in player.reserve_zones:
		if zone != null and zone.cards.is_empty():
			return zone
	return null

func _find_smoke_hand_card_by_name(player: Player, expected_name: String) -> Card:
	if player == null or player.hand_zone == null:
		return null
	for card in player.hand_zone.cards:
		if card != null and card.card_name == expected_name:
			return card
	return null

func _count_smoke_board_magical_cards(game_manager: GameManager) -> int:
	if game_manager == null:
		return 0
	var count := 0
	for player: Player in game_manager.players:
		if player == null:
			continue
		for zone: Zone in player.frontline_zones + player.reserve_zones:
			if zone == null:
				continue
			for card: Card in zone.cards:
				if card != null and card.current_zone == zone and card.is_magical_card():
					count += 1
	return count

func _describe_smoke_hand(player: Player) -> String:
	if player == null or player.hand_zone == null:
		return ""
	var names: Array[String] = []
	for card in player.hand_zone.cards:
		if card != null:
			names.append(card.card_name)
	return ",".join(names)

func _is_smoke_intercept_prompt_visible(practice_game) -> bool:
	if practice_game == null:
		return false
	var panel: Control = practice_game.get_node_or_null("InterceptPromptPanel") as Control
	return panel != null and panel.visible

func _count_pending_smoke_prompts_of_type(match_manager: MatchManager, prompt_type: String) -> int:
	if match_manager == null:
		return 0
	var pending_prompts = match_manager.get("_pending_ui_interactions")
	if not (pending_prompts is Array):
		return 0
	var count := 0
	for entry in pending_prompts:
		if entry is Dictionary and str((entry as Dictionary).get("type", "")) == prompt_type:
			count += 1
	return count

func _run_card_test_turn2_smoke() -> void:
	var card_test = _menu._show_embedded_game("CardTest")
	if card_test == null:
		_menu._fail_smoke_if_enabled("card_test_missing")
		return
	_menu.show_game()
	await card_test.start_game()
	# Keep the turn-flow fixture independent of the featured manual sandbox.
	card_test.load_card_selection_test_scenario()
	await get_tree().process_frame
	await get_tree().process_frame

	if not card_test.game_input.submit_action({type = "upkeep_choice", choice = "mana"}):
		_menu._fail_smoke_if_enabled("card_test_turn1_upkeep_choice_failed")
		return
	if not await _wait_for_card_test_turn2_smoke_condition(
		func() -> bool:
			return card_test.game_manager.current_player == card_test.player1 \
				and card_test.game_manager.has_resolved_turn_upkeep(),
		180
	):
		_menu._fail_smoke_if_enabled(
			"card_test_turn1_upkeep_timeout current=%s upkeep=%s stack=%d priority=%s pending_ui=%d choice=%s label=%s" % [
				card_test.game_manager.current_player.player_name if card_test.game_manager.current_player != null else "none",
				str(card_test.game_manager.has_resolved_turn_upkeep()),
				card_test.game_manager.action_stack.size(),
				card_test.game_manager.priority_player.player_name if card_test.game_manager.priority_player != null else "none",
				card_test.match_manager.get_pending_ui_interaction_count() if card_test.match_manager != null else -1,
				str(card_test.choice_container.visible),
				str(card_test.action_label.text).replace("\n", " "),
			]
		)
		return
	if not await _settle_card_test_turn2_smoke_priority(card_test, 240):
		_menu._fail_smoke_if_enabled(
			"card_test_turn1_priority_timeout stack=%d paused=%s executing=%s priority=%s pending_ui=%d label=%s" % [
				card_test.game_manager.action_stack.size(),
				str(card_test._stack_resolution_paused),
				str(card_test._executing_stack_action),
				card_test.game_manager.priority_player.player_name if card_test.game_manager.priority_player != null else "none",
				card_test.match_manager.get_pending_ui_interaction_count() if card_test.match_manager != null else -1,
				str(card_test.action_label.text).replace("\n", " "),
			]
		)
		return

	card_test._do_end_turn()
	if not await _settle_card_test_turn2_smoke_priority(card_test, 240):
		_menu._fail_smoke_if_enabled(
			"card_test_turn1_end_priority_timeout stack=%d paused=%s executing=%s priority=%s pending_ui=%d label=%s" % [
				card_test.game_manager.action_stack.size(),
				str(card_test._stack_resolution_paused),
				str(card_test._executing_stack_action),
				card_test.game_manager.priority_player.player_name if card_test.game_manager.priority_player != null else "none",
				card_test.match_manager.get_pending_ui_interaction_count() if card_test.match_manager != null else -1,
				str(card_test.action_label.text).replace("\n", " "),
			]
		)
		return
	if not await _wait_for_card_test_turn2_smoke_condition(
		func() -> bool:
			return card_test.game_manager.current_player == card_test.player2 \
				and card_test.choice_container.visible,
		240
	):
		_menu._fail_smoke_if_enabled(
			"card_test_turn2_entry_timeout current=%s upkeep=%s stack=%d priority=%s pending_ui=%d choice=%s end_visible=%s label=%s" % [
				card_test.game_manager.current_player.player_name if card_test.game_manager.current_player != null else "none",
				str(card_test.game_manager.has_resolved_turn_upkeep()),
				card_test.game_manager.action_stack.size(),
				card_test.game_manager.priority_player.player_name if card_test.game_manager.priority_player != null else "none",
				card_test.match_manager.get_pending_ui_interaction_count() if card_test.match_manager != null else -1,
				str(card_test.choice_container.visible),
				str(card_test.end_turn_button.visible),
				str(card_test.action_label.text).replace("\n", " "),
			]
		)
		return

	if not card_test.game_input.submit_action({type = "upkeep_choice", choice = "mana"}):
		_menu._fail_smoke_if_enabled("card_test_turn2_upkeep_choice_failed")
		return
	if not await _wait_for_card_test_turn2_smoke_condition(
		func() -> bool:
			return card_test.game_manager.current_player == card_test.player2 \
				and card_test.game_manager.has_resolved_turn_upkeep(),
		240
	):
		_menu._fail_smoke_if_enabled(
			"card_test_turn2_stalled stack=%d paused=%s executing=%s label=%s" % [
				card_test.game_manager.action_stack.size(),
				str(card_test._stack_resolution_paused),
				str(card_test._executing_stack_action),
				str(card_test.action_label.text).replace("\n", " "),
			]
		)
		return
	if not await _settle_card_test_turn2_smoke_priority(card_test, 240):
		_menu._fail_smoke_if_enabled(
			"card_test_turn2_priority_timeout stack=%d paused=%s executing=%s priority=%s pending_ui=%d label=%s" % [
				card_test.game_manager.action_stack.size(),
				str(card_test._stack_resolution_paused),
				str(card_test._executing_stack_action),
				card_test.game_manager.priority_player.player_name if card_test.game_manager.priority_player != null else "none",
				card_test.match_manager.get_pending_ui_interaction_count() if card_test.match_manager != null else -1,
				str(card_test.action_label.text).replace("\n", " "),
			]
		)
		return

	_menu._finish_smoke_if_enabled("PASS:card_test_turn2")

func _run_card_test_occult_singularity_smoke() -> void:
	var card_test = _menu._show_embedded_game("CardTest")
	if card_test == null:
		_menu._fail_smoke_if_enabled("card_test_missing")
		return
	_menu.show_game()
	await card_test.start_game()
	# This fixture supplies magical targets on both sides and the spell in hand.
	card_test.load_card_selection_test_scenario()
	await get_tree().process_frame
	await get_tree().process_frame

	if not card_test.game_input.submit_action({type = "upkeep_choice", choice = "mana"}):
		_menu._fail_smoke_if_enabled("card_test_occult_singularity_upkeep_choice_failed")
		return
	if not await _wait_for_card_test_turn2_smoke_condition(
		func() -> bool:
			return card_test.game_manager.current_player == card_test.player1 \
				and card_test.game_manager.has_resolved_turn_upkeep(),
		180
	):
		_menu._fail_smoke_if_enabled("card_test_occult_singularity_upkeep_timeout")
		return
	if not await _settle_card_test_turn2_smoke_priority(card_test, 240):
		_menu._fail_smoke_if_enabled(
			"card_test_occult_singularity_priority_timeout stack=%d paused=%s executing=%s priority=%s pending_ui=%d label=%s" % [
				card_test.game_manager.action_stack.size(),
				str(card_test._stack_resolution_paused),
				str(card_test._executing_stack_action),
				card_test.game_manager.priority_player.player_name if card_test.game_manager.priority_player != null else "none",
				card_test.match_manager.get_pending_ui_interaction_count() if card_test.match_manager != null else -1,
				str(card_test.action_label.text).replace("\n", " "),
			]
		)
		return

	var occult := _find_smoke_hand_card_by_name(card_test.player1, "Occult Singularity")
	if occult == null:
		_menu._fail_smoke_if_enabled("card_test_occult_singularity_missing_spell")
		return
	var magical_before := _count_smoke_board_magical_cards(card_test.game_manager)
	if magical_before < 2:
		_menu._fail_smoke_if_enabled("card_test_occult_singularity_missing_targets count=%d" % magical_before)
		return
	if not card_test.game_input.submit_action({type = "cast_spell", spell_uid = occult.uid}):
		_menu._fail_smoke_if_enabled("card_test_occult_singularity_cast_failed")
		return
	if not await _settle_card_test_turn2_smoke_priority(card_test, 240):
		_menu._fail_smoke_if_enabled("card_test_occult_singularity_response_priority_timeout")
		return
	if not await _wait_for_card_test_turn2_smoke_condition(
		func() -> bool:
			return card_test.game_manager.action_stack.is_empty() \
				and not card_test._stack_resolution_paused \
				and not card_test._executing_stack_action \
				and not card_test.game_manager.has_pending_doorway_choice() \
				and not card_test.game_manager.has_pending_return_to_hand_choice(),
		240
	):
		_menu._fail_smoke_if_enabled(
			"card_test_occult_singularity_stalled stack=%d paused=%s executing=%s doorway=%s return=%s label=%s" % [
				card_test.game_manager.action_stack.size(),
				str(card_test._stack_resolution_paused),
				str(card_test._executing_stack_action),
				str(card_test.game_manager.has_pending_doorway_choice()),
				str(card_test.game_manager.has_pending_return_to_hand_choice()),
				str(card_test.action_label.text).replace("\n", " "),
			]
		)
		return

	var magical_after := _count_smoke_board_magical_cards(card_test.game_manager)
	if magical_after >= magical_before:
		_menu._fail_smoke_if_enabled("card_test_occult_singularity_no_change before=%d after=%d" % [magical_before, magical_after])
		return

	_menu._finish_smoke_if_enabled("PASS:card_test_occult_singularity before=%d after=%d" % [magical_before, magical_after])

func _run_card_test_gala_tura_smoke() -> void:
	var card_test = _menu._show_embedded_game("CardTest")
	if card_test == null:
		_menu._fail_smoke_if_enabled("card_test_missing")
		return
	_menu.show_game()
	await card_test.start_game()
	card_test.load_gala_tura_test_scenario()
	await get_tree().process_frame
	await get_tree().process_frame

	if not card_test.game_input.submit_action({type = "upkeep_choice", choice = "mana"}):
		_menu._fail_smoke_if_enabled("card_test_gala_tura_upkeep_choice_failed")
		return
	if not await _wait_for_card_test_turn2_smoke_condition(
		func() -> bool:
			return card_test.game_manager.current_player == card_test.player1 \
				and card_test.game_manager.has_resolved_turn_upkeep(),
		180
	):
		_menu._fail_smoke_if_enabled("card_test_gala_tura_upkeep_timeout")
		return
	if not await _settle_card_test_turn2_smoke_priority(card_test, 240):
		_menu._fail_smoke_if_enabled("card_test_gala_tura_priority_timeout")
		return

	# Find Gala-Tura on P1's board and destroy it to trigger Water of Life.
	var gala_tura: Card = null
	for zone in card_test.player1.frontline_zones:
		if zone == null:
			continue
		for card in zone.cards:
			if card is GalaTura:
				gala_tura = card
				break
		if gala_tura != null:
			break
	if gala_tura == null:
		_menu._fail_smoke_if_enabled("card_test_gala_tura_missing_on_board")
		return

	var second_gala_tura := GalaTura.new()
	card_test._place_test_board_card(card_test.player2, card_test.player2.frontline_zones[0], second_gala_tura)
	var second_target := Berserker.new()
	card_test._add_test_graveyard_card(card_test.player2, second_target)
	if not card_test.game_manager.request_send_to_graveyard(gala_tura, Callable(), false, true):
		_menu._fail_smoke_if_enabled("card_test_gala_tura_destroy_failed")
		return
	if not card_test.game_manager.request_send_to_graveyard(second_gala_tura, Callable(), false, true):
		_menu._fail_smoke_if_enabled("card_test_gala_tura_second_destroy_failed")
		return

	# Wait for the Water of Life destroyed trigger prompt to appear.
	if not await _wait_for_card_test_turn2_smoke_condition(
		func() -> bool:
			return card_test._is_card_selection_overlay_visible() \
				and card_test.match_manager.has_pending_ui_interaction(card_test.player1, "gala_tura_destroyed", gala_tura.uid),
		240
	):
		_menu._fail_smoke_if_enabled("card_test_gala_tura_prompt_timeout")
		return

	# Submit through the overlay while a second Water of Life choice is queued.
	var targets: Array[Card] = []
	for card in card_test.player1.graveyard_zone.cards:
		if card == null:
			continue
		if card == gala_tura or card.is_god:
			continue
		if card.card_type == Card.CardType.CREATURE:
			targets.append(card)
		if targets.size() >= 2:
			break
	if targets.is_empty():
		_menu._fail_smoke_if_enabled("card_test_gala_tura_no_targets")
		return

	for target in targets:
		card_test._toggle_overlay_multi_select(target)
	card_test._submit_overlay_multi_select()

	if not await _wait_for_card_test_turn2_smoke_condition(
		func() -> bool:
			return card_test._is_card_selection_overlay_visible() \
				and card_test.match_manager.has_pending_ui_interaction(card_test.player2, "gala_tura_destroyed", second_gala_tura.uid),
		240
	):
		_menu._fail_smoke_if_enabled("card_test_gala_tura_second_prompt_missing")
		return
	# A selected creature can leave the graveyard before the command lands.
	card_test._toggle_overlay_multi_select(second_target)
	card_test.game_manager.send_to_deck_bottom_with_hook(second_target)
	card_test._submit_overlay_multi_select()
	if not await _wait_for_card_test_turn2_smoke_condition(
		func() -> bool:
			return card_test._is_card_selection_overlay_visible() \
				and not card_test._overlay_submit_callback.is_null() \
				and card_test._overlay_card_wrappers.is_empty(),
		240
	):
		_menu._fail_smoke_if_enabled("card_test_gala_tura_stale_selection_stranded")
		return
	card_test._on_card_selection_overlay_cancel_pressed()
	if card_test.match_manager.get_pending_ui_interaction_count() != 0:
		_menu._fail_smoke_if_enabled("card_test_gala_tura_decline_failed")
		return

	if not await _settle_card_test_turn2_smoke_priority(card_test, 240):
		_menu._fail_smoke_if_enabled("card_test_gala_tura_resolution_timeout")
		return

	var deck := card_test.player1.deck_zone as Zone
	if deck.cards.slice(-targets.size()) != targets:
		_menu._fail_smoke_if_enabled("card_test_gala_tura_not_shelved")
		return

	_menu._finish_smoke_if_enabled("PASS:card_test_gala_tura targets=%d second_prompt_declined=true" % targets.size())

func _run_card_test_saving_grace_baldr_smoke() -> void:
	var card_test = _menu._show_embedded_game("CardTest")
	if card_test == null:
		_menu._fail_smoke_if_enabled("card_test_missing")
		return
	_menu.show_game()
	await card_test.start_game()
	card_test.load_saving_grace_vs_baldr_active_test_scenario()
	await get_tree().process_frame
	await get_tree().process_frame

	if not card_test.game_input.submit_action({type = "upkeep_choice", choice = "mana"}):
		_menu._fail_smoke_if_enabled("card_test_saving_grace_baldr_upkeep_choice_failed")
		return
	if not await _wait_for_card_test_turn2_smoke_condition(
		func() -> bool:
			return card_test.game_manager.current_player == card_test.player1 \
				and card_test.game_manager.has_resolved_turn_upkeep(),
		180
	):
		_menu._fail_smoke_if_enabled("card_test_saving_grace_baldr_upkeep_timeout")
		return
	if not await _settle_card_test_turn2_smoke_priority(card_test, 240):
		_menu._fail_smoke_if_enabled("card_test_saving_grace_baldr_priority_timeout")
		return

	_menu._finish_smoke_if_enabled("PASS:card_test_saving_grace_baldr")

func _find_power_gate_overlay(root: Node) -> PowerGateOverlay:
	if root == null or not is_instance_valid(root):
		return null
	for child in root.get_children():
		if child is PowerGateOverlay:
			return child as PowerGateOverlay
		var found := _find_power_gate_overlay(child)
		if found != null:
			return found
	return null

func _run_card_test_power_gate_smoke() -> void:
	var card_test = _menu._show_embedded_game("CardTest")
	if card_test == null:
		_menu._fail_smoke_if_enabled("card_test_missing")
		return
	_menu.show_game()
	await card_test.start_game()
	if bool(card_test.get("_legacy_board_detached")):
		# This role asserts the quarantined legacy board's gate art.
		_menu._write_smoke_trace("card_test_power_gate:skipped_legacy_board_quarantined")
		_menu._finish_smoke_if_enabled("PASS:card_test_power_gate skipped (legacy board quarantined; set OTHERGODS_LEGACY_BOARD=1 to run it)")
		return
	card_test.load_power_gate_test_scenario()
	await get_tree().process_frame
	await get_tree().process_frame

	if not card_test.game_input.submit_action({type = "upkeep_choice", choice = "mana"}):
		_menu._fail_smoke_if_enabled("card_test_power_gate_upkeep_choice_failed")
		return
	if not await _wait_for_card_test_turn2_smoke_condition(
		func() -> bool:
			return card_test.game_manager.current_player == card_test.player1 \
				and card_test.game_manager.has_resolved_turn_upkeep(),
		180
	):
		_menu._fail_smoke_if_enabled("card_test_power_gate_upkeep_timeout")
		return
	if not await _settle_card_test_turn2_smoke_priority(card_test, 240):
		_menu._fail_smoke_if_enabled("card_test_power_gate_priority_timeout")
		return

	var power_zone: Zone = card_test.player1.power_zones[0]
	var power := power_zone.cards[0] as PowerCard if power_zone.cards.size() > 0 else null
	if power == null or not power.is_face_down:
		_menu._fail_smoke_if_enabled("card_test_power_gate_locked_power_missing")
		return

	# Locked state: the gate must already be on the power, use the power's real
	# culture (Ancient -> Sumerian pack) and stay see-through for its owner.
	var locked_gate := _find_power_gate_overlay(_find_zone_ui_for_zone(card_test, power_zone))
	if locked_gate == null:
		_menu._fail_smoke_if_enabled("card_test_power_gate_locked_overlay_missing")
		return
	var locked_dir := str(locked_gate.get("asset_dir"))
	if not locked_dir.ends_with("/sumerian"):
		_menu._fail_smoke_if_enabled("card_test_power_gate_locked_culture_wrong dir=%s" % locked_dir)
		return
	var base_alpha := float(locked_gate.get("base_alpha"))
	var hover_alpha := float(locked_gate.get("hover_alpha"))
	if base_alpha >= 1.0 or hover_alpha >= base_alpha:
		_menu._fail_smoke_if_enabled(
			"card_test_power_gate_own_gate_not_see_through base=%.2f hover=%.2f" % [base_alpha, hover_alpha]
		)
		return

	# Enemy gates are opaque and culture-correct (culture is not secret).
	var enemy_folders := {0: "/tian", 1: "/nahuatl", 2: "/celtic"}
	for slot in enemy_folders:
		var enemy_zone: Zone = card_test.player2.power_zones[slot]
		var enemy_gate := _find_power_gate_overlay(_find_zone_ui_for_zone(card_test, enemy_zone))
		if enemy_gate == null:
			_menu._fail_smoke_if_enabled("card_test_power_gate_enemy_overlay_missing slot=%d" % slot)
			return
		var enemy_dir := str(enemy_gate.get("asset_dir"))
		if not enemy_dir.ends_with(str(enemy_folders[slot])):
			_menu._fail_smoke_if_enabled(
				"card_test_power_gate_enemy_culture_wrong slot=%d dir=%s" % [slot, enemy_dir]
			)
			return
		if float(enemy_gate.get("base_alpha")) < 1.0:
			_menu._fail_smoke_if_enabled("card_test_power_gate_enemy_gate_translucent slot=%d" % slot)
			return

	if not card_test.game_input.submit_action({type = "unlock_power", power_uid = power.uid}):
		_menu._fail_smoke_if_enabled("card_test_power_gate_unlock_rejected")
		return

	# The unlock must spawn a playing gate on the zone. Unlocking spends mana,
	# which rebuilds the board's zone UIs, so re-resolve the zone each poll.
	var playing_gate := await _await_playing_power_gate(card_test, power_zone, 240)
	if playing_gate == null:
		_menu._fail_smoke_if_enabled("card_test_power_gate_animation_not_spawned")
		return
	await get_tree().process_frame
	var first_time: float = playing_gate.get_play_time()
	if playing_gate.size.x <= 1.0 or playing_gate.size.y <= 1.0 or not playing_gate.is_visible_in_tree():
		_menu._fail_smoke_if_enabled("card_test_power_gate_animation_unsized")
		return
	if playing_gate.get_loaded_layer_count() <= 0:
		_menu._fail_smoke_if_enabled("card_test_power_gate_layers_missing dir=%s" % locked_dir)
		return
	var loaded_layers: int = playing_gate.get_loaded_layer_count()

	# A zone refresh mid-sequence must keep the opening alive.
	var refreshed_ui := _find_zone_ui_for_zone(card_test, power_zone)
	if refreshed_ui != null:
		refreshed_ui._refresh_display()
	await get_tree().create_timer(0.5).timeout
	var later_gate := _find_playing_power_gate(_find_zone_ui_for_zone(card_test, power_zone))
	if later_gate == null:
		_menu._fail_smoke_if_enabled("card_test_power_gate_animation_killed_by_refresh")
		return
	var later_time: float = later_gate.get_play_time()
	if later_time <= first_time:
		_menu._fail_smoke_if_enabled(
			"card_test_power_gate_animation_not_advancing start=%.2f later=%.2f" % [first_time, later_time]
		)
		return

	_menu._finish_smoke_if_enabled(
		"PASS:card_test_power_gate dir=%s layers=%d t=%.2f" % [
			locked_dir.get_file(), loaded_layers, later_time,
		]
	)

func _find_zone_ui_for_zone(card_test, target_zone: Zone) -> BoardZoneUI:
	for zone_list in [card_test._board_zone_uis, card_test._enemy_zone_uis]:
		for candidate in zone_list:
			if is_instance_valid(candidate) and candidate.zone == target_zone:
				return candidate as BoardZoneUI
	return null

func _find_playing_power_gate(zone_ui: BoardZoneUI) -> PowerGateOverlay:
	if zone_ui == null or not is_instance_valid(zone_ui):
		return null
	for child in zone_ui.get_children():
		if child is PowerGateOverlay and (child as PowerGateOverlay).is_playing():
			return child as PowerGateOverlay
	return null

func _await_playing_power_gate(card_test, target_zone: Zone, max_frames: int) -> PowerGateOverlay:
	for _frame in range(max_frames):
		var found := _find_playing_power_gate(_find_zone_ui_for_zone(card_test, target_zone))
		if found != null:
			return found
		await get_tree().process_frame
	return null

func _wait_for_card_test_turn2_smoke_condition(predicate: Callable, max_frames: int) -> bool:
	for _frame in range(max_frames):
		if predicate.call():
			return true
		await get_tree().process_frame
	return false

func _settle_card_test_turn2_smoke_priority(card_test, max_frames: int) -> bool:
	for _frame in range(max_frames):
		if card_test.game_manager.action_stack.is_empty() \
				and not card_test._stack_resolution_paused \
				and not card_test._executing_stack_action:
			return true
		if card_test.match_manager != null \
				and card_test.match_manager.get_pending_ui_interaction_count() > 0 \
				and card_test.game_manager.priority_player != null:
			card_test.game_input.submit_action({type = "priority_pass"})
		await get_tree().process_frame
	return false

func _run_card_test_draug_revenant_smoke() -> void:
	var card_test = _menu._show_embedded_game("CardTest")
	if card_test == null:
		_menu._fail_smoke_if_enabled("card_test_missing")
		return
	_menu.show_game()
	await card_test.start_game()
	card_test.load_draug_revenant_test_scenario()
	await get_tree().process_frame
	await get_tree().process_frame

	if not card_test.game_input.submit_action({type = "upkeep_choice", choice = "mana"}):
		_menu._fail_smoke_if_enabled("card_test_draug_revenant_upkeep_choice_failed")
		return
	if not await _wait_for_card_test_turn2_smoke_condition(
		func() -> bool:
			return card_test.game_manager.current_player == card_test.player1 \
				and card_test.game_manager.has_resolved_turn_upkeep(),
		180
	):
		_menu._fail_smoke_if_enabled("card_test_draug_revenant_upkeep_timeout")
		return
	if not await _settle_card_test_turn2_smoke_priority(card_test, 240):
		_menu._fail_smoke_if_enabled("card_test_draug_revenant_priority_timeout")
		return

	_menu._finish_smoke_if_enabled("PASS:card_test_draug_revenant")
