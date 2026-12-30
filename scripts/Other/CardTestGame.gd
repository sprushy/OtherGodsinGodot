extends "res://scripts/Other/CombatMockGame.gd"
class_name CardTestGame

signal forest_duel_requested

const SharurTheFlyingMaceScript := preload("res://scripts/cards/Equipment/SharurTheFlyingMace.gd")

var _test_turn_owner: Player = null
var _test_turn_opponent: Player = null
var _test_discard_bot: ThorPracticeBot = null
var _retreat_arrow_toggle: Button = null

func _ready() -> void:
	super._ready()

func _detach_test_discard_bot() -> void:
	if _test_discard_bot != null:
		_test_discard_bot.detach()
	_test_discard_bot = null

func _exit_tree() -> void:
	_detach_test_discard_bot()
	super._exit_tree()

func _show_ragnarok_discard_prompt(power: Ragnarok, player: Player, hand_limit: int, prompt_cards: Array[Card] = []) -> void:
	if _test_discard_bot != null and player == _test_discard_bot.bot_player:
		return
	super._show_ragnarok_discard_prompt(power, player, hand_limit, prompt_cards)

# Override start_game to set up a focused test board while preserving
# the CombatMockGame interface.
func start_game(
	is_host: bool = false,
	is_client: bool = false,
	server_ip: String = "127.0.0.1",
	server_port: int = 12345,
	match_info: Dictionary = {},
	server_match_session = null
) -> void:
	_detach_test_discard_bot()
	await super.start_game(is_host, is_client, server_ip, server_port, match_info, server_match_session)
	load_featured_card_test_scenario()

func update_ui() -> void:
	_sync_test_priority_control()
	super.update_ui()
	if turn_label != null and player1 != null and player2 != null:
		turn_label.text += " | P1 Mana %d | P2 Mana %d" % [player1.mana, player2.mana]
	_sync_retreat_arrow_style_toggle()

func _on_forfeit_button_pressed() -> void:
	if _game_finished:
		super._on_forfeit_button_pressed()
		return
	_pending_forfeit_return_to_menu = false
	_pending_post_game_return_to_menu = false
	_set_match_reconnect_wait(false)
	_dismiss_transient_prompts()
	_hide_game_result_overlay()
	_hide_corner_action_button()
	_emit_forfeit_requested()

func _sync_test_priority_control() -> void:
	if game_manager == null or player1 == null or player2 == null:
		return
	if game_manager.current_player != null:
		_test_turn_owner = game_manager.current_player
		_test_turn_opponent = game_manager.other_player
	elif _test_turn_owner == null:
		_test_turn_owner = player1
		_test_turn_opponent = player2

	# Keep CardTest on the active player's perspective even during priority windows.
	# Swapping to priority_player mid-stack makes the whole board appear to invert.
	game_manager.feedback_viewer = _test_turn_owner

	var turn_owner := game_manager.turn_player if game_manager.turn_player != null else game_manager.current_player
	player1.is_turn_player = turn_owner == player1
	player2.is_turn_player = turn_owner == player2

## Tactical Retreat test control: flips the preview between the revised targeting
## art and the older vibrant arrows so both can be compared on the same board.
func _show_retreat_arrow_style_toggle() -> void:
	if _retreat_arrow_toggle != null and is_instance_valid(_retreat_arrow_toggle):
		_sync_retreat_arrow_style_toggle()
		return
	var button := Button.new()
	button.name = "RetreatArrowStyleToggle"
	button.focus_mode = Control.FOCUS_NONE
	button.add_to_group(BoardZoneUI.BLOCK_CARD_HOVER_GROUP)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 13)
	button.tooltip_text = "Switch the Tactical Retreat preview between the revised targeting art and the older vibrant arrows."
	button.pressed.connect(_on_retreat_arrow_style_toggle_pressed)
	add_child(button)
	button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	button.offset_left = 16.0
	button.offset_top = -70.0
	button.offset_right = 326.0
	button.offset_bottom = -34.0
	# Above decision prompts so it stays clickable while the retreat choice is open.
	_promote_transient_ui(button, DECISION_PROMPT_Z_INDEX + 2)
	_retreat_arrow_toggle = button
	_sync_retreat_arrow_style_toggle()

func _sync_retreat_arrow_style_toggle() -> void:
	if _retreat_arrow_toggle == null or not is_instance_valid(_retreat_arrow_toggle):
		return
	var label := (
		"Retreat arrows: REVISED (click for classic)"
		if uses_retreat_preview_illustrated_arrows()
		else "Retreat arrows: CLASSIC (click for revised)"
	)
	if _retreat_arrow_toggle.text != label:
		_retreat_arrow_toggle.text = label
	_retreat_arrow_toggle.visible = not _game_finished

func _on_retreat_arrow_style_toggle_pressed() -> void:
	set_retreat_preview_illustrated_arrows(not uses_retreat_preview_illustrated_arrows())
	_sync_retreat_arrow_style_toggle()

func _add_test_hand_card(player: Player, card: Card) -> void:
	card.card_owner = player
	player.hand_zone.add_card(card)
	player.record_starting_creature_typings([card])

func _add_weather_visual_test_hand_cards(player: Player) -> void:
	_add_test_hand_card(player, HeavySnow.new())
	_add_test_hand_card(player, DivineLightning.new())

func _add_test_deck_card(player: Player, card: Card) -> void:
	card.card_owner = player
	player.deck_zone.add_card(card)
	player.record_starting_creature_typings([card])

func _add_test_graveyard_card(player: Player, card: Card) -> void:
	card.card_owner = player
	player.graveyard_zone.add_card(card)

func _add_test_abyss_card(player: Player, card: Card) -> void:
	card.card_owner = player
	player.abyss_zone.add_card(card)

func _add_test_power(player: Player, slot_index: int, power: PowerCard, unlocked: bool = false) -> void:
	if player == null or power == null:
		return
	if slot_index < 0 or slot_index >= player.power_zones.size():
		return
	power.card_owner = player
	power.is_publicly_revealed = false
	power.is_muted = false
	power.mute_turns_remaining = 0
	if unlocked:
		power.is_face_down = false
	else:
		power.relock()
	player.power_zones[slot_index].add_card(power)
	if unlocked:
		power.on_unlock(game_manager)

func _add_test_tiamat_slot_creature(player: Player, slot_index: int, creature: Card) -> void:
	if player == null or creature == null:
		return
	if slot_index < 0 or slot_index >= player.power_zones.size():
		return
	if not TiamatThePrimordial.is_valid_slot_creature(creature):
		return
	creature.card_owner = player
	creature.is_face_down = false
	creature.is_stealth = false
	creature.is_muted = false
	creature.mute_turns_remaining = 0
	creature.reset_creature_action_state()
	creature.summoned_this_turn = false
	creature.wake_up()
	player.power_zones[slot_index].add_card(creature)

func _add_test_god(player: Player, god: GodCard) -> void:
	if player == null or god == null:
		return
	god.card_owner = player
	god.is_face_down = false
	god.is_stealth = false
	god.is_muted = false
	god.mute_turns_remaining = 0
	god.reset_creature_action_state()
	god.summoned_this_turn = false
	god.wake_up()
	player.god_zone.add_card(god)
	if god.has_method("on_summon"):
		god.on_summon(game_manager)

func _place_test_board_card(player: Player, zone: Zone, card: Card, mode: Card.CreatureMode = Card.CreatureMode.AGGRESSIVE) -> void:
	if player == null or zone == null or card == null:
		return
	card.card_owner = player
	card.creature_mode = mode
	card.reset_creature_action_state()
	card.summoned_this_turn = false
	card.is_face_down = false
	card.is_stealth = false
	card.wake_up()
	zone.add_card(card)
	if game_manager != null and game_manager.has_method("_apply_god_passives_to_card"):
		game_manager._apply_god_passives_to_card(player, card)

func _place_test_hidden_creature(player: Player, zone: Zone, card: Card) -> void:
	_place_test_board_card(player, zone, card, Card.CreatureMode.DEFENSIVE)
	card.is_face_down = true
	card.is_stealth = true

func _place_test_board_permanent(player: Player, zone: Zone, card: Card) -> void:
	if player == null or zone == null or card == null:
		return
	card.card_owner = player
	card.is_face_down = false
	card.is_stealth = false
	zone.add_card(card)

func _equip_test_card(player: Player, zone: Zone, equipment: Card, creature: Card) -> void:
	if player == null or zone == null or equipment == null or creature == null:
		return
	equipment.card_owner = player
	equipment.is_face_down = false
	equipment.is_stealth = false
	zone.add_card(equipment)
	equipment.equip_to(creature)

func _place_test_prepared_card(player: Player, zone: Zone, card: Card) -> void:
	if player == null or zone == null or card == null:
		return
	card.card_owner = player
	card.is_prepared = true
	card.is_face_down = true
	card.is_stealth = false
	zone.add_card(card)
	if game_manager == null:
		return
	var ready_turn: int = maxi(0, game_manager.turn_number - 1)
	if card.card_type == Card.CardType.HEX:
		game_manager.prepared_hexes[card] = ready_turn
	elif card is CharmCard:
		game_manager.prepared_charms[card] = ready_turn

func _clear_zone(zone: Zone) -> void:
	if zone == null:
		return
	for card in zone.cards.duplicate():
		zone.remove_card(card)

func _reset_player_test_state(player: Player) -> void:
	if player == null:
		return
	player.starting_creature_typings.clear()
	_clear_zone(player.hand_zone)
	_clear_zone(player.deck_zone)
	_clear_zone(player.graveyard_zone)
	_clear_zone(player.abyss_zone)
	_clear_zone(player.god_zone)
	for zone in player.power_zones:
		_clear_zone(zone)
	for zone in player.frontline_zones:
		_clear_zone(zone)
	for zone in player.reserve_zones:
		_clear_zone(zone)

func _reset_test_match_state() -> void:
	_detach_test_discard_bot()
	_dismiss_zone_overlay()
	_reset_player_test_state(player1)
	_reset_player_test_state(player2)
	game_manager.restore_metamorphosis_auras()
	game_manager.prepared_hexes.clear()
	game_manager.prepared_charms.clear()
	if game_manager.has_method("_clear_pending_doorway_choice"):
		game_manager._clear_pending_doorway_choice()
	if game_manager.has_method("_clear_pending_return_to_hand_choice"):
		game_manager._clear_pending_return_to_hand_choice()
	game_manager.attack_restrictions.clear()
	game_manager.died_this_turn.clear()
	game_manager.pending_resurrections.clear()
	game_manager._pending_resurrection_choices.clear()
	game_manager.combat_destroy_events_this_turn.clear()
	game_manager.action_stack.clear()
	game_manager.resolving_stack_actions.clear()
	game_manager.consecutive_passes = 0
	game_manager.priority_player = null
	game_manager.turn_player = null
	game_manager.turn_number = 0
	game_manager._upkeep_started_turn = -1
	game_manager._upkeep_resolved_turn = -1
	game_manager._temporary_summon_cost_modifiers.clear()
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	if match_manager != null:
		match_manager.reset_runtime_state()

func _setup_test_board() -> void:
	load_featured_card_test_scenario()

func load_featured_card_test_scenario() -> void:
	_reset_test_match_state()
	var askelladen := Askelladen.new()
	var manifestations: Array[Card] = [
		ManannanMacLirActive.new(), OdinActive.new(),
	]
	var gods: Array[GodCard] = [ManannanMacLir.new(), Odin.new()]
	var jormungandr_script := load("res://scripts/cards/Creatures/JormungandrTheWorldSerpent.gd")
	var jormungandr: Card = jormungandr_script.new() if jormungandr_script != null else null
	var choices: Array[Card] = [Snowball.new(), CelestialMischief.new(), GalaTura.new(), askelladen, Banishment.new(), RazorShield.new(), TheDeluge.new(), GorgonsGaze.new(), Smite.new(), TheChainedGhostOfAthens.new(), DraugRevenant.new(), Alu.new(), Nidhoggr.new()]
	if jormungandr != null:
		choices.append(jormungandr)
	choices.append_array(manifestations)
	_show_card_selection_overlay(
		"Choose a card to test",
		choices,
		func(chosen: Card) -> void:
			if chosen is Snowball:
				load_snowball_test_scenario()
			elif chosen is CelestialMischief:
				load_celestial_mischief_test_scenario()
			elif chosen is GalaTura:
				load_gala_tura_test_scenario()
			elif chosen == askelladen:
				load_card_selection_test_scenario(true)
			elif chosen is Banishment:
				load_banishment_chains_test_scenario()
			elif chosen is RazorShield:
				load_razor_shield_test_scenario()
			elif chosen is TheDeluge:
				load_the_deluge_test_scenario()
			elif chosen is GorgonsGaze:
				load_gorgons_gaze_test_scenario()
			elif chosen is Smite:
				load_auto_pass_opposing_target_test_scenario()
			elif chosen is TheChainedGhostOfAthens:
				load_the_chained_ghost_of_athens_test_scenario()
			elif chosen is DraugRevenant:
				load_draug_revenant_test_scenario()
			elif chosen is Alu:
				load_alu_test_scenario()
			elif chosen is Nidhoggr:
				load_nidhoggr_test_scenario()
			elif jormungandr != null and chosen == jormungandr:
				load_jormungandr_test_scenario()
			else:
				load_active_god_test_scenario(gods[manifestations.find(chosen)]),
		func() -> void: forest_duel_requested.emit(), "", "Forest Duel", true, false
	)

func load_snowball_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())
	for _copy in range(7):
		_add_test_hand_card(player1, Snowball.new())
	_place_test_board_card(player2, player2.frontline_zones[2], BrownBear.new())

	for player in [player1, player2]:
		player.spend_mana(player.mana)
		player.followers = 100
		player.followers_lost = 0
		player.followers_changed.emit(player.followers)
		player.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = "Choose Mana, play Snowball in an empty friendly lane, then target the opposing Brown Bear."
	update_ui()

func load_celestial_mischief_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, GuanYu.new())
	_add_test_god(player2, Thor.new())
	for _copy in range(3):
		_add_test_hand_card(player1, CelestialMischief.new())
		_add_test_deck_card(player1, Snowball.new())
	_add_test_deck_card(player1, BrownBear.new())
	_add_test_deck_card(player1, BrownBear.new())
	_place_test_board_card(player2, player2.frontline_zones[2], BrownBear.new())

	for player in [player1, player2]:
		player.spend_mana(player.mana)
		player.gain_mana(4)
		player.followers = 100
		player.followers_lost = 0
		player.followers_changed.emit(player.followers)
		player.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = "Cast Celestial Mischief to test choosing between adding all Celestial Snowballs from your deck or gaining %d followers." % CelestialMischief.FOLLOWERS_GAIN
	update_ui()

func load_auto_pass_opposing_target_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())
	# P1 has a prepared Smite (magical) on the board -> friendly magical target.
	_place_test_prepared_card(player1, player1.reserve_zones[0], Smite.new())
	# P2 has a prepared Smite (magical) on the board -> opposing magical target.
	_place_test_prepared_card(player2, player2.reserve_zones[0], Smite.new())
	# P1 has Divine Lightning in hand to test the "opposing magical card" gate.
	_add_test_hand_card(player1, DivineLightning.new())
	# P2 has a creature so Smite (attack response) has an opposing attacker.
	_place_test_board_card(player2, player2.frontline_zones[2], BrownBear.new())
	# Siren's Song case: P1 takes control of P2's creature; the Smite on P1
	# should still be offered because the creature is opposing by ownership.
	_add_test_hand_card(player1, SirensSong.new())
	_place_test_board_card(player2, player2.frontline_zones[3], BrownBear.new())

	for player in [player1, player2]:
		player.spend_mana(player.mana)
		player.gain_mana(20)
		player.followers = 100
		player.followers_lost = 0
		player.followers_changed.emit(player.followers)
		player.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	game_manager.turn_number = 2
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = "Auto-pass test: P2 has a magical card, so Divine Lightning is offered. Remove P2's prepared Smite (graveyard) to see it auto-pass. Siren's Song the P2 bear, then attack to test Smite still queries."
	update_ui()

func load_active_god_test_scenario(god: GodCard) -> void:
	_reset_test_match_state()
	_add_test_god(player1, god)
	_add_test_god(player2, Thor.new())
	_add_test_power(player1, 0, TakeTheField.new())
	_place_test_board_card(player1, player1.frontline_zones[0], BrownBear.new())
	var opposing_creature := HariiWarrior.new()
	_place_test_board_card(player2, player2.frontline_zones[1], opposing_creature)
	_place_test_board_card(player2, player2.frontline_zones[3], BrownBear.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_hidden_creature(player2, player2.reserve_zones[4], BrownBear.new())

	var instructions := "Choose Mana during upkeep, then unlock Take the Field. "
	for player in [player1, player2]:
		player.spend_mana(player.mana)
		player.gain_mana(20)
		player.followers = 100
		player.followers_lost = 0
		player.has_summoned_this_turn = false
	if god is ManannanMacLir:
		_place_test_board_card(player1, player1.reserve_zones[0], HildskjalfThroneOfOdin.new())
		instructions += "The Returning Tide sends face-up creatures on both sides back to hand. Check the hidden Bear in P2's reserve and the Throne in P1's reserve."
	elif god is Odin:
		player1.followers = 74
		player1.followers_lost = 34
		_add_test_hand_card(player1, BrownBear.new())
		_add_test_hand_card(player1, HeavySnow.new())
		_add_test_hand_card(player1, DivineLightning.new())
		_add_test_hand_card(player1, HariiWarrior.new())
		_add_test_deck_card(player1, Huginn.new())
		_add_test_deck_card(player1, Muninn.new())
		_add_test_deck_card(player1, RavenStorm.new())
		instructions += "Choose three discards. Odin starts at 34 STR and RES. Spend one mana per Raven you choose for The Unkindness."
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = instructions
	update_ui()

func load_tactic_token_test_scenario() -> void:
	_reset_test_match_state()
	var guan_yu := GuanYu.new()
	guan_yu.tactic_counters = 4
	_add_test_god(player1, guan_yu)
	_add_test_god(player2, Thor.new())

	var jiang_ziya := JiangZiyaFisherOfKings.new()
	jiang_ziya.tactic_counters = 2
	_place_test_board_card(player1, player1.frontline_zones[1], jiang_ziya)
	var guan_yu_active := GuanYuActive.new()
	guan_yu_active.tactic_counters = 7
	_place_test_board_card(player1, player1.frontline_zones[2], guan_yu_active)

	# Fill in the remaining counts, including zero and the numeric overflow display.
	var tower_counts: Array[int] = [0, 1, 3, 5, 6, 8]
	var tower_zones: Array[Zone] = [
		player1.reserve_zones[0], player1.reserve_zones[1], player1.reserve_zones[2],
		player1.reserve_zones[3], player1.reserve_zones[4], player1.frontline_zones[4],
	]
	for index in range(tower_counts.size()):
		var tower := Watchtower.new()
		tower.tactic_counters = tower_counts[index]
		_place_test_board_permanent(player1, tower_zones[index], tower)

	_place_test_board_card(player2, player2.frontline_zones[1], BrownBear.new())
	_place_test_hidden_creature(player2, player2.frontline_zones[3], BrownBear.new())
	_add_test_deck_card(player1, Gilgamesh.new())
	_add_test_deck_card(player2, BrownBear.new())

	for player: Player in [player1, player2]:
		player.spend_mana(player.mana)
		player.gain_mana(20)
		player.followers = 100
		player.followers_changed.emit(player.followers)
		player.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Tactic Token Test. The board shows counts from 0 to 8. "
		+ "Hover over a coin stack to see its count. Choose Mana, then hover over Guan Yu, Active God "
		+ "and click his Manoeuvre badge to move a token to another card."
	)
	update_ui()

func load_thor_active_vs_gullinbursti_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Thor.new())
	_add_test_god(player2, Freyja.new())

	# Thor, Active God stands alone in P1's frontline, aggressive stance —
	# the Champion's Call default. Patron's Hand covers P1's followers and
	# humans at Speed 4.
	var thor_active := ThorActive.new()
	_place_test_board_card(player1, player1.frontline_zones[2], thor_active, Card.CreatureMode.AGGRESSIVE)

	# Gullinbursti alone for P2: Speed 4 with Dodge ("Cannot be attacked by
	# slower creatures"). Intercepting is not attacking, so Thor Active
	# (Speed 1, intercept at Speed 4) may still step in front of its attacks.
	_place_test_board_card(player2, player2.frontline_zones[2], Gullinbursti.new(), Card.CreatureMode.AGGRESSIVE)

	player1.spend_mana(player1.mana)
	player1.gain_mana(20)
	player2.spend_mana(player2.mana)
	player2.gain_mana(20)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Thor Active vs Gullinbursti. Choose an upkeep option, then end the turn. "
		+ "On P2's turn, attack P1's Followers with Gullinbursti: the Intercept? prompt should offer Thor, Active God, "
		+ "because Dodge (\"cannot be attacked by slower creatures\") does not stop an interceptor. "
		+ "Intercepting with Aggressive Thor is STR 40 vs STR 24, so Gullinbursti dies and Thor survives. "
		+ "Gullinbursti may also attack Thor Active directly (Speed 4 vs Speed 1 passes Dodge on the attacker side)."
	)
	update_ui()

func load_pai_long_cursor_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())

	# A temporary board copy is ascended in place, leaving the real ascended god in
	# P1's god slot with the exact card name "Pai Long" that the badge handler expects.
	var ascended_pai_long := PaiLongAutumnKing.new()
	_place_test_board_card(player1, player1.frontline_zones[4], ascended_pai_long)
	game_manager.ascend_creature(ascended_pai_long, player1)

	# The normal copy stays in hand so Stormcloud can be triggered by a normal summon.
	_add_test_hand_card(player1, PaiLongAutumnKing.new())
	_add_test_hand_card(player1, HeavySnow.new())
	_add_test_hand_card(player1, Storm.new())
	_add_test_hand_card(player1, Drought.new())

	# Weather targets for Stormcloud, plus non-Weather cards for the ascended draw.
	_add_test_deck_card(player1, Drought.new())
	_add_test_deck_card(player1, Storm.new())
	_add_test_deck_card(player1, BrownBear.new())
	_add_test_deck_card(player1, GiantMasterArchitect.new())
	_add_test_deck_card(player1, HeroicStand.new())

	_place_test_board_card(player2, player2.frontline_zones[2], MinotaurFootsoldier.new(), Card.CreatureMode.DEFENSIVE)
	_add_test_hand_card(player2, DivineLightning.new())
	_add_test_deck_card(player2, BrownBear.new())
	_add_test_deck_card(player2, Berserker.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(20)
	player2.spend_mana(player2.mana)
	player2.gain_mana(12)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Pai Long Cursor Test. P1's god slot holds ascended Pai Long, and P1 also has a normal Pai Long, Autumn King in hand. "
		+ "Choose Mana for upkeep. Hover P1's god slot to reveal Pai Long's badge and click it. "
		+ "With multiple Weather spells in hand, the ascended ability first opens a normal click-to-select fan to choose which Weather to discard; the deck picker then uses the weather-emblem cursor. "
		+ "Cancel or pick a card. Then summon Pai Long, Autumn King from hand into an empty frontline lane: Stormcloud should open the Weather picker with the same weather-emblem cursor. "
		+ "Heavy Snow, Storm, and Drought in hand are Weather discard fuel. Both selection cursors should use PaiLongWeatherEmblemCursor.png, not the badge art."
	)
	update_ui()

func load_hermes_psychopompus_wings_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, HermesPsychopompus.new())
	_add_test_god(player2, Thor.new())

	# Face-up, awake friendly creatures for Wings of the Departed to target.
	_place_test_board_card(player1, player1.frontline_zones[1], HariiWarrior.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.frontline_zones[2], Enkidu.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player2, player2.frontline_zones[2], Gullinbursti.new(), Card.CreatureMode.DEFENSIVE)

	# Four Ghosts in P1's grave cap the mana payment at 4. The Brown Bear is a
	# non-Ghost control: it must not raise the cap.
	_add_test_graveyard_card(player1, Edimmu.new())
	_add_test_graveyard_card(player1, TheChainedGhostOfAthens.new())
	_add_test_graveyard_card(player1, GidimEnsi.new())
	_add_test_graveyard_card(player1, Caleuche.new())
	_add_test_graveyard_card(player1, BrownBear.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(12)
	player2.spend_mana(player2.mana)
	player2.gain_mana(12)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Hermes Psychopompos - Wings of the Departed Test. Choose Mana for upkeep, then click P1's god slot. "
		+ "Call of the Crossing is disabled (no Ghosts in P1's deck); Wings of the Departed is ready. "
		+ "Pick a face-up friendly creature, then spend 1-4 mana: the grave has 4 Ghosts, so the cap is 4 "
		+ "even though P1 has 12 mana. The buff lasts until end of turn."
	)
	update_ui()

func load_hermes_dodge_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Hermes.new())
	_add_test_god(player2, Thor.new())
	_add_test_power(player1, 0, AspectShift.new(), false)

	_place_test_board_card(player1, player1.frontline_zones[0], HariiWarrior.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.frontline_zones[1], Asaruludu.new())
	_place_test_board_card(player1, player1.frontline_zones[2], Enkidu.new())
	_place_test_board_card(player2, player2.frontline_zones[0], Gullinbursti.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_hidden_creature(player1, player1.reserve_zones[2], BrownBear.new())
	_place_test_hidden_creature(player2, player2.reserve_zones[2], MinotaurFootsoldier.new())
	_place_test_prepared_card(player2, player2.reserve_zones[3], Smite.new())

	_add_test_hand_card(player1, Metamorphosis.new())
	_add_test_hand_card(player1, OccultSingularity.new())
	# Enkidus in hand for both players.
	_add_test_hand_card(player1, Enkidu.new())
	_add_test_hand_card(player1, Enkidu.new())
	_add_test_hand_card(player2, Enkidu.new())
	_add_test_hand_card(player2, Enkidu.new())

	# Ghost/Spirit cards for Hermes Psychopompos: graveyard copies pay for Wings of the Departed,
	# while deck copies are Call of the Crossing targets paid for with hand discards.
	_add_test_graveyard_card(player1, Edimmu.new())
	_add_test_graveyard_card(player1, TheChainedGhostOfAthens.new())

	_add_test_deck_card(player1, BrownBear.new())
	_add_test_deck_card(player1, Gawain.new())
	_add_test_deck_card(player1, Edimmu.new())
	_add_test_deck_card(player1, TheChainedGhostOfAthens.new())
	_add_test_deck_card(player2, BrownBear.new())
	player1.record_starting_creature_typings([RavenStorm.new()]) # Card Test Reinforcements.

	player1.spend_mana(player1.mana)
	player1.gain_mana(12)
	player2.spend_mana(player2.mana)
	player2.gain_mana(12)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Choose an upkeep option, then cast Metamorphosis and search for Knight or Raven. "
		+ "Reveal a reserve creature to see it gain the chosen typing. Cast Occult Singularity to remove the Aura. "
		+ "Aspect Shift is locked in P1's first power slot: unlock for 4 to become Hermes Psychopompos, then use Call of the Crossing on a Ghost/Spirit in deck by spending 1 mana and discarding a creature of the same Lvl, or Wings of the Departed with the Ghost/Spirit cards in your grave. Return to Form shifts back for 4. "
		+ "You can also use Hermes's Deceptive Speed to test Dodge against Gullinbursti. "
		+ "On P1's next turn, attack P2's Followers with Enkidu to test Guardian. Then attack with Asaruludu to test Smite against Asaruludu himself."
	)
	update_ui()

func load_apotheosis_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, GuanYu.new())
	_add_test_god(player2, Thor.new())

	var enki := EnkiLordOfEridu.new()
	var fenrir := Fenrir.new()
	var pai_long := PaiLongAutumnKing.new()
	_place_test_board_card(player1, player1.frontline_zones[0], enki, Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.frontline_zones[2], fenrir, Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.frontline_zones[4], pai_long, Card.CreatureMode.AGGRESSIVE)

	_add_test_hand_card(player1, Apotheosis.new())
	_add_test_hand_card(player1, Apotheosis.new())
	_add_test_hand_card(player1, Apotheosis.new())
	_add_test_hand_card(player1, BrownBear.new())
	_add_test_hand_card(player1, HeavySnow.new())
	_add_test_hand_card(player2, BrownBear.new())
	_add_test_hand_card(player2, HeroicStand.new())
	_add_test_hand_card(player2, Dromi.new())
	_add_test_hand_card(player2, Sap.new())
	_add_test_hand_card(player2, HeavySnow.new())

	_add_test_deck_card(player1, BrownBear.new())
	_add_test_deck_card(player1, GiantMasterArchitect.new())
	_add_test_deck_card(player1, AsagTheDestroyer.new())
	_add_test_deck_card(player2, AsagTheDestroyer.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(8)
	player2.spend_mana(player2.mana)
	player2.gain_mana(8)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Apotheosis Test Scenario. P1 has Enki, Fenrir, and Pai Long on the field, plus 3 Apotheosis in hand. "
		+ "Cast Apotheosis on any of them to test ascension. P2 has Dromi and Sap hexes plus weather to test Enki's hex immunity; Dromi can attach to Enki but has no effect while Enki remains immune to hexes."
	)
	update_ui()

func load_changeling_exchange_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, GuanYu.new())
	_add_test_god(player2, Thor.new())

	# P1 board: a Brown Bear you control - this is the creature you will give away.
	var friendly_bear := BrownBear.new()
	_place_test_board_card(player1, player1.frontline_zones[0], friendly_bear, Card.CreatureMode.AGGRESSIVE)
	# P2 board: an enemy Minotaur Footsoldier - this is the creature you will take.
	var enemy_minotaur := MinotaurFootsoldier.new()
	_place_test_board_card(player2, player2.frontline_zones[0], enemy_minotaur, Card.CreatureMode.AGGRESSIVE)

	# P1 hand: The Changeling Exchange costs 2 mana.
	_add_test_hand_card(player1, TheChangelingExchange.new())
	_add_test_hand_card(player2, HeroicStand.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(2)
	player2.spend_mana(player2.mana)
	player2.gain_mana(8)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"The Changeling Exchange Test Scenario. P1 (you) controls GuanYu and a Brown Bear in frontline 1. "
		+ "P2 controls Thor and a Minotaur Footsoldier in frontline 1. "
		+ "You have The Changeling Exchange (2 mana) in hand. "
		+ "Cast it: first choose your Brown Bear to give to P2, then choose P2's Minotaur Footsoldier to take. "
		+ "Control of the two creatures swaps permanently. Verify each creature's controller changed after resolution."
	)
	update_ui()

func load_ragnarok_animation_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())
	for player in [player1, player2]:
		_add_test_power(player, 0, Ragnarok.new(), false)
		# Fill every lane with non-token cards so each departure has artwork.
		var frontline: Array[Card] = [BrownBear.new(), HariiWarrior.new(), MinotaurFootsoldier.new(), Pegasus.new(), Berserker.new()]
		for lane in range(frontline.size()):
			_place_test_board_card(player, player.frontline_zones[lane], frontline[lane])
		# Non-creatures exercise Ragnarok's full field wipe as well as the hunt.
		_place_test_board_permanent(player, player.reserve_zones[0], Watchtower.new())
		_place_test_board_permanent(player, player.reserve_zones[1], HildskjalfThroneOfOdin.new())
		_place_test_board_permanent(player, player.reserve_zones[2], AnointingStatue.new())
		_place_test_prepared_card(player, player.reserve_zones[3], HeroicStand.new())
		_place_test_prepared_card(player, player.reserve_zones[4], HeroicStand.new())
		var hand: Array[Card] = [
			BrownBear.new(), HariiWarrior.new(), HeroicStand.new(),
			DivineLightning.new(), OccultSingularity.new(), FiresOfJudgment.new(),
		]
		for card in hand:
			_add_test_hand_card(player, card)
		# Leave follow-up draws available without an empty-deck interruption.
		for _copy in range(3):
			_add_test_deck_card(player, BrownBear.new())
			_add_test_deck_card(player, HariiWarrior.new())
			_add_test_deck_card(player, HeroicStand.new())
		player.spend_mana(player.mana)
		player.gain_mana(40)
		player.followers = 100
		player.followers_changed.emit(player.followers)
		player.has_summoned_this_turn = false
		player.has_summoned_structure_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.turn_number = 1
	game_manager.start_turn()
	_test_discard_bot = ThorPracticeBot.new()
	_test_discard_bot.prompt_types_only = ["ragnarok_discard"]
	_test_discard_bot.attach(game_manager, match_manager, BotGameInput.new(match_manager, 1), 1)
	_open_upkeep_choice_window()
	_match_action_message = (
		"Ragnarok Animation Test. Choose Mana for upkeep, then unlock Ragnarok (12 mana). "
		+ "Both fields are full: 20 cards across all frontline and reserve slots, including structures and prepared magic. "
		+ "Both players start with 6 cards in hand. Choose your one discard; the opponent bot discards automatically. "
		+ "Gods and powers survive. Reopen Card Test to reset the scene."
	)
	update_ui()

func load_card_selection_test_scenario(test_askelladen: bool = false) -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())
	for player in [player1, player2]:
		_add_test_power(player, 0, CallOfTheValkyrie.new(), true)
		# Eighteen legal targets exercise both a crowded fan and scrolling.
		for _copy in range(3):
			_add_test_graveyard_card(player, Berserker.new())
			_add_test_graveyard_card(player, HariiWarrior.new())
			_add_test_graveyard_card(player, HariiFransiscan.new())
			_add_test_graveyard_card(player, HariiJarl.new())
			_add_test_graveyard_card(player, ValkyrieWarrior.new())
			_add_test_graveyard_card(player, Askelladen.new())
		# These remain visible in the pile viewer but must not be selectable
		# by Call of the Valkyrie (wrong type/culture).
		_add_test_graveyard_card(player, BrownBear.new())
		_add_test_graveyard_card(player, DivineLightning.new())
		_add_test_deck_card(player, BrownBear.new())
		_add_test_deck_card(player, Berserker.new())
		_add_test_deck_card(player, HeroicStand.new())
		_add_test_hand_card(player, HeroicStand.new())
		_add_test_hand_card(player, FiresOfJudgment.new())
		_add_test_hand_card(player, DivineLightning.new())
		_add_test_hand_card(player, OccultSingularity.new())
		# Prepared magical targets retain normal opponent concealment.
		_place_test_prepared_card(player, player.reserve_zones[0], HeroicStand.new())
		_place_test_prepared_card(player, player.frontline_zones[0], HeroicStand.new())
		# Keep visible targets on both sides for the meteor storm animation.
		var frontline_creature: Card = HariiWarrior.new()
		if test_askelladen and player == player1:
			frontline_creature = Askelladen.new()
		_place_test_board_card(player, player.frontline_zones[2], frontline_creature)
		_place_test_board_card(player, player.reserve_zones[2], BrownBear.new())
		player.spend_mana(player.mana)
		player.gain_mana(40)
		player.followers = 100
		player.followers_changed.emit(player.followers)
		player.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Card Selection Fan Test. Choose Mana for upkeep, then activate the unlocked Call of the Valkyrie. "
		+ "Cast Fires of Judgment from either player's hand to test the meteor storm against the opposing board. "
		+ "Activate Divine Lightning and target a prepared magical card to test the separate lightning strike. "
		+ "Cast Occult Singularity to lift and swing all four magical cards into its pink aura, then send the spell to grave before they tumble after it. "
		+ "Each player has 18 Norse Warrior targets in their graveyard and 40 starting mana. "
		+ "Choose a card and pass priority to prime it; reopen the power to test smaller fans as targets leave. "
		+ "Open the graveyard to compare the pile viewer, including the two ineligible cards."
	)
	if test_askelladen:
		_show_retreat_arrow_style_toggle()
		_match_action_message = (
			"Choose Mana, then activate Call of the Valkyrie to see the light-blue glow "
			+ "around the graveyard choices before you pick one. "
			+ "Attack the opposing Harii Warrior with Askelladen to test Tactical Retreat. "
			+ "Hover Retreat or Fight to preview the arrows; use the button in the lower-left "
			+ "corner to switch between the revised targeting art and the older arrows."
		)
	update_ui()

func load_gala_tura_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())

	# P1 controls Gala-Tura. When it is destroyed, its Water of Life destroyed
	# trigger offers up to 3 graveyard creatures to return to the bottom of the deck.
	var gala_tura := GalaTura.new()
	_place_test_board_card(player1, player1.frontline_zones[2], gala_tura)
	_place_test_board_card(player2, player2.frontline_zones[2], ValkyrieWarrior.new())

	# Valid targets: creatures in P1's graveyard (not Gala-Tura itself, not a god).
	for _copy in range(3):
		_add_test_graveyard_card(player1, Berserker.new())
		_add_test_graveyard_card(player1, HariiWarrior.new())
		_add_test_graveyard_card(player1, BrownBear.new())
	# Ineligible targets: a non-creature and a god.
	_add_test_graveyard_card(player1, DivineLightning.new())
	_add_test_graveyard_card(player2, Thor.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(40)
	player2.spend_mana(player2.mana)
	player2.gain_mana(40)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Choose Mana, then attack the opposing Valkyrie Warrior with Gala-Tura. "
		+ "Pass priority to resolve combat and open Water of Life. "
		+ "Check the light-blue glow before choosing up to 3 graveyard creatures, then click Submit or Decline."
	)
	update_ui()

func load_razor_shield_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, ManannanMacLir.new())
	_add_test_god(player2, Thor.new())

	# Razor Shield sandbox: Afanc (20 STR / 40 RES) picks the shield up from
	# hand so the STR-becomes-RES combat replacement is easy to verify.
	var afanc := Afanc.new()
	_place_test_board_card(player1, player1.frontline_zones[2], afanc)
	_add_test_hand_card(player1, RazorShield.new())
	_place_test_board_card(player2, player2.frontline_zones[2], ValkyrieWarrior.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player2, player2.frontline_zones[3], Berserker.new())
	# Keep the upkeep draw option stable if the sandbox runs longer.
	_add_test_deck_card(player1, BrownBear.new())
	_add_test_deck_card(player1, PictishBeast.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(40)
	player2.spend_mana(player2.mana)
	player2.gain_mana(40)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Choose Mana, then play Razor Shield from your hand onto Afanc. "
		+ "Afanc's RES becomes 45, and while it is in combat its STR is treated as its RES: "
		+ "attacking the defensive Valkyrie Warrior (RES 21) destroys it, "
		+ "attacking the aggressive Berserker (STR 17) destroys it and P2 loses 28 Followers, "
		+ "and attacking Thor deals 45 Followers when nothing intercepts."
	)
	update_ui()

func load_void_whorl_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())

	# Void visual sandbox: BitMeseri can target either side of the field.
	# Empty Abyss piles make each arrival easy to verify at its owner's gate.
	_place_test_board_card(player1, player1.frontline_zones[1], BrownBear.new())
	_place_test_board_card(player1, player1.frontline_zones[3], PictishBeast.new())
	_place_test_board_card(player1, player1.reserve_zones[2], Pegasus.new())
	_place_test_board_card(player2, player2.frontline_zones[1], MinotaurFootsoldier.new())
	_place_test_board_card(player2, player2.frontline_zones[3], Berserker.new())
	_place_test_board_card(player2, player2.reserve_zones[2], BrownBear.new())
	for player in [player1, player2]:
		for _copy in range(3):
			_add_test_hand_card(player, BitMeseri.new())

	# An unlocked power also exercises voiding from the deck's position.
	_add_test_power(player1, 0, WalkOfTheSage.new(), true)
	_add_test_deck_card(player1, Nimue.new())
	_add_test_deck_card(player1, Lailoken.new())

	# Keep draw/upkeep choices stable if the sandbox runs longer.
	_add_test_deck_card(player1, BrownBear.new())
	_add_test_deck_card(player1, PictishBeast.new())
	_add_test_deck_card(player1, TheWhiteSerpent.new())
	_add_test_deck_card(player1, HeroicStand.new())
	_add_test_deck_card(player2, BrownBear.new())
	_add_test_deck_card(player2, Berserker.new())
	_add_test_deck_card(player2, TheWhiteSerpent.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(20)
	player2.spend_mana(player2.mana)
	player2.gain_mana(20)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Void Whorl Test. Choose Mana for upkeep, then cast BitMeseri from hand and target a creature on either side. "
		+ "Pass priority to resolve it: the purple whorl should appear at the creature's former position and in its owner's Abyss gate. "
		+ "Both players have three BitMeseri and 20 starting mana for repeated tests. "
		+ "P1 also has unlocked Walk of the Sage: pay 2 mana to void Nimue or Lailoken from the deck and check the deck-position whorl."
	)
	update_ui()

func load_banishment_chains_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())

	# P1 prepares a Mead of Poetry so it can be activated to create a stack target.
	_place_test_prepared_card(player1, player1.reserve_zones[1], MeadOfPoetry.new())

	# P2 prepares Banishment so it can respond to P1's Mead activation.
	_place_test_prepared_card(player2, player2.reserve_zones[1], Banishment.new())

	_add_test_hand_card(player1, MeadOfPoetry.new())
	_add_test_hand_card(player2, Banishment.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(8)
	player2.spend_mana(player2.mana)
	player2.gain_mana(8)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Banishment Chains Test. Choose Mana for upkeep, then activate P1's prepared Mead of Poetry. "
		+ "P2's prepared Banishment should show purple chains on the Mead while aiming, solid on commit, and void with it."
	)
	update_ui()

func load_harii_jarl_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())

	# Player 1 gets a clean Warband test: summon Jarl into an empty board,
	# then click from multiple Harii in hand with plenty of open zones.
	_add_test_hand_card(player1, HariiJarl.new())
	_add_test_hand_card(player1, HariiWarrior.new())
	_add_test_hand_card(player1, HariiFransiscan.new())
	_add_test_hand_card(player1, HariiShaman.new())
	_add_test_hand_card(player1, BrownBear.new())
	_add_test_deck_card(player1, HeroicStand.new())
	_add_test_deck_card(player1, FallOfTheMighty.new())

	# A little opposing board presence helps keep the scene readable
	# without consuming Warband summon space.
	_place_test_board_card(player2, player2.frontline_zones[1], BrownBear.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player2, player2.reserve_zones[1], MinotaurFootsoldier.new(), Card.CreatureMode.AGGRESSIVE)
	_add_test_hand_card(player2, DivineLightning.new())
	_add_test_deck_card(player2, Berserker.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(20)
	player2.spend_mana(player2.mana)
	player2.gain_mana(12)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Harii Jarl Test Scenario. Choose Mana first, then play Harii Jarl from hand onto any empty friendly zone. "
		+ "Warband should open click selection with the Harii Jarl custom cursor, letting you pick up to two targets from Harii Warrior, Harii Fransiscan, and Harii Shaman. "
		+ "Right-click should finish early using the normal target-cancel flow."
	)
	update_ui()

func load_badge_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())

	var badge_attacker: Card = HariiWarrior.new()
	_place_test_board_card(player1, player1.frontline_zones[2], badge_attacker, Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.reserve_zones[2], BrownBear.new(), Card.CreatureMode.DEFENSIVE)

	# Enemy targets cover attack glows and equipment action affordances while keeping the board easy to scan.
	_place_test_board_card(player2, player2.frontline_zones[0], BrownBear.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player2, player2.frontline_zones[1], MinotaurFootsoldier.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_board_permanent(player2, player2.frontline_zones[2], BeardedAxe.new())
	_place_test_board_permanent(player2, player2.frontline_zones[3], WardingStone.new())
	_place_test_board_permanent(player2, player2.reserve_zones[2], RunicShortsword.new())

	_add_test_hand_card(player1, HeroicStand.new())
	_add_test_hand_card(player1, FallOfTheMighty.new())
	_add_test_hand_card(player1, Berserker.new())
	_add_test_deck_card(player1, BrownBear.new())
	_add_test_deck_card(player1, MinotaurFootsoldier.new())

	_add_test_hand_card(player2, DivineLightning.new())
	_add_test_hand_card(player2, HeroicStand.new())
	_add_test_deck_card(player2, BrownBear.new())
	_add_test_deck_card(player2, Berserker.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(12)
	player2.spend_mana(player2.mana)
	player2.gain_mana(12)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	selected_attacker = badge_attacker
	_match_action_message = (
		"Badge Test Scenario. Harii Warrior starts selected on turn 2 so attack-target glows render immediately. "
		+ "Choose Mana first to make the actions live, then reselect Harii Warrior if the selection is cleared. "
		+ "Brown Bear, Minotaur Footsoldier, and Warding Stone should show red attack-target glows instead of centered attack badges. "
		+ "Bearded Axe should show the attack glow plus the steal glove affordance, and Runic Shortsword in reserve gives a second legal enemy equipment steal target for checking equipment action spacing on a lower row."
	)
	update_ui()

func load_clean_start_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, GuanYu.new())
	_add_test_god(player2, Thor.new())

	# Fresh opening hands only: no seeded board, no prepared cards, no active powers.
	_add_test_hand_card(player1, Berserker.new())
	_add_test_hand_card(player1, BrownBear.new())
	_add_test_hand_card(player1, HeroicStand.new())
	_add_test_hand_card(player1, HariiWarrior.new())
	_add_test_hand_card(player1, FallOfTheMighty.new())

	_add_test_hand_card(player2, MinotaurFootsoldier.new())
	_add_test_hand_card(player2, BrownBear.new())
	_add_test_hand_card(player2, HeroicStand.new())
	_add_test_hand_card(player2, Berserker.new())
	_add_test_hand_card(player2, DivineLightning.new())

	# Small known decks so draw/upkeep remains deterministic while staying low-complexity.
	_add_test_deck_card(player1, BrownBear.new())
	_add_test_deck_card(player1, MinotaurFootsoldier.new())
	_add_test_deck_card(player1, HeroicStand.new())
	_add_test_deck_card(player1, Berserker.new())

	_add_test_deck_card(player2, BrownBear.new())
	_add_test_deck_card(player2, MinotaurFootsoldier.new())
	_add_test_deck_card(player2, HeroicStand.new())
	_add_test_deck_card(player2, Berserker.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(8)
	player2.spend_mana(player2.mana)
	player2.gain_mana(8)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Clean Start Scenario. Fresh game state with gods, empty boards, simple opening hands, and no seeded powers, summons, or queued effects. "
		+ "Choose an upkeep option first, then test priority windows from a plain opening turn."
	)
	update_ui()

func load_thor_vs_tiamat_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Thor.new())
	_add_test_god(player2, TiamatThePrimordial.new())

	# Thor (P1)
	_add_test_hand_card(player1, Berserker.new())
	_add_test_hand_card(player1, HariiWarrior.new())

	# Tiamat (P2)
	# She should have Take the Field and some Demons in hand
	_add_test_hand_card(player2, TakeTheField.new())
	_add_test_hand_card(player2, Alu.new())
	_add_test_hand_card(player2, Rabisu.new())
	_add_test_hand_card(player2, Asakku.new())

	# Tiamat replaces her power slots with Ancient Demons and Dragons
	_add_test_tiamat_slot_creature(player2, 0, Anzu.new())
	_add_test_tiamat_slot_creature(player2, 1, LesserMushussu.new())
	_add_test_tiamat_slot_creature(player2, 2, SulakTheUnclean.new())

	# Seed some board for testing
	_place_test_board_card(player1, player1.frontline_zones[0], MinotaurFootsoldier.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player2, player2.frontline_zones[0], GududPriest.new(), Card.CreatureMode.DEFENSIVE)

	player1.spend_mana(player1.mana)
	player1.gain_mana(15)
	player2.spend_mana(player2.mana)
	player2.gain_mana(15)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.start_turn()
	_open_upkeep_choice_window()
	
	_match_action_message = "Thor vs Tiamat Scenario. Tiamat has Take the Field and Ancient Demons in hand. Thor is ready to fight."
	update_ui()

func load_tiamat_ragnarok_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, TiamatThePrimordial.new())
	_add_test_god(player2, Thor.new())

	# Tiamat replaces her power slots with Ancient Demons and Dragons. The first two slots
	# hold multiple creatures so the Matriarch stack visuals and chain release are easy to test.
	_add_test_tiamat_slot_creature(player1, 0, Anzu.new())
	_add_test_tiamat_slot_creature(player1, 0, Asakku.new())
	_add_test_tiamat_slot_creature(player1, 1, Alu.new())
	_add_test_tiamat_slot_creature(player1, 1, Rabisu.new())
	_add_test_tiamat_slot_creature(player1, 2, LesserMushussu.new())
	_add_test_tiamat_slot_creature(player1, 2, SulakTheUnclean.new())

	# Thor keeps Ragnarok locked so the opposing reset button fires when unlocked.
	_add_test_power(player2, 0, Ragnarok.new(), false)

	# Seed both battlefields so Ragnarok has visible payoff once it is activated.
	_place_test_board_card(player1, player1.frontline_zones[0], GududPriest.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.reserve_zones[0], BrownBear.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player2, player2.frontline_zones[0], Berserker.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player2, player2.reserve_zones[0], MinotaurFootsoldier.new(), Card.CreatureMode.DEFENSIVE)

	# A couple of visible follow-ups make it easy to test Matriarch Rule versus normal draw.
	_add_test_hand_card(player1, HeroicStand.new())
	_add_test_hand_card(player1, BrownBear.new())
	_add_test_deck_card(player1, GududPriest.new())
	_add_test_deck_card(player1, BrownBear.new())

	_add_test_hand_card(player2, BrownBear.new())
	_add_test_hand_card(player2, HeroicStand.new())
	_add_test_deck_card(player2, Berserker.new())
	_add_test_deck_card(player2, BrownBear.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(10)
	player2.spend_mana(player2.mana)
	player2.gain_mana(12)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Tiamat vs Thor / Ragnarok Scenario. Choose an upkeep option first.  |  "
		+ "Tiamat - your three power slots are filled with face-up Ancient Demons and Dragons. The slot chains should remain over each stack until that slot is emptied into your hand.  |  "
		+ "Matriarch Rule - choose it on upkeep to add one slotted creature to hand instead of drawing, then repeat on later turns until a slot is empty and its chain disappears.  |  "
		+ "Thor - Ragnarok is locked on the opposing side; unlock it to destroy all cards in the frontline and reserve.  |  "
		+ "Board - Gudud Priest and Brown Bear give Tiamat simple bodies to preserve or sacrifice, while Thor starts with Berserker and Minotaur Footsoldier so the wipe has obvious results."
	)
	update_ui()

func load_t_card_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, TezcatlipocaTheSmokingMirror.new())
	_add_test_god(player2, Thor.new())

	# P1 board: the alphabetical T-range package is live immediately. Brown Bear is the
	# clean sacrifice for Tezcatlipoca Blasphemer, White Serpent is ready to answer an
	# enemy target, and Nagual is support for Tezcatlipoca's mana passive.
	_place_test_board_card(player1, player1.frontline_zones[0], TezcatlipocaBlasphemer.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.frontline_zones[1], BrownBear.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.reserve_zones[0], TheWhiteSerpent.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player1, player1.reserve_zones[1], Nagual.new(), Card.CreatureMode.DEFENSIVE)

	# P1 prepared cards: The Inferno should punish the next enemy attack, and The Deluge
	# should wipe physical cards the next time a creature or structure is summoned.
	_place_test_prepared_card(player1, player1.reserve_zones[2], TheInferno.new())
	_place_test_prepared_card(player1, player1.reserve_zones[3], TheDeluge.new())

	# P1 hand/deck: an extra White Serpent gives you a deliberate Deluge trigger later,
	# with extra T-range copies in deck for follow-up draws.
	_add_test_hand_card(player1, TheWhiteSerpent.new())
	_add_test_deck_card(player1, TezcatlipocaBlasphemer.new())
	_add_test_deck_card(player1, TheWhiteSerpent.new())

	# P2 board: an enemy Tezcatlipoca Blasphemer plus sacrifice fodder lets White Serpent
	# answer a targeted Blood Magic activation, while the frontline is loaded for Inferno.
	_place_test_board_card(player2, player2.frontline_zones[0], BrownBear.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player2, player2.frontline_zones[1], MinotaurFootsoldier.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player2, player2.reserve_zones[0], TezcatlipocaBlasphemer.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player2, player2.reserve_zones[1], BrownBear.new(), Card.CreatureMode.DEFENSIVE)

	# P2 prepared/hand: the prepared Heroic Stand is the clean magical target for your
	# Blood Magic, and the hand creature is the deliberate Deluge trigger after the other tests.
	_place_test_prepared_card(player2, player2.reserve_zones[2], HeroicStand.new())
	_add_test_hand_card(player2, BrownBear.new())
	_add_test_hand_card(player2, HeroicStand.new())
	_add_test_deck_card(player2, BrownBear.new())
	_add_test_deck_card(player2, Berserker.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(12)
	player2.spend_mana(player2.mana)
	player2.gain_mana(12)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"T-Range Scenario: Tezcatlipoca Blasphemer through The White Serpent alphabetically. Choose an upkeep option first.  |  "
		+ "God - Tezcatlipoca, the Smoking Mirror leads P1. Use Nagual's shapeshift on your reserve to start building Tonal Mastery tokens before moving on to the other tests.  |  "
		+ "Board - Your Tezcatlipoca Blasphemer starts on the frontline with a Brown Bear beside it as sacrifice fodder, while The White Serpent is already face-up in reserve so it can answer enemy targeting.  |  "
		+ "Blood Magic - Enemy Heroic Stand is already prepared in reserve as the clean magical target for your Tezcatlipoca Blasphemer. Sacrifice your Brown Bear to destroy it. Then pass the turn so the opposing Tezcatlipoca Blasphemer can try to target your prepared Inferno or Deluge, and respond with The White Serpent's Shift Medicine.  |  "
		+ "Prepared - The Inferno and The Deluge are already prepared on your side. Let P2 declare an attack to trigger The Inferno and burn down its frontline, then have P2 summon the Brown Bear from hand when you are ready for The Deluge to wipe all physical cards.  |  "
		+ "Hand - A second The White Serpent is in your hand for a follow-up summon or a deliberate Deluge trigger if you want to fire it on your own turn instead."
	)
	update_ui()

func load_s_card_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())

	# P1 power: Summoned Sap starts unlocked so its effect is live immediately.
	_add_test_power(player1, 0, SummonedSap.new(), true)

	# P1 board: Brown Bear keeps Summoned Sap active, Sulak is the clean non-Animal stance target
	# and an easy bearer for Sharur, Gudud Priest gives Storm a live activated-ability target,
	# and Tatzelwurm starts ready to attack for an immediate Dragon Heart test.
	_place_test_board_card(player1, player1.frontline_zones[0], GududPriest.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player1, player1.frontline_zones[1], Tatzelwurm.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.reserve_zones[0], BrownBear.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player1, player1.reserve_zones[1], SulakTheUnclean.new(), Card.CreatureMode.AGGRESSIVE)

	# P1 prepared cards: Shroud answers any action, Smite punishes an attack declaration,
	# and Spell Demolition is waiting for the opponent's spell.
	_place_test_prepared_card(player1, player1.reserve_zones[2], ShroudOfTheAncients.new())
	_place_test_prepared_card(player1, player1.reserve_zones[3], Smite.new())
	_place_test_prepared_card(player1, player1.reserve_zones[4], SpellDemolition.new())

	# P1 hand: Sharur equips to Sulak or another valid bearer, Storm clears the weather lane,
	# Tablet of Life can resurrect the Ancient creature already waiting in the graveyard,
	# and a second Tatzelwurm lets you retest Dragon Heart from hand.
	_add_test_hand_card(player1, SharurTheFlyingMaceScript.new())
	_add_test_hand_card(player1, Storm.new())
	_add_test_hand_card(player1, TabletOfLife.new())
	_add_test_hand_card(player1, Tatzelwurm.new())
	_add_weather_visual_test_hand_cards(player1)

	# P1 graveyard/deck: Tablet of Life has multiple Ancient ability creatures to bring back immediately,
	# and Tatzelwurm has multiple Dragons to search after a combat kill.
	_add_test_graveyard_card(player1, Alu.new())
	_add_test_graveyard_card(player1, FirstSageAdapa.new())
	_add_test_deck_card(player1, SulakTheUnclean.new())
	_add_test_deck_card(player1, Storm.new())
	_add_test_deck_card(player1, TabletOfLife.new())
	_add_test_deck_card(player1, Lindwyrm.new())
	_add_test_deck_card(player1, LesserMushussu.new())
	_add_test_deck_card(player1, Jiaolong.new())

	# P2 board: Brown Bear is ready to attack into Smite, Pegasus is a live Storm target,
	# and Gudud Priest in lane 2 is a clean Tatzelwurm kill and also another activated-ability body
	# for silence testing.
	_place_test_board_card(player2, player2.frontline_zones[0], BrownBear.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player2, player2.frontline_zones[1], GududPriest.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player2, player2.reserve_zones[0], Pegasus.new(), Card.CreatureMode.DEFENSIVE)

	# P2 hand/deck: Earthquake is the clean Spell Demolition target, with a second spell and follow-up creatures
	# available for longer S/T test lines after the first response window.
	_add_test_hand_card(player2, Earthquake.new())
	_add_test_hand_card(player2, FoolishOptimism.new())
	_add_test_hand_card(player2, BrownBear.new())
	_add_weather_visual_test_hand_cards(player2)
	_add_test_deck_card(player2, Pegasus.new())
	_add_test_deck_card(player2, BrownBear.new())
	_add_test_deck_card(player2, Earthquake.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(12)
	player2.spend_mana(player2.mana)
	player2.gain_mana(12)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"S/T Scenario: Sharur through Tablet of Life alphabetically. Choose an upkeep option first.  |  "
		+ "Tatzelwurm - A ready Tatzelwurm starts in your second frontline lane with enemy Gudu Priest directly across from it. Attack there first for a clean Dragon Heart trigger, then choose Lindwyrm, Lesser Mushussu, or Jiaolong from your deck. A second Tatzelwurm is also in hand for repeat tests.  |  "
		+ "Power - Summoned Sap starts unlocked. Because Brown Bear is already on your field, Sulak loses 1 Spd and all Minor Actions. Sulak can still spend its Major Action.  |  "
		+ "Hand - Sharur, Storm, Tablet of Life, Heavy Snow, and Divine Lightning are ready now. Play Heavy Snow to start snow accumulation, destroy it with Divine Lightning or Storm to clear the snow visuals, play Sharur onto Sulak or any valid bearer, and cast Tablet of Life to resurrect Alu or First Sage Adapa from your graveyard with negated abilities.  |  "
		+ "Prepared - Shroud of the Ancients, Smite, and Spell Demolition are already prepared in reserve. Pass to P2 so Brown Bear can attack into Smite, and let Earthquake or Foolish Optimism give you clean response windows for Spell Demolition or Shroud.  |  "
		+ "Board - Your own Gudu Priest gives you an activated creature ability to test before and after Storm, while Sulak is your simple Ancient Demon body for Sharur and Summoned Sap testing.  |  "
		+ "Opponent - Pegasus is the best Storm target, enemy Gudud Priest is another silence target, and P2 has Heavy Snow, Divine Lightning, plus extra spell and creature follow-ups in hand and deck for longer test loops."
	)
	update_ui()

func load_r_card_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())

	# P1 powers: Rally starts active for the level-5 Warrior summon, and Ragnarok fires when unlocked.
	_add_test_power(player1, 0, RallyTheTroops.new(), true)
	_add_test_power(player1, 1, Ragnarok.new(), false)

	# P1 board: Rabid Wolf can attack immediately to trigger Raven Storm, while Red Cap must attack or perish.
	var rabid_wolf := RabidWolf.new()
	var red_cap := RedCap.new()
	_place_test_board_card(player1, player1.frontline_zones[0], rabid_wolf, Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.frontline_zones[1], red_cap, Card.CreatureMode.AGGRESSIVE)

	# P1 hand: the rest of the R package plus a level-5 Norse Warrior to fire Rally the Troops.
	var rally_trigger := HariiWarrior.new()
	rally_trigger.level = 5
	rally_trigger.mana_cost = 0
	_add_test_hand_card(player1, Sap.new())
	_add_test_hand_card(player1, Rabisu.new())
	_add_test_hand_card(player1, ReedBow.new())
	_add_test_hand_card(player1, RunicShortsword.new())
	_add_test_hand_card(player1, RunicSpellbreaker.new())
	_add_test_hand_card(player1, rally_trigger)

	# P1 deck: Rally reveals a non-Warrior, an R-Warrior recruit, and another shelf card in that order.
	_add_test_deck_card(player1, AncientPyre.new())
	_add_test_deck_card(player1, RedCap.new())
	_add_test_deck_card(player1, BrownBear.new())
	_add_test_deck_card(player1, RabidWolf.new())
	_add_test_deck_card(player1, RunicShortsword.new())

	# P2 power: a live magical target for Runic Spellbreaker, with extra copies hiding in deck.
	_add_test_power(player2, 0, NorseBloodlust.new(), true)

	# P2 board: sleeping creatures let Rabisu drain on impact, and a live defender survives Rabid Wolf combat to test Disease.
	var sleeping_bear := BrownBear.new()
	var sleeping_knight := BlessedKnights.new()
	var disease_target := MinotaurFootsoldier.new()
	_place_test_board_card(player2, player2.frontline_zones[0], sleeping_bear, Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player2, player2.frontline_zones[1], disease_target, Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player2, player2.reserve_zones[0], sleeping_knight, Card.CreatureMode.DEFENSIVE)
	sleeping_bear.add_status_effect("sleep", "Scenario Setup", rabid_wolf, player1)
	sleeping_knight.add_status_effect("sleep", "Scenario Setup", rabid_wolf, player1)

	# P2 hand/deck: enough cards to test Ragnarok's discard clause and Spellbreaker's deck mill.
	_add_test_hand_card(player2, HeroicStand.new())
	_add_test_hand_card(player2, FallOfTheMighty.new())
	_add_test_hand_card(player2, BrownBear.new())
	_add_test_hand_card(player2, Berserker.new())
	_add_test_hand_card(player2, DivineLightning.new())
	_add_test_hand_card(player2, VoidShield.new())
	_add_test_deck_card(player2, NorseBloodlust.new())
	_add_test_deck_card(player2, NorseBloodlust.new())
	_add_test_deck_card(player2, BrownBear.new())
	_add_test_deck_card(player2, Berserker.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(12)
	player2.spend_mana(player2.mana)
	player2.gain_mana(12)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"R-Card Scenario: All cards starting with R, except Robotic Footsoldier. Choose an upkeep option first.  |  "
		+ "Powers - Rally the Troops starts unlocked, and Ragnarok is locked so you can test recruitment first and the full-board reset when you unlock it afterward.  |  "
		+ "Board - Rabid Wolf is ready to attack and trigger Raven Storm, while Red Cap must attack this turn or Fresh Blood will destroy it at end of turn.  |  "
		+ "Hand - Raven Storm, Rabisu, Reed Bow, Runic Shortsword, and Runic Spellbreaker are ready, plus a level-5 Harii Warrior to trigger Rally the Troops immediately.  |  "
		+ "Deck - Your top three cards are stacked so Rally reveals Ancient Pyre, Red Cap, and Brown Bear, letting you recruit the Red Cap and shelve the rest.  |  "
		+ "Opponent - Sleeping Brown Bear and Blessed Knights fuel Rabisu's impact drain, Minotaur Footsoldier is a durable Disease target for Rabid Wolf, and the unlocked enemy Norse Bloodlust is a clean Runic Spellbreaker target with two more copies in deck."
	)
	update_ui()

func load_p_card_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, ManannanMacLir.new())
	_add_test_god(player2, Thor.new())

	# P1 power: Palisade starts unlocked so the lane shield can be tested immediately.
	_add_test_power(player1, 0, PalisadePower.new(), true)

	# P1 board: Berserker is a ready Human for Pegasus to mount, while a hidden Pictish Beast
	# sits behind the open lane where Palisade will be summoned.
	_place_test_board_card(player1, player1.frontline_zones[0], Berserker.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.reserve_zones[0], Pegasus.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_hidden_creature(player1, player1.reserve_zones[1], PictishBeast.new())

	# P1 hand: Pazuzu is ready for an impact drain, and another Beast gives easy Mana Boon fodder.
	_add_test_hand_card(player1, Pazuzu.new())
	_add_test_hand_card(player1, PictishBeast.new())

	# P1 grave/deck: Mana Boon already counts a graveyard copy, and the next draws stay on-theme.
	_add_test_graveyard_card(player1, PictishBeast.new())
	_add_test_deck_card(player1, Pegasus.new())
	_add_test_deck_card(player1, PictishBeast.new())
	_add_test_deck_card(player1, Pazuzu.new())

	# P2 board: a grounded attacker and an aerial attacker let you test Palisade's restriction.
	_place_test_board_card(player2, player2.frontline_zones[0], BrownBear.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player2, player2.frontline_zones[1], Pegasus.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player2, player2.reserve_zones[0], BrownBear.new(), Card.CreatureMode.DEFENSIVE)

	# P2 hand/deck: simple follow-up bodies for second-player testing.
	_add_test_hand_card(player2, BrownBear.new())
	_add_test_hand_card(player2, HeroicStand.new())
	_add_test_deck_card(player2, BrownBear.new())
	_add_test_deck_card(player2, Pegasus.new())
	_add_test_deck_card(player2, Berserker.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(10)
	player2.spend_mana(player2.mana)
	player2.gain_mana(8)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"P-Card Scenario: All cards starting with P. Choose an upkeep option first.  |  "
		+ "Power - Palisade is already unlocked, and the open frontline lane in front of your hidden Pictish Beast is reserved for its barrier.  |  "
		+ "Board - Berserker is live so Pegasus can be mounted immediately, while the hidden Pictish Beast can reveal into Mana Boon with another copy already in your graveyard.  |  "
		+ "Hand - Pazuzu is ready for Locust Swarm, and the extra Pictish Beast gives you an easy way to grow Mana Boon or provide sacrifice fodder.  |  "
		+ "Opponent - Brown Bear should be blocked from attacking through Palisade, while the enemy Pegasus lets you test that aerial attackers can still bypass the barrier."
	)
	update_ui()

func load_n_o_card_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, NuskuFirebearer.new())

	# P1 powers: Oracle's Sight starts locked to test its unlock resolution; Bloodlust is already live.
	_add_test_power(player1, 0, OraclesSight.new(), false)
	_add_test_power(player1, 1, NorseBloodlust.new(), true)

	# P1 board: live N-creatures plus a prepared Namburbi for a defensive combat/destruction response.
	_place_test_board_card(player1, player1.frontline_zones[0], Berserker.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.frontline_zones[1], Nagual.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.reserve_zones[0], Nimue.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_prepared_card(player1, player1.reserve_zones[1], NamburbiApotropaeon.new())

	# P1 hand: the rest of the N/O package plus a Norse Warrior for Bloodlust follow-up.
	_add_test_hand_card(player1, NergalLion.new())
	_add_test_hand_card(player1, OccultSingularity.new())
	_add_test_hand_card(player1, GungnirTheSpearOfOdin.new())
	_add_test_hand_card(player1, HariiWarrior.new())
	_add_test_hand_card(player1, RunicShortsword.new())

	# P1 graveyard: Nimue can Present the sword, and Nergal Lion can immolate Earthquake immediately.
	_add_test_graveyard_card(player1, RunicShortsword.new())
	_add_test_graveyard_card(player1, Earthquake.new())

	# P1 deck: Oracle's Sight and Odin both have known top-deck cards to work with.
	_add_test_deck_card(player1, OccultSingularity.new())
	_add_test_deck_card(player1, NamburbiApotropaeon.new())
	_add_test_deck_card(player1, Nagual.new())
	_add_test_deck_card(player1, RunicShortsword.new())
	_add_test_deck_card(player1, Nimue.new())
	_add_test_deck_card(player1, HariiWarrior.new())

	# P2 board: clean combat and Entomb targets while leaving open space for follow-up testing.
	_place_test_board_card(player2, player2.frontline_zones[0], BrownBear.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player2, player2.reserve_zones[0], MinotaurFootsoldier.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player2, player2.reserve_zones[1], BrownBear.new(), Card.CreatureMode.DEFENSIVE)

	# P2 hand: simple visible cards for longer follow-up turns.
	_add_test_hand_card(player2, HeroicStand.new())
	_add_test_hand_card(player2, OccultSingularity.new())

	# P2 deck: seven cards so Nusku mills the full amount and always finds Ancient charms/spells.
	_add_test_deck_card(player2, NamburbiApotropaeon.new())
	_add_test_deck_card(player2, BitMeseri.new())
	_add_test_deck_card(player2, KeyOfSolomon.new())
	_add_test_deck_card(player2, NamburbiApotropaeon.new())
	_add_test_deck_card(player2, BitMeseri.new())
	_add_test_deck_card(player2, KeyOfSolomon.new())
	_add_test_deck_card(player2, BrownBear.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(12)
	player2.spend_mana(player2.mana)
	player2.gain_mana(12)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"N/O Scenario: All cards starting with N and O. Choose an upkeep option first.  |  "
		+ "Gods - Odin leads P1 with a ready Runic Knowledge guess, while Nusku leads P2 with a full seven-card Ancient deck to mill.  |  "
		+ "Powers - Oracle's Sight starts locked so you can unlock it immediately, and Norse Bloodlust is already active for Berserker's first kill.  |  "
		+ "Board - Berserker, Nagual, and Nimue are live, and Namburbi Apotropaeon is already prepared as a defensive combat/destruction response.  |  "
		+ "Hand - Nergal Lion, Occult Singularity, Gungnir, Harii Warrior, and Runic Shortsword cover the remaining N/O cards and Bloodlust follow-up.  |  "
		+ "Graveyard - Runic Shortsword lets Nimue use Present, and Earthquake gives Nergal Lion a destruction spell to immolate.  |  "
		+ "Opponent - Brown Bears and a Minotaur Footsoldier give you clean combat and Entomb targets before passing to Nusku for Well of Fire."
	)
	update_ui()

func load_m_card_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Mummu.new())
	_add_test_god(player2, Thor.new())

	# P1 powers: Mech Factory and Myrkwood unlocked for immediate testing.
	_add_test_power(player1, 0, MechFactory.new(), true)
	_add_test_power(player1, 1, Myrkwood.new(), true)

	# P1 board: live M-creatures plus a prepared Mead of Poetry.
	_place_test_board_card(player1, player1.frontline_zones[0], Muninn.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.frontline_zones[1], MalinalxochitlAcolyte.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.reserve_zones[0], Mopsus.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_prepared_card(player1, player1.reserve_zones[1], MeadOfPoetry.new())

	# P1 hand: remaining M-cards to play/prepare.
	_add_test_hand_card(player1, MalinalxochitlThrall.new())
	_add_test_hand_card(player1, MeadOfPoetry.new())

	# P1 deck: draw a Thrall first; keep Mead in deck for Muninn to prime later.
	_add_test_deck_card(player1, MalinalxochitlThrall.new())
	_add_test_deck_card(player1, MeadOfPoetry.new())

	# P2 board: face-up combat targets for the M-creatures.
	_place_test_board_card(player2, player2.frontline_zones[0], BrownBear.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player2, player2.reserve_zones[0], LesserMushussu.new(), Card.CreatureMode.DEFENSIVE)

	# P2 hand: visible hand-testing targets for Mopsus.
	_add_test_hand_card(player2, HeroicStand.new())
	_add_test_hand_card(player2, FallOfTheMighty.new())

	# P2 deck: simple draw targets for longer second-player test loops.
	_add_test_deck_card(player2, BrownBear.new())
	_add_test_deck_card(player2, Berserker.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(8)
	player2.spend_mana(player2.mana)
	player2.gain_mana(8)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"M-Card Scenario: All cards starting with M. Choose an upkeep option first.  |  "
		+ "Gods - Mummu leads P1; Thor leads P2 so Entropic Force can be tested right away.  |  "
		+ "Powers - Mech Factory and Myrkwood are unlocked for immediate token and extra-Animal summon testing.  |  "
		+ "Board - Muninn, Malinalxochitl Acolyte, and Mopsus are live; Mead of Poetry is already prepared in reserve.  |  "
		+ "Hand - Malinalxochitl Thrall and another Mead of Poetry are ready to play.  |  "
		+ "Deck - Malinalxochitl Thrall is the next draw, and Mead of Poetry stays in deck for Muninn's perish-prime.  |  "
		+ "Opponent - Brown Bear and Lesser Mushussu give you combat targets, while two hand cards let Mopsus use Seer."
	)
	update_ui()

func load_pictish_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, ManannanMacLir.new())
	_add_test_god(player2, Thor.new())

	var minotaur := MinotaurFootsoldier.new()
	var face_up_beast := PictishBeast.new()
	var sleeping_bear := BrownBear.new()

	_place_test_board_card(player1, player1.frontline_zones[0], minotaur, Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.reserve_zones[0], face_up_beast, Card.CreatureMode.DEFENSIVE)
	_place_test_hidden_creature(player1, player1.reserve_zones[1], PictishBeast.new())

	_add_test_hand_card(player1, PictishBeast.new())
	_add_test_hand_card(player1, MasmassuPriest.new())
	_add_test_hand_card(player1, Muninn.new())
	_add_test_graveyard_card(player1, PictishBeast.new())

	_add_test_deck_card(player1, PictishBeast.new())
	_add_test_deck_card(player1, MinotaurFootsoldier.new())
	_add_test_deck_card(player1, MeadOfPoetry.new())

	_place_test_board_card(player2, player2.frontline_zones[0], sleeping_bear, Card.CreatureMode.DEFENSIVE)
	sleeping_bear.add_status_effect("sleep", "Scenario Setup", minotaur, player1)
	_place_test_board_card(player2, player2.frontline_zones[1], GududPriest.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_hidden_creature(player2, player2.reserve_zones[0], BrownBear.new())

	_add_test_hand_card(player2, BrownBear.new())
	_add_test_hand_card(player2, Berserker.new())
	_add_test_hand_card(player2, MinotaurFootsoldier.new())
	_add_test_hand_card(player2, Muninn.new())

	_add_test_deck_card(player2, BrownBear.new())
	_add_test_deck_card(player2, GududPriest.new())
	_add_test_deck_card(player2, HeroicStand.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(6)
	player2.spend_mana(player2.mana)
	player2.gain_mana(6)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Pictish Scenario: Pictish Beast, Manannan mac Lir, Masmassu Priest, and Minotaur Footsoldier. Choose an upkeep option first.  |  "
		+ "God - Manannan leads P1 so Mists of the Blessed Isles can hide your Triskelion creatures immediately.  |  "
		+ "Board - Minotaur Footsoldier is live on the frontline, one Pictish Beast is face-up, and another is already hidden in reserve.  |  "
		+ "Hand - A fresh Pictish Beast, Masmassu Priest, and Muninn are ready on P1, and P2 also has a Muninn for mirror testing.  |  "
		+ "Deck - Each player now has a Charm in deck for Muninn to prime on perish.  |  "
		+ "Grave - Another Pictish Beast is already in your graveyard so Mana Boon can spike mana as soon as one reveals.  |  "
		+ "Opponent - A sleeping Brown Bear tests Minotaur Footsoldier's stun, a hidden Brown Bear gives you a stealth target, and Gudud Priest is a Human that Masmassu Priest should leave alone."
	)
	update_ui()

func load_test_scenario_one() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Hermes.new())
	_add_test_god(player2, Thor.new())
	_add_test_power(player1, 0, KurnugiaTheBeginningOfTheEnd.new(), true)

	var enkidu := Enkidu.new()
	var frontline_enki := EnkiLordOfEridu.new()
	var en_hedu_anna := EnHeduAnna.new()
	var kur_jara := KurJara.new()
	_place_test_board_card(player1, player1.frontline_zones[0], enkidu, Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.frontline_zones[1], frontline_enki, Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player1, player1.reserve_zones[0], en_hedu_anna, Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player1, player1.reserve_zones[1], kur_jara, Card.CreatureMode.AGGRESSIVE)

	_add_test_hand_card(player1, Lailoken.new())
	_add_test_hand_card(player1, HeroicStand.new())

	var graveyard_enki := EnkiLordOfEridu.new()
	_add_test_graveyard_card(player1, graveyard_enki)

	var enemy_brown_bear := BrownBear.new()
	_place_test_board_card(player2, player2.frontline_zones[0], enemy_brown_bear, Card.CreatureMode.DEFENSIVE)
	_place_test_prepared_card(player2, player2.reserve_zones[0], Exorcism.new())
	_add_test_hand_card(player2, FallOfTheMighty.new())
	_add_test_hand_card(player2, FallOfTheMighty.new())
	_add_test_hand_card(player2, VoidShield.new())

	_add_test_deck_card(player2, BrownBear.new())
	_add_test_deck_card(player2, Berserker.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(4)
	player2.spend_mana(player2.mana)
	player2.gain_mana(4)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.start_turn()
	game_manager.record_interception(en_hedu_anna)
	game_manager.record_interception(en_hedu_anna)
	_open_upkeep_choice_window()
	_match_action_message = (
		"Scenario 1: Lailoken, Heroic Stand, Kurnugia, and Kur-Jara. Choose an upkeep option first.  |  "
		+ "Hand - Heroic Stand is already live because En-hedu-anna counts as having intercepted twice this turn.  |  "
		+ "Hand - Lailoken can reveal into any open lane and drain the prepared enemy Exorcism in reserve.  |  "
		+ "Power - Kurnugia is unlocked and ready to shelter your Ancient Humans or Mer when they are destroyed or voided from the field; sheltered creatures still count as field creatures for effects like Immortal Techniques.  |  "
		+ "Opponent - Thor starts with two Fall of the Mighty and a Void Shield in hand for repeated destroy and protection tests.  |  "
		+ "Board - Enki, Lord of Eridu is on your frontline as a live Mer target for Kurnugia, and another copy is in your graveyard as a Tree of Life target.  |  "
		+ "Follow-up - activate Kur-Jara, then end your turns twice to resurrect Kur-Jara and Enki while Kurnugia shelters En-hedu-anna and Enkidu from the level-cost destruction."
	)
	update_ui()

func load_sap_ragnarok_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())

	# P1 power: Ragnarok is locked and fires on unlock; both gods and this power should survive its resolution.
	_add_test_power(player1, 0, Ragnarok.new(), false)

	# P1 board: a loaded frontline and reserve give Ragnarok plenty of targets on both sides.
	_place_test_board_card(player1, player1.frontline_zones[0], Berserker.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.frontline_zones[1], BrownBear.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.reserve_zones[0], MinotaurFootsoldier.new(), Card.CreatureMode.DEFENSIVE)

	# Sap is prepared so it intercepts any creature entering the frontline — including friendly plays.
	_place_test_prepared_card(player1, player1.reserve_zones[1], Sap.new())

	# P1 hand: SapStrength weakens a board creature by 10 Str; Rabid Wolf and Berserker can be summoned
	# to the frontline to show Sap fires on P1's own summons too.
	_add_test_hand_card(player1, SapStrength.new())
	_add_test_hand_card(player1, RabidWolf.new())
	_add_test_hand_card(player1, Berserker.new())

	# P1 deck: simple follow-up draws.
	_add_test_deck_card(player1, BrownBear.new())
	_add_test_deck_card(player1, Berserker.new())

	# P2 board: three creatures to give SapStrength and Ragnarok meaningful targets.
	_place_test_board_card(player2, player2.frontline_zones[0], BrownBear.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player2, player2.frontline_zones[1], MinotaurFootsoldier.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player2, player2.reserve_zones[0], Berserker.new(), Card.CreatureMode.DEFENSIVE)

	# P2 hand: Brown Bear can be summoned to the frontline to trigger Sap on P2's turn.
	_add_test_hand_card(player2, BrownBear.new())
	_add_test_hand_card(player2, HeroicStand.new())
	_add_test_hand_card(player2, FallOfTheMighty.new())

	# P2 deck: extra bodies for follow-up testing.
	_add_test_deck_card(player2, Berserker.new())
	_add_test_deck_card(player2, BrownBear.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(12)
	player2.spend_mana(player2.mana)
	player2.gain_mana(12)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Sap / Sap Strength / Ragnarok Scenario. Choose an upkeep option first.  |  "
		+ "Sap - already prepared in your reserve; summon Rabid Wolf or Berserker from hand to the frontline to watch Sap destroy it on entry. Pass to P2 and let them summon their Brown Bear to test that it fires on the opponent's summons too.  |  "
		+ "Sap Strength - play it from hand and target any creature on the board to reduce its Str by 10 for the rest of the turn; useful for weakening a strong attacker before combat.  |  "
		+ "Ragnarok - unlock it to wipe all frontline and reserve cards; Odin, Thor, and the Ragnarok power itself should all survive untouched."
	)
	update_ui()

func load_v_w_card_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())

	# P1 power: Walk of the Sage starts unlocked so you can immediately pay 2 mana to Void
	# a Mage from your deck; Lailoken and Nimue are both valid targets in the deck.
	_add_test_power(player1, 0, WalkOfTheSage.new(), true)

	# P1 board: Wolf Cub offers Maturation on the very first upkeep and can convert into Skoll
	# from the deck. Wolf Adolescent is live and aggressive on the frontline —
	# attack Gudud Priest this turn to earn the kill, then Maturation is offered on your next
	# upkeep to send Wolf Adolescent to the grave and summon Hati. Warrior Dragon is a ready
	# Aerial Ancient body. White Stag sits in reserve; let it die to trigger Hunter's Mark.
	_place_test_board_card(player1, player1.frontline_zones[0], WolfAdolescent.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.frontline_zones[1], WarriorDragon.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.reserve_zones[0], WolfCub.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player1, player1.reserve_zones[1], WhiteStag.new(), Card.CreatureMode.AGGRESSIVE)

	# P1 prepared hexes: Void Shield intercepts any enemy attack on your creatures and banishes
	# the attacker; Vision of Odin can respond to any action to swing a creature's Str and Spd
	# (choose a non-Norse for -7/-1, or target Wolf Adolescent for +7/+1).
	_place_test_prepared_card(player1, player1.reserve_zones[2], VoidShield.new())
	_place_test_prepared_card(player1, player1.reserve_zones[3], VisionOfOdin.new())

	# P1 hand: Wild Magic shelves Brown Bear then Lailoken before landing on Heroic Stand,
	# preparing it revealed in your first open reserve slot;
	# Vision of Tartarus hits any board creature for -6 Str / -6 Res (two Void creatures primed);
	# Wheel of Fire permanently binds the enemy Minotaur and can push it back again each turn.
	_add_test_hand_card(player1, WildMagic.new())
	_add_test_hand_card(player1, VisionOfTartarus.new())
	_add_test_hand_card(player1, WheelOfFire.new())

	# P1 abyss: two banished creatures so Vision of Tartarus applies -6 Str / -6 Res immediately.
	var void_bear := BrownBear.new()
	void_bear.card_owner = player1
	player1.abyss_zone.add_card(void_bear)
	var void_berserker := Berserker.new()
	void_berserker.card_owner = player1
	player1.abyss_zone.add_card(void_berserker)

	# P1 deck: stacked so Wild Magic shelves Brown Bear and Lailoken before finding Heroic Stand;
	# Walk of the Sage can Void Lailoken or Nimue (both Mages); Skoll is Wolf Cub's Maturation
	# target and Hati follows as Wolf Adolescent's Maturation target on the next turn.
	_add_test_deck_card(player1, BrownBear.new())
	_add_test_deck_card(player1, Lailoken.new())
	_add_test_deck_card(player1, HeroicStand.new())
	_add_test_deck_card(player1, Nimue.new())
	_add_test_deck_card(player1, Skoll.new())
	_add_test_deck_card(player1, Hati.new())

	# P2 board: Gudud Priest is the clean kill target for Wolf Adolescent; an aggressive Brown
	# Bear in the adjacent lane will attack your creatures this turn so Void Shield can intercept;
	# Minotaur Footsoldier in reserve is a durable Wheel of Fire and Vision of Tartarus target.
	_place_test_board_card(player2, player2.frontline_zones[0], GududPriest.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player2, player2.frontline_zones[1], BrownBear.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player2, player2.reserve_zones[0], MinotaurFootsoldier.new(), Card.CreatureMode.DEFENSIVE)

	# P2 hand/deck: simple follow-up bodies for longer V/W test lines.
	_add_test_hand_card(player2, BrownBear.new())
	_add_test_hand_card(player2, HeroicStand.new())
	_add_test_hand_card(player2, FallOfTheMighty.new())
	_add_test_deck_card(player2, BrownBear.new())
	_add_test_deck_card(player2, Berserker.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(12)
	player2.spend_mana(player2.mana)
	player2.gain_mana(10)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	# Start on turn 2 so attacks are allowed immediately (turn_number > 1 is required to attack).
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"V/W Scenario: All V and W cards except Warding Stone. Choose an upkeep option first.  |  "
		+ "Upkeep - when you choose Draw or Gain Mana, Wolf Cub offers Maturation: choose Skoll to send the Cub to the graveyard and summon Skoll into its reserve lane, or skip.  |  "
		+ "Board - attack Gudud Priest with Wolf Adolescent this turn to earn the kill; on your next P1 upkeep (after choosing Draw or Gain Mana) the Maturation prompt appears and you can send Wolf Adolescent to the grave and summon Hati from your deck.  |  "
		+ "Warrior Dragon - ready Aerial Ancient on frontline lane 1; attack with it or hold it as a wall.  |  "
		+ "White Stag - in reserve, aggressive; let it attack into something that can kill it to trigger Hunter's Mark and hand your opponent 2 mana.  |  "
		+ "Hand - Wild Magic shelves Brown Bear then Lailoken from the top of your deck before landing on Heroic Stand and preparing it revealed in your first open reserve slot. Vision of Tartarus hits any board creature for -6 Str / -6 Res (two creatures are already banished in your Abyss). Wheel of Fire binds the enemy Minotaur Footsoldier, pushes it back one row on cast, then lets you pay 1 mana at the start of your turn to push it further again.  |  "
		+ "Prepared - pass to P2 and let the aggressive Brown Bear declare an attack on your creature: Void Shield intercepts and banishes the attacker. Vision of Odin is also prepared; respond to any action, target a non-Norse creature for -7 Str / -1 Spd, or target Wolf Adolescent (Norse) for +7 Str / +1 Spd instead.  |  "
		+ "Power - Walk of the Sage is unlocked; pay 2 mana to Void Lailoken or Nimue (both Mages) from your deck."
	)
	update_ui()

func load_saving_grace_vs_baldr_active_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Thor.new())
	_add_test_god(player2, Thor.new())

	# P1 (attacker) controls Baldr, Active God. P2 (defender) has Saving Grace face-down.
	_place_test_board_card(player1, player1.frontline_zones[0], BaldrActive.new(), Card.CreatureMode.AGGRESSIVE)

	_add_test_power(player2, 0, SavingGrace.new(), false)

	# Empty P2 field is required for Saving Grace's Ward condition.
	_add_test_hand_card(player1, BrownBear.new())
	_add_test_hand_card(player2, BrownBear.new())
	_add_test_deck_card(player1, BrownBear.new())
	_add_test_deck_card(player2, BrownBear.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(12)
	player2.spend_mana(player2.mana)
	player2.gain_mana(12)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Saving Grace vs Baldr Active Test. P1 controls Baldr, Active God in frontline 1. "
		+ "P2 has face-down Saving Grace in power slot 1 and an empty field. "
		+ "Choose an upkeep option, then attack P2's followers with Baldr Active. "
		+ "Saving Grace can flip in response (base cost only, no fast surcharge) and should prevent all follower conversion."
	)
	update_ui()
func load_opposing_stealth_creature_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, AphroditeSkotia.new())
	_place_test_board_card(player1, player1.frontline_zones[1], BrownBear.new())
	var ancient_bear := BrownBear.new()
	ancient_bear.sacrifice_cost = 1
	var ambiguous_bear := BrownBear.new()
	ambiguous_bear.mana_cost = 3
	_place_test_hidden_creature(player2, player2.frontline_zones[1], ancient_bear)
	_place_test_hidden_creature(player2, player2.reserve_zones[4], ambiguous_bear)

	for player in [player1, player2]:
		player.spend_mana(player.mana)
		player.followers = 100
		player.followers_lost = 0
		player.followers_changed.emit(player.followers)
		player.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = "Opposing stealth creatures: frontline = ancient (sacrifice) variant, reserve = ambiguous (mana) variant."
	update_ui()

func load_power_gate_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())

	# P1 powers: locked gates you can unlock now to watch each opening sequence.
	_add_test_power(player1, 0, WalkOfTheSage.new(), false)      # Ancient -> Sumerian gate
	_add_test_power(player1, 1, NorseBloodlust.new(), false)     # Norse
	_add_test_power(player1, 2, AnankesBinding.new(), false)     # Olympic
	# P2 powers: enemy locked gates (opaque, correct culture, no secrecy).
	# Pass the turn to unlock these from the other side.
	_add_test_power(player2, 0, FireAndGold.new(), false)        # Tian
	_add_test_power(player2, 1, TonalExtraction.new(), false)    # Nahuatl
	_add_test_power(player2, 2, SummonedSap.new(), false)        # Triskelion -> Celtic gate

	# Give both sides plenty of mana so the unlock animations can be triggered.
	for player in [player1, player2]:
		player.spend_mana(player.mana)
		player.gain_mana(20)
		player.followers = 100
		player.followers_lost = 0
		player.followers_changed.emit(player.followers)
		player.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Power Gate Test: your locked powers are Ancient (Sumerian gate), Norse and Olympic; the gates are see-through so your card stays visible, and clearer on hover. "
		+ "The opponent holds Tian, Nahuatl and Triskelion (Celtic) gates - pass the turn to open those. "
		+ "Unlock a power to play its gate's opening sequence. Both sides have 20 mana."
	)
	update_ui()

func load_the_chained_ghost_of_athens_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())

	# P1's face-up Ghost locks P2's creature activations while on the field.
	var ghost := TheChainedGhostOfAthens.new()
	_place_test_board_card(player1, player1.frontline_zones[2], ghost)
	# Friendly creature on P1's side to show the lock only affects the opponent.
	_place_test_board_card(player1, player1.reserve_zones[2], BrownBear.new(), Card.CreatureMode.DEFENSIVE)

	# P2's Mage can Engage the Incorporeal Ghost; the Animal cannot.
	_place_test_board_card(player2, player2.frontline_zones[2], Nimue.new(), Card.CreatureMode.AGGRESSIVE)
	# A creature with an activated ability so the Clanking Chains lock can be tested.
	_place_test_board_card(player2, player2.frontline_zones[1], ClayEaters.new(), Card.CreatureMode.AGGRESSIVE)
	# A non-Spirit/Mage so Incorporeal blocks engagement.
	_place_test_board_card(player2, player2.frontline_zones[0], BrownBear.new(), Card.CreatureMode.AGGRESSIVE)

	_add_test_hand_card(player1, BrownBear.new())
	_add_test_hand_card(player2, DivineLightning.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(12)
	player2.spend_mana(player2.mana)
	player2.gain_mana(12)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Chained Ghost of Athens Test. Choose Mana for upkeep. "
		+ "The face-up Ghost locks P2's creature activations (try activating Clay-Eaters' Geophagia; the neutral chained lock should flash). "
		+ "Incorporeal: only P2's Nimue (Mage) can Engage the Ghost; the Brown Bear cannot. "
		+ "Sleep and Poison immunity on the Ghost. "
		+ "Turn the Ghost face-down (Stealth) to disable Clanking Chains."
	)
	update_ui()

func load_draug_revenant_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())

	# P1's Draug Revenant is the highest-Strength creature on the field, so
	# Fall of the Mighty destroys it by effect and Trollskap returns it to hand.
	var draug := DraugRevenant.new()
	_place_test_board_card(player1, player1.frontline_zones[2], draug, Card.CreatureMode.AGGRESSIVE)

	# A lower-Strength opponent body keeps Draug as the sole Fall of the Mighty target.
	_place_test_board_card(player2, player2.frontline_zones[2], BrownBear.new(), Card.CreatureMode.DEFENSIVE)

	_add_test_hand_card(player1, FallOfTheMighty.new())
	_add_test_hand_card(player2, FallOfTheMighty.new())
	_add_test_hand_card(player1, BrownBear.new())
	_add_test_deck_card(player1, BrownBear.new())
	_add_test_deck_card(player2, BrownBear.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(12)
	player2.spend_mana(player2.mana)
	player2.gain_mana(12)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Draug Revenant Test. Choose Mana for upkeep, then cast Fall of the Mighty: "
		+ "Draug Revenant is the highest-Strength creature, so it is destroyed by an effect and Trollskap returns it to your hand instead of the graveyard. "
		+ "Pass to P2 and have them cast Fall of the Mighty to confirm an opponent's effect destruction also returns it to your hand. "
		+ "Attack Draug Revenant in combat (it must lose) to confirm combat death still sends it to the graveyard."
	)
	update_ui()

func load_nidhoggr_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())

	# Sacrifice fodder for Nidhoggr's summon cost (2).
	_place_test_board_card(player1, player1.frontline_zones[0], BrownBear.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.frontline_zones[1], BrownBear.new(), Card.CreatureMode.DEFENSIVE)

	# Extra friendly creatures to test Consume after Nidhoggr is summoned.
	_place_test_board_card(player1, player1.reserve_zones[0], BrownBear.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player1, player1.reserve_zones[1], BrownBear.new(), Card.CreatureMode.DEFENSIVE)

	# Graveyard targets for Ravening (both players). Tokens/gods are excluded by Ravening.
	for _i in range(3):
		_add_test_graveyard_card(player1, BrownBear.new())
		_add_test_graveyard_card(player2, GiantMasterArchitect.new())

	# Opponent board presence.
	_place_test_board_card(player2, player2.frontline_zones[2], GiantMasterArchitect.new(), Card.CreatureMode.DEFENSIVE)

	_add_test_hand_card(player1, Nidhoggr.new())
	_add_test_hand_card(player1, Apotheosis.new())

	# Decks to make the ascension mill visible.
	for _i in range(12):
		_add_test_deck_card(player1, BrownBear.new())
		_add_test_deck_card(player2, BrownBear.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(12)
	player2.spend_mana(player2.mana)
	player2.gain_mana(12)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Nidhoggr Test. Choose Mana for upkeep, then summon Nidhoggr (sacrifice 2 creatures): "
		+ "Ravening should offer grave creatures from both players (up to 6) and summon a Corpse token for each voided target. "
		+ "Use Consume (2 mana, once per turn) to void up to 2 of your other creatures for +5 Str/+5 Res/+10 followers each. "
		+ "Cast Apotheosis on Nidhoggr to ascend: both decks mill 20 and Nidhoggr becomes the God with Corpse Dredge (once per turn, void a grave creature to make a Corpse token)."
	)
	update_ui()
func load_jormungandr_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())

	# Sacrifice fodder for Jormungandr's summon cost (2).
	_place_test_board_card(player1, player1.frontline_zones[0], BrownBear.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.frontline_zones[1], BrownBear.new(), Card.CreatureMode.DEFENSIVE)

	# Other creatures on the field to receive Nature of Eitr (3 Poison each on Impact).
	_place_test_board_card(player1, player1.reserve_zones[0], GiantMasterArchitect.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player2, player2.frontline_zones[2], GiantMasterArchitect.new(), Card.CreatureMode.DEFENSIVE)

	# Hand creatures to receive Nature of Eitr (poison can tick in hand).
	_add_test_hand_card(player1, BrownBear.new())
	_add_test_hand_card(player2, BrownBear.new())

	# Jormungandr + Apotheosis for the ascension line, plus a small creature to summon after
	# ascension to show World of Eitr poisoning new board entries.
	var jormungandr_script := load("res://scripts/cards/Creatures/JormungandrTheWorldSerpent.gd")
	_add_test_hand_card(player1, jormungandr_script.new())
	_add_test_hand_card(player1, Apotheosis.new())
	_add_test_hand_card(player1, BrownBear.new())

	# Decks to make the ascension mill visible.
	for _i in range(12):
		_add_test_deck_card(player1, BrownBear.new())
		_add_test_deck_card(player2, BrownBear.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(12)
	player2.spend_mana(player2.mana)
	player2.gain_mana(12)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Jormungandr Test. Choose Mana for upkeep, then summon Jormungandr (sacrifice 2 creatures): "
		+ "Nature of Eitr should put 3 Poison stacks on every other creature on the field or in either hand (not on Jormungandr). "
		+ "Cast Apotheosis on Jormungandr to ascend it into a God; then play the extra Brown Bear to confirm World of Eitr gives 3 Poison to creatures that enter the field afterward."
	)
	update_ui()

func load_the_deluge_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())

	# The Deluge waits prepared in P1's reserve. Triggering it should send its
	# crashing wave left to right across every Physical card on both fields.
	_place_test_prepared_card(player1, player1.reserve_zones[4], TheDeluge.new())

	# P1 physical cards: creatures in the frontline and a structure in reserve.
	_place_test_board_card(player1, player1.frontline_zones[0], BrownBear.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player1, player1.frontline_zones[2], GududPriest.new(), Card.CreatureMode.DEFENSIVE)
	_place_test_board_card(player1, player1.reserve_zones[0], HildskjalfThroneOfOdin.new(), Card.CreatureMode.DEFENSIVE)

	# P2 physical cards spread across the far lanes so the wave sweeps over them too.
	_place_test_board_card(player2, player2.frontline_zones[1], BrownBear.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player2, player2.frontline_zones[3], MinotaurFootsoldier.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player2, player2.reserve_zones[2], PalisadeBarrier.new(), Card.CreatureMode.DEFENSIVE)

	# Prepared magical cards are not Physical, so they should survive the Deluge.
	_place_test_prepared_card(player1, player1.reserve_zones[1], HeroicStand.new())
	_place_test_prepared_card(player2, player2.reserve_zones[3], HeroicStand.new())

	# Summon either creature from hand to trigger The Deluge. P2 also has a
	# creature in hand so the trigger can be tested from the opponent's side.
	_add_test_hand_card(player1, TheWhiteSerpent.new())
	_add_test_hand_card(player1, BrownBear.new())
	_add_test_hand_card(player2, BrownBear.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(12)
	player2.spend_mana(player2.mana)
	player2.gain_mana(12)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"The Deluge Test. Choose Mana for upkeep, then summon The White Serpent or Brown Bear from your hand: "
		+ "the prepared The Deluge triggers and a crashing wave should sweep left to right, destroying every Physical card on both fields "
		+ "(including the newly summoned creature, structures, and both sides' creatures). "
		+ "Prepared magical cards like Heroic Stand and The Deluge itself should not be swept as victims. "
		+ "Pass to P2 or summon again after a reset to test the wave triggered from the opponent's side."
	)
	update_ui()

func load_alu_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())

	# P1's Alu is ready to spend its Major Action on Stupefy.
	_place_test_board_card(player1, player1.frontline_zones[2], Alu.new(), Card.CreatureMode.AGGRESSIVE)

	# P2's Brown Bear is the clean Stupefy target. Rabisu is immune to Sleep,
	# so Stupefy can still target it but whiffs and spends Alu's Major Action
	# without changing its stance or applying Sleep.
	_place_test_board_card(player2, player2.frontline_zones[1], BrownBear.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player2, player2.reserve_zones[2], Rabisu.new(), Card.CreatureMode.DEFENSIVE)

	# Fall of the Mighty destroys Alu (19 STR, the highest face-up creature),
	# which should wake the Bear because Alu's Sleep ends when it leaves play.
	_add_test_hand_card(player1, FallOfTheMighty.new())
	_add_test_hand_card(player1, Alu.new())
	_add_test_hand_card(player1, Exorcism.new())
	_add_test_hand_card(player1, SleepOfTheDuat.new())

	player1.spend_mana(player1.mana)
	player1.gain_mana(12)
	player2.spend_mana(player2.mana)
	player2.gain_mana(12)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Alu Test. Choose an upkeep option, then activate Alu's Stupefy (Major Action) and choose P2's Brown Bear: "
		+ "the Bear falls asleep, changes to Defensive, and cannot attack or intercept. "
		+ "P2's Rabisu is immune to Sleep and can still be chosen as a target, but Stupefy whiffs, spends Alu's Major Action, and leaves Rabisu unchanged. "
		+ "Use Exorcism on the Bear to remove Sleep and destroy Alu, its ongoing source. "
		+ "Summon Sleep of the Duat and end the turn to test its Sleep effect. "
		+ "Alternatively, cast Fall of the Mighty while the Bear is asleep: Alu is destroyed and the Bear wakes when Alu leaves the field."
	)
	update_ui()

func load_gorgons_gaze_test_scenario() -> void:
	_reset_test_match_state()
	_add_test_god(player1, Odin.new())
	_add_test_god(player2, Thor.new())

	# P1's Gorgon's Gaze waits prepared in reserve. Its Anointing Statue can
	# cleanse one petrified creature afterward to test restoration.
	_place_test_prepared_card(player1, player1.reserve_zones[4], GorgonsGaze.new())
	_place_test_board_card(player1, player1.reserve_zones[0], AnointingStatue.new(), Card.CreatureMode.DEFENSIVE)
	# Friendly creatures should not be affected by Gorgon's Gaze.
	_place_test_board_card(player1, player1.frontline_zones[0], BrownBear.new(), Card.CreatureMode.AGGRESSIVE)

	# P2 face-up creatures: Gudud Priest has an activated ability to show that
	# petrified cards become Stone structures with abilities suppressed.
	_place_test_board_card(player2, player2.frontline_zones[1], BrownBear.new(), Card.CreatureMode.AGGRESSIVE)
	_place_test_board_card(player2, player2.frontline_zones[2], GududPriest.new(), Card.CreatureMode.DEFENSIVE)
	# Hidden creature must be revealed first, then petrified as well.
	_place_test_hidden_creature(player2, player2.reserve_zones[2], MinotaurFootsoldier.new())
	# Existing structures are not creatures, so the Gaze should leave them alone.
	_place_test_board_card(player2, player2.reserve_zones[4], HildskjalfThroneOfOdin.new(), Card.CreatureMode.DEFENSIVE)

	player1.spend_mana(player1.mana)
	player1.gain_mana(12)
	player2.spend_mana(player2.mana)
	player2.gain_mana(12)
	player1.followers = 100
	player2.followers = 100
	player1.followers_changed.emit(player1.followers)
	player2.followers_changed.emit(player2.followers)
	player1.has_summoned_this_turn = false
	player2.has_summoned_this_turn = false

	game_manager.current_player = player1
	game_manager.other_player = player2
	game_manager.feedback_viewer = player1
	player1.is_turn_player = true
	player2.is_turn_player = false
	selected_card = null
	selected_attacker = null
	selected_interceptor = null
	_test_turn_owner = player1
	_test_turn_opponent = player2
	game_manager.turn_number = 1
	game_manager.start_turn()
	_open_upkeep_choice_window()
	_match_action_message = (
		"Gorgon's Gaze Test. Choose an upkeep option, then activate the prepared Gorgon's Gaze: "
		+ "all opposing creatures should be revealed first, including the hidden Minotaur Footsoldier, then petrified into Stone structures with 0 STR and 0 SPD. "
		+ "Gudud Priest's activated ability should no longer be usable while petrified. "
		+ "Your creatures and P2's existing structure should be unaffected. "
		+ "Then activate Anointing Statue's cleanse on a petrified creature to confirm it returns to its original creature state."
	)
	update_ui()
