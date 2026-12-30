# GameState.gd
extends RefCounted
class_name GameState

const HIDDEN_MODE_NONE := 0
const HIDDEN_MODE_HAND := 1
const HIDDEN_MODE_BOARD := 2
const HIDDEN_MODE_DECK := 3
const SPECTATOR_VIEWER_INDEX := -2

static var _card_script_cache: Dictionary = {}

static func clear_deserialization_cache() -> void:
	_card_script_cache.clear()

# Serializes and deserializes full game state for network transmission.
# Used by GameEventBroadcaster (server side) and CombatMockGame (client side).

# -------------------------------------------------------------------------
# Serialization (server → dict)
# -------------------------------------------------------------------------

## Produce a full state dict from a live GameManager.
## viewer_player_index: only that player sees their own hand cards;
## the opponent's hand is sent as hidden placeholders, and opponent hidden
## board cards are masked down to public board-facing state only.
## Pass -1 to include all hands unmasked (server-internal use only).
static func serialize(gm: GameManager, viewer_player_index: int = -1, visible_player_indices: Array = []) -> Dictionary:
	var viewer: Player = null
	var visible_lookup: Dictionary = {}
	for raw_index in visible_player_indices:
		visible_lookup[int(raw_index)] = true
	if viewer_player_index == SPECTATOR_VIEWER_INDEX:
		viewer = Player.create_spectator_viewer(_spectator_visible_set_covers_all_players(gm, visible_lookup))
	elif viewer_player_index >= 0 and viewer_player_index < gm.players.size():
		viewer = gm.players[viewer_player_index]
	var data := {
		turn_number = gm.turn_number,
		has_resolved_attack_this_turn = gm.has_resolved_attack_this_turn,
		current_player_index = gm.players.find(gm.current_player),
		phase = gm.current_phase,
		is_game_over = gm.is_game_over,
		upkeep_resolved_turn = gm._upkeep_resolved_turn,
		upkeep_started_turn = gm._upkeep_started_turn,
		priority_player_index = gm.players.find(gm.priority_player),
		consecutive_passes = gm.consecutive_passes,
		attack_restrictions = _serialize_attack_restrictions(gm),
		turn_follower_loss_preventions = _serialize_turn_follower_loss_preventions(gm),
		combat_destroy_events_this_turn = _serialize_combat_destroy_events(gm),
		temporary_summon_cost_modifiers = _serialize_temporary_summon_cost_modifiers(gm),
		prepared_hexes = _serialize_prepared_cards(gm.prepared_hexes),
		prepared_charms = _serialize_prepared_cards(gm.prepared_charms),
		action_stack = _serialize_action_stack(gm.action_stack, gm, viewer),
		players = [],
	}
	if gm.winning_player != null:
		data["winner_index"] = gm.players.find(gm.winning_player)
	if gm.losing_player != null:
		data["loser_index"] = gm.players.find(gm.losing_player)
	if gm.is_game_over:
		data["game_end_reason"] = gm.game_end_reason
		data["result_message"] = gm.get_game_result_message()
		data["match_result_stats"] = gm.match_result_stats.duplicate(true)
	var priority_response_uids: Array[String] = []
	if viewer != null and gm.priority_player == viewer:
		for response_card in gm.get_priority_responses(viewer):
			if response_card != null and "uid" in response_card and str(response_card.uid) != "":
				priority_response_uids.append(str(response_card.uid))
	data["priority_response_uids"] = priority_response_uids

	for i in gm.players.size():
		var player := gm.players[i]
		var reveal_private_cards := i == viewer_player_index or bool(visible_lookup.get(i, false))
		var hide_hand := viewer != null and not reveal_private_cards
		var hide_deck := viewer != null and not reveal_private_cards
		var spectator := viewer_player_index == SPECTATOR_VIEWER_INDEX
		var private_peek_count := HildskjalfThroneOfOdin.LOOK_COUNT \
			if hide_deck and not spectator and _viewer_can_read_opponent_deck_with_hildskjalf(gm, viewer) else 0
		var deck_cards := _serialize_deck(player.deck_zone, hide_deck or spectator, private_peek_count)
		var pdata := {
			player_name = player.player_name,
			mana = player.mana,
			followers = player.followers,
			followers_lost = player.followers_lost,
			guard = player.guard,
			deck_count = player.deck_zone.cards.size(),
			deck         = deck_cards,
			has_summoned_this_turn = player.has_summoned_this_turn,
			has_summoned_structure_this_turn = player.has_summoned_structure_this_turn,
			has_had_god_in_play = player.has_had_god_in_play,
			upkeep_choice_prevented = player.upkeep_choice_prevented,
			hand         = _serialize_zone_cards(player.hand_zone, viewer, hide_hand, reveal_private_cards),
			god_zone     = _serialize_zone_cards(player.god_zone, viewer, false, reveal_private_cards),
			power_zones  = [] as Array,
			frontline_zones = [] as Array,
			reserve_zones   = [] as Array,
			graveyard    = _serialize_zone_cards(player.graveyard_zone, viewer, false),
			abyss        = _serialize_zone_cards(player.abyss_zone, viewer, false),
		}
		if viewer == null or i == viewer_player_index:
			pdata["starting_creature_typings"] = player.starting_creature_typings.duplicate(true)
			pdata["starting_deck_has_heroic_stand"] = player.starting_deck_has_heroic_stand
		for z in player.power_zones:
			pdata.power_zones.append(_serialize_zone_cards(z, viewer, false, reveal_private_cards))
		for z in player.frontline_zones:
			pdata.frontline_zones.append(_serialize_zone_cards(z, viewer, false, reveal_private_cards))
		for z in player.reserve_zones:
			pdata.reserve_zones.append(_serialize_zone_cards(z, viewer, false, reveal_private_cards))
		data.players.append(pdata)

	return data

## A spectator whose visible-player set covers every seat is watching with full
## information (bot self-play hosts always assign the full set). Their viewer
## then also unmasks hidden-card labels in the serialized action stack; zone
## card visibility is already governed by reveal_private_cards.
static func _spectator_visible_set_covers_all_players(gm: GameManager, visible_lookup: Dictionary) -> bool:
	if gm.players.is_empty():
		return false
	for i in gm.players.size():
		if not bool(visible_lookup.get(i, false)):
			return false
	return true

static func _serialize_deck(deck: Zone, hide_unknown: bool, private_peek_count: int) -> Array:
	var result := []
	for index in deck.cards.size():
		var card := deck.cards[index]
		var placement := deck.get_deck_placement(card)
		var private_peek := hide_unknown and index < private_peek_count
		if hide_unknown and placement == Zone.DeckPlacement.UNKNOWN and not private_peek:
			continue
		if hide_unknown and not private_peek and not deck.is_deck_card_publicly_known(card):
			# Primed/shelved positions are public (both players watched the card
			# enter the deck), but the identity stays hidden unless the opponent
			# legitimately learned it (revealed, or taken from a face-up board
			# card or the graveyard/abyss).
			result.append({
				uid = card.get("uid") if "uid" in card else "",
				hidden = true,
				hidden_mode = HIDDEN_MODE_DECK,
				deck_index = index,
				deck_placement = placement,
			})
			continue
		var card_data := _serialize_card(card)
		if hide_unknown:
			card_data["deck_index"] = index
		if placement != Zone.DeckPlacement.UNKNOWN:
			card_data["deck_placement"] = placement
			if deck.is_deck_identity_public(card):
				card_data["deck_identity_public"] = true
		result.append(card_data)
	return result

static func _viewer_can_read_opponent_deck_with_hildskjalf(gm: GameManager, viewer: Player) -> bool:
	if gm == null or viewer == null:
		return false
	if gm.current_player != viewer:
		return false
	var zones: Array = []
	zones.append_array(viewer.frontline_zones)
	zones.append_array(viewer.reserve_zones)
	zones.append_array(viewer.power_zones)
	zones.append(viewer.god_zone)
	for zone in zones:
		if zone == null:
			continue
		for card in zone.cards:
			var throne := card as HildskjalfThroneOfOdin
			if throne != null and throne.can_activate(gm):
				return true
	return false

static func _serialize_zone_cards(zone: Zone, viewer: Player = null, hide_hand: bool = false, reveal_private_cards: bool = false) -> Array:
	var result := []
	for card in zone.cards:
		var hidden_mode := HIDDEN_MODE_NONE
		if hide_hand and not card.is_revealed_in_hand():
			hidden_mode = HIDDEN_MODE_HAND
		elif not reveal_private_cards and viewer != null and zone.zone_type in [Zone.ZoneType.FRONTLINE, Zone.ZoneType.RESERVE, Zone.ZoneType.POWER_SLOT, Zone.ZoneType.GOD_SLOT] and card.is_hidden_from_viewer(viewer):
			hidden_mode = HIDDEN_MODE_BOARD
		result.append(_serialize_card(card, hidden_mode))
	return result

static func serialize_embedded_card(card: Card) -> Dictionary:
	if card == null:
		return {}
	return _serialize_card(card, HIDDEN_MODE_NONE)

static func sanitize_network_value(value, game_manager: GameManager = null):
	if value == null:
		return null
	if value is bool or value is int or value is float or value is String:
		return value
	if value is Card:
		return {
			"kind": "card_ref",
			"uid": value.get("uid") if "uid" in value else "",
		}
	if value is Player:
		return {
			"kind": "player_ref",
			"player_index": value.get_index(game_manager) if game_manager != null else -1,
		}
	if value is Zone:
		return {
			"kind": "zone_ref",
			"zone": CardAction._zone_to_dict(value as Zone, game_manager),
		}
	if value is CardAction:
		return (value as CardAction).to_dict(game_manager)
	if value is Array:
		var sanitized_items: Array = []
		for entry in value:
			sanitized_items.append(sanitize_network_value(entry, game_manager))
		return sanitized_items
	if value is Dictionary:
		var sanitized_dict := {}
		for key in value.keys():
			sanitized_dict[key] = sanitize_network_value(value[key], game_manager)
		return sanitized_dict
	if value is Object:
		return null
	return value

static func _serialize_card(card: Card, hidden_mode: int = HIDDEN_MODE_NONE) -> Dictionary:
	var uid: String = card.get("uid") if "uid" in card else ""
	if hidden_mode == HIDDEN_MODE_HAND:
		return {
			uid = uid,
			hidden = true,
			hidden_mode = HIDDEN_MODE_HAND,
			is_face_down = true,
		}
	if hidden_mode == HIDDEN_MODE_BOARD:
		var hidden_data := {
			uid = uid,
			hidden = true,
			hidden_mode = HIDDEN_MODE_BOARD,
			card_type = card.card_type,
			is_face_down = card.is_face_down,
			is_stealth = card.is_stealth,
			is_prepared = card.is_prepared,
			creature_mode = card.creature_mode,
			is_god = card.is_god,
			is_power = card.is_power,
			is_token = card.is_token,
			culture = card.culture,
		}
		if card.card_type == Card.CardType.CREATURE:
			# Only the stealth-summon cost category is public information; the
			# stealth card face and hidden hover row read it. Other hidden board
			# cards (locked powers, prepared magic) keep their real costs off the
			# wire so no client can read an opponent's unlock price.
			hidden_data["mana_cost"] = card.mana_cost
			hidden_data["sacrifice_cost"] = card.sacrifice_cost
			hidden_data["discard_cost"] = card.discard_cost
			hidden_data["banish_cost"] = card.banish_cost
			hidden_data["shelve_cost"] = card.shelve_cost
		if card.card_type == Card.CardType.POWER:
			# Mute is visible on the gate even when the Power's identity is hidden.
			hidden_data["is_muted"] = card.is_muted
			hidden_data["mute_turns_remaining"] = card.mute_turns_remaining
		var revealed_res := card.get_revealed_combat_resilience()
		if revealed_res >= 0:
			hidden_data["combat_resilience"] = revealed_res
		return hidden_data

	var script_path := ""
	var script = card.get_script()
	if script != null:
		script_path = script.resource_path

	var equipped_on_uid := ""
	if card.equipped_on != null and "uid" in card.equipped_on:
		equipped_on_uid = card.equipped_on.uid
	var attached_target_uid := ""
	if card is PermanentHexCard:
		var attached_target := (card as PermanentHexCard).attached_target
		if attached_target != null and "uid" in attached_target:
			attached_target_uid = attached_target.uid

	var card_data := {
		uid                       = uid,
		script_path               = script_path,
		card_name                 = card.card_name,
		card_type                 = card.card_type,
		level                     = card.level,
		strength                  = card.strength,
		resilience                = card.resilience,
		speed                     = card.speed,
		mana_cost                 = card.mana_cost,
		is_face_down              = card.is_face_down,
		is_stealth                = card.is_stealth,
		creature_mode             = card.creature_mode,
		is_sleeping               = card.is_sleeping,
		is_prepared               = card.is_prepared,
		summoned_this_turn        = card.summoned_this_turn,
		summoned_after_first_attack_this_turn = card.summoned_after_first_attack_this_turn,
		creature_major_action_used   = card.creature_major_action_used,
		creature_minor_actions_used  = card.creature_minor_actions_used,
		combats_this_game         = card.combats_this_game,
		is_used                   = card.is_used,
		is_muted                  = card.is_muted,
		mute_turns_remaining      = card.mute_turns_remaining,
		board_entry_order         = card.board_entry_order,
		is_god                    = card.is_god,
		is_power                  = card.is_power,
		is_publicly_revealed      = card is PowerCard and (card as PowerCard).is_publicly_revealed,
		is_legendary              = card.is_legendary,
		is_token                  = card.is_token,
		art_path                  = card.art_path,
		ability_text              = card.ability_text,
		card_types                = card.card_types.duplicate(),
		culture                   = card.culture,
		equipped_on_uid           = equipped_on_uid,
		attached_target_uid       = attached_target_uid,
		active_buffs             = _serialize_card_buffs(card),
		active_statuses           = _serialize_card_statuses(card),
		serialized_state          = sanitize_network_value(card.get_serialized_state(), null),
	}
	if not card.field_subtypes.is_empty():
		card_data["field_subtypes"] = card.field_subtypes.duplicate()
	if card.is_combat_resilience_inferable():
		card_data["combat_resilience_inferable"] = true
	# Action history and last board position drive remote affordances and the
	# bot turn projections, so they travel with the card instead of being
	# re-copied from the live card by each consumer.
	if card.has_moved_this_turn:
		card_data["has_moved_this_turn"] = true
	if card.has_attacked_this_turn:
		card_data["has_attacked_this_turn"] = true
	if card.has_acted_this_turn:
		card_data["has_acted_this_turn"] = true
	if card.creature_shift_used_this_turn:
		card_data["creature_shift_used_this_turn"] = true
	if card.last_board_zone_type >= 0:
		card_data["last_board_zone_type"] = card.last_board_zone_type
		card_data["last_board_zone_index"] = card.last_board_zone_index
	return card_data

static func _serialize_card_buffs(card: Card) -> Array:
	var result := []
	for buff in card.active_buffs:
		var b := {}
		for key in buff.keys():
			var val = buff[key]
			if val is Card:
				b[key + "_uid"] = (val as Card).uid if "uid" in val else ""
			elif val is Object:
				pass  # Skip Player and other node refs; scalar metadata is enough for client rendering.
			else:
				b[key] = val
		result.append(b)
	return result

static func _serialize_card_statuses(card: Card) -> Array:
	var result := []
	for status in card.active_statuses:
		var s := {}
		for key in status.keys():
			var val = status[key]
			if val is Card:
				s[key + "_uid"] = (val as Card).uid if "uid" in val else ""
			elif val is Object:
				pass  # Skip Player and other node refs — name/metadata sufficient on client
			else:
				s[key] = val
		result.append(s)
	return result

static func _serialize_attack_restrictions(gm: GameManager) -> Array:
	var result := []
	for player in gm.attack_restrictions:
		var val: Dictionary = gm.attack_restrictions[player]
		var source: Card = val.get("source", null)
		result.append({
			player_index = gm.players.find(player),
			turns = val.get("turns", 0),
			source_uid = source.uid if source != null and "uid" in source else "",
		})
	return result

static func _serialize_prepared_cards(prepared_map: Dictionary) -> Array:
	var result := []
	for card in prepared_map.keys():
		if card == null:
			continue
		result.append({
			uid = card.uid,
			prepared_turn = int(prepared_map.get(card, 0)),
		})
	return result

static func _serialize_combat_destroy_events(gm: GameManager) -> Array:
	var result := []
	for event in gm.combat_destroy_events_this_turn:
		if not (event is Dictionary):
			continue
		var killer := (event as Dictionary).get("killer", null) as Card
		var victim := (event as Dictionary).get("victim", null) as Card
		var killer_owner := (event as Dictionary).get("killer_owner", null) as Player
		var victim_owner := (event as Dictionary).get("victim_owner", null) as Player
		result.append({
			killer_uid = killer.uid if killer != null and "uid" in killer else "",
			victim_uid = victim.uid if victim != null and "uid" in victim else "",
			killer_owner_index = gm.players.find(killer_owner),
			victim_owner_index = gm.players.find(victim_owner),
		})
	return result

static func _serialize_turn_follower_loss_preventions(gm: GameManager) -> Array:
	var result := []
	for player in gm.turn_follower_loss_preventions:
		var prevention_data: Variant = gm.turn_follower_loss_preventions.get(player, null)
		if not (prevention_data is Dictionary):
			continue
		var source: Card = (prevention_data as Dictionary).get("source_card", null)
		result.append({
			player_index = gm.players.find(player),
			expires_turn = int((prevention_data as Dictionary).get("expires_turn", -1)),
			source_uid = source.uid if source != null and "uid" in source else "",
			public_source_name = str((prevention_data as Dictionary).get("public_source_name", "")),
		})
	return result

static func _serialize_action_stack(action_stack: Array, gm: GameManager, viewer: Player = null) -> Array:
	var result := []
	for action in action_stack:
		if action == null or not (action is CardAction):
			continue
		var is_resolving: bool = gm != null and action in gm.resolving_stack_actions
		var has_visible_resolving_card: bool = is_resolving \
			and action.display_zone != null \
			and action.card != null \
			and action.card.is_magical_card()
		if is_resolving and not has_visible_resolving_card:
			continue
		var serialized := (action as CardAction).to_dict(gm)
		if action.card != null and action.card.is_magical_card():
			serialized["visible_card"] = _serialize_card(action.card, HIDDEN_MODE_NONE)
		serialized["resolution_text"] = _serialize_action_resolution_text(action as CardAction, viewer)
		result.append(serialized)
	return result

static func _serialize_action_resolution_text(action: CardAction, viewer: Player = null) -> String:
	if action == null:
		return ""
	if viewer == null or not _action_involves_hidden_card(action, viewer):
		return action.resolution_text
	match action.type:
		CardAction.Type.ATTACK:
			if action.target is Player:
				return "%s is attacking %s's followers." % [_card_label_for_viewer(action.attacker, viewer), (action.target as Player).player_name]
			if action.target is Card:
				return "%s is targeting %s." % [_card_label_for_viewer(action.attacker, viewer), _target_label_for_viewer(action.target, viewer)]
			return _card_label_for_viewer(action.attacker, viewer) + " attacks."
		CardAction.Type.EVENT:
			return action.event_name.replace("_", " ").capitalize() + "."
		_:
			if action.target != null:
				return "%s is targeting %s." % [_card_label_for_viewer(action.card, viewer), _target_label_for_viewer(action.target, viewer)]
			return _card_label_for_viewer(action.card, viewer) + " goes on the stack."

static func _card_label_for_viewer(card: Card, viewer: Player = null) -> String:
	if card == null:
		return "Card"
	return card.get_log_display_name(viewer)

static func _target_label_for_viewer(target, viewer: Player = null) -> String:
	if target is Card:
		return (target as Card).get_target_log_display_name(viewer)
	if target is Player:
		return (target as Player).player_name + "'s followers"
	return "target"

static func _action_involves_hidden_card(action: CardAction, viewer: Player) -> bool:
	for maybe_card in [action.card, action.attacker, action.united_front_partner, action.interceptor]:
		if maybe_card != null and (maybe_card as Card).is_hidden_from_viewer(viewer):
			return true
	if action.target is Card and (action.target as Card).is_hidden_from_viewer(viewer):
		return true
	return false

# -------------------------------------------------------------------------
# Deserialization (dict → ghost GameManager)
# -------------------------------------------------------------------------

## Apply serialized state to an existing GameManager (client ghost GM).
## Clears and repopulates all zones with freshly-instantiated card objects.
## After calling this, clear any card references held by the UI.
## card_pool is opt-in. A caller that passes a Dictionary across snapshots
## lets a card whose wire dict and zone are unchanged keep its object instead
## of being rebuilt (see _take_reusable_card). Callers that omit it, such as
## the bot turn projections, always rebuild every card exactly as before.
static func apply_to_manager(data: Dictionary, gm: GameManager, card_pool = null) -> void:
	gm.turn_number = data.get("turn_number", 0)
	gm.has_resolved_attack_this_turn = data.get("has_resolved_attack_this_turn", false)
	var cp_idx: int = data.get("current_player_index", 0)
	if cp_idx >= 0 and cp_idx < gm.players.size():
		gm.current_player = gm.players[cp_idx]
		gm.other_player = gm.players[1 - cp_idx]
		gm.turn_player = gm.current_player
	gm.current_phase = int(data.get("phase", GameManager.GamePhase.MULLIGAN)) as GameManager.GamePhase
	gm.is_game_over = data.get("is_game_over", false)
	gm.game_end_reason = str(data.get("game_end_reason", ""))
	gm.match_result_stats = data.get("match_result_stats", {}).duplicate(true)
	gm.winning_player = null
	gm.losing_player = null
	var winner_idx := int(data.get("winner_index", -1))
	if winner_idx >= 0 and winner_idx < gm.players.size():
		gm.winning_player = gm.players[winner_idx]
	var loser_idx := int(data.get("loser_index", -1))
	if loser_idx >= 0 and loser_idx < gm.players.size():
		gm.losing_player = gm.players[loser_idx]
	elif gm.winning_player != null and gm.players.size() == 2:
		gm.losing_player = gm.get_opponent(gm.winning_player)
	gm._upkeep_resolved_turn = data.get("upkeep_resolved_turn", -1)
	gm._upkeep_started_turn = data.get("upkeep_started_turn", -1)
	gm.consecutive_passes = data.get("consecutive_passes", 0)

	var pp_idx: int = data.get("priority_player_index", -1)
	gm.priority_player = gm.players[pp_idx] if pp_idx >= 0 and pp_idx < gm.players.size() else null
	gm.has_authoritative_priority_response_snapshot = data.has("priority_response_uids")
	gm.authoritative_priority_response_uids.clear()
	for response_uid in data.get("priority_response_uids", []):
		var normalized_response_uid := str(response_uid).strip_edges()
		if normalized_response_uid != "":
			gm.authoritative_priority_response_uids[normalized_response_uid] = true

	gm.attack_restrictions.clear()
	for entry in data.get("attack_restrictions", []):
		var p_idx: int = entry.get("player_index", -1)
		if p_idx >= 0 and p_idx < gm.players.size():
			gm.attack_restrictions[gm.players[p_idx]] = {
				turns = entry.get("turns", 0),
				source = null,
				source_uid = str(entry.get("source_uid", "")),
			}

	gm.turn_follower_loss_preventions.clear()
	for entry in data.get("turn_follower_loss_preventions", []):
		var p_idx: int = entry.get("player_index", -1)
		if p_idx >= 0 and p_idx < gm.players.size():
			gm.turn_follower_loss_preventions[gm.players[p_idx]] = {
				expires_turn = int(entry.get("expires_turn", -1)),
				source_card = null,
				public_source_name = str(entry.get("public_source_name", "")),
			}

	gm.prepared_hexes.clear()
	gm.prepared_charms.clear()
	gm.combat_destroy_events_this_turn.clear()
	gm._temporary_summon_cost_modifiers.clear()
	gm.action_stack.clear()
	gm.resolving_stack_actions.clear()

	var players_data: Array = data.get("players", [])
	var card_reuse: Dictionary = {}
	if card_pool != null:
		card_reuse = {"previous": card_pool.get("zones", {}), "next": {}}
	for i in mini(players_data.size(), gm.players.size()):
		var player := gm.players[i]
		var pdata: Dictionary = players_data[i]
		var player_name := str(pdata.get("player_name", player.player_name)).strip_edges()
		if not player_name.is_empty():
			player.player_name = player_name
		player.reserved_active_god = null
		player.restore_starting_creature_typings(pdata.get("starting_creature_typings", {}))
		player.starting_deck_has_heroic_stand = bool(pdata.get("starting_deck_has_heroic_stand", false))
		player.mana = pdata.get("mana", 0)
		player.followers = pdata.get("followers", 100)
		player.followers_lost = pdata.get("followers_lost", 0)
		player.guard = pdata.get("guard", 0)
		player.has_summoned_this_turn = pdata.get("has_summoned_this_turn", false)
		player.has_summoned_structure_this_turn = pdata.get("has_summoned_structure_this_turn", false)
		player.has_had_god_in_play = pdata.get("has_had_god_in_play", false)
		player.upkeep_choice_prevented = pdata.get("upkeep_choice_prevented", false)

		_apply_deck(player.deck_zone, pdata.get("deck", []), int(pdata.get("deck_count", -1)), card_reuse)

		_apply_zone_cards(player.hand_zone,     pdata.get("hand", []), card_reuse)
		_apply_zone_cards(player.god_zone,      pdata.get("god_zone", []), card_reuse)
		_apply_zone_cards(player.graveyard_zone, pdata.get("graveyard", []), card_reuse)
		_apply_zone_cards(player.abyss_zone,    pdata.get("abyss", []), card_reuse)

		var power_data: Array = pdata.get("power_zones", [])
		for j in mini(power_data.size(), player.power_zones.size()):
			_apply_zone_cards(player.power_zones[j], power_data[j], card_reuse)

		var fl_data: Array = pdata.get("frontline_zones", [])
		for j in mini(fl_data.size(), player.frontline_zones.size()):
			_apply_zone_cards(player.frontline_zones[j], fl_data[j], card_reuse)

		var res_data: Array = pdata.get("reserve_zones", [])
		for j in mini(res_data.size(), player.reserve_zones.size()):
			_apply_zone_cards(player.reserve_zones[j], res_data[j], card_reuse)

	gm.restore_metamorphosis_auras()
	var uid_map := _build_card_uid_map(gm)
	_restore_card_uid_references(gm, uid_map)
	_restore_attack_restriction_sources(gm, uid_map)
	_restore_temporary_summon_cost_modifiers(data.get("temporary_summon_cost_modifiers", []), gm, uid_map)
	_restore_prepared_cards(data.get("prepared_hexes", []), gm.prepared_hexes, gm, uid_map)
	_restore_prepared_cards(data.get("prepared_charms", []), gm.prepared_charms, gm, uid_map)
	_restore_combat_destroy_events(data.get("combat_destroy_events_this_turn", []), gm, uid_map)
	for action_data in data.get("action_stack", []):
		if not (action_data is Dictionary):
			continue
		gm.action_stack.append(CardAction.from_dict(action_data, gm))
	gm.prune_stale_stack_actions()
	if card_pool != null:
		card_pool.clear()
		card_pool["zones"] = card_reuse["next"]

## The reuse records of one zone. Zones persist across snapshots on a client,
## so the zone object identifies which zone a record came from.
static func _reuse_slot(zones: Dictionary, zone: Zone) -> Dictionary:
	var key := zone.get_instance_id()
	if not zones.has(key):
		zones[key] = {}
	return zones[key]

## Marker for an unnamed face-down deck slot, which is not built from a dict.
const DECK_SLOT_BLANK := -1

## The previous snapshot's instance when [data] describes exactly the card it
## already holds, else null. A card with per-card state is always rebuilt: its
## embedded cards and subclass fields are cheaper to recreate than to prove
## unchanged. The record is taken, so a repeated key builds a second instance.
static func _take_reusable_card(previous: Dictionary, key, data) -> Card:
	if not previous.has(key):
		return null
	var record: Dictionary = previous[key]
	previous.erase(key)
	var card := record.get("card", null) as Card
	var previous_data = record.get("data")
	# Dictionary comparisons reject a non-Dictionary operand at runtime.
	if card == null or typeof(previous_data) != typeof(data) or previous_data != data:
		return null
	if data is Dictionary:
		if not (data as Dictionary).get("serialized_state", {}).is_empty():
			return null
		_refresh_reused_card(card, data as Dictionary)
	return card

## A fresh card starts with no links; the apply fills them in afterwards. A
## kept card already holds last snapshot's links, so drop them and re-arm the
## wire-driven parts before the linking passes run over it again.
static func _refresh_reused_card(card: Card, cdata: Dictionary) -> void:
	card.equipped_on = null
	card.sleeping_from = null
	card.equipment.clear()
	if card is PermanentHexCard:
		(card as PermanentHexCard).attached_target = null
		(card as PermanentHexCard)._pending_attach_target = null
	var equipped_uid: String = cdata.get("equipped_on_uid", "")
	if equipped_uid != "":
		card.set_meta("_equipped_on_uid", equipped_uid)
	var attached_target_uid: String = cdata.get("attached_target_uid", "")
	if attached_target_uid != "":
		card.set_meta("_attached_target_uid", attached_target_uid)
	card.active_buffs.clear()
	for bdata in cdata.get("active_buffs", []):
		card.active_buffs.append((bdata as Dictionary).duplicate())
	card.active_statuses.clear()
	for sdata in cdata.get("active_statuses", []):
		var status := (sdata as Dictionary).duplicate()
		if status.has("original_card_types"):
			status["original_card_types"] = CardSubtypes.without_culture_labels(status["original_card_types"])
		card.active_statuses.append(status)
	card._sync_status_flags()

static func _apply_deck(deck: Zone, cards_data: Array, deck_count: int, card_reuse: Dictionary = {}) -> void:
	var track_cards := not card_reuse.is_empty()
	var previous: Dictionary = _reuse_slot(card_reuse["previous"], deck) if track_cards else {}
	var kept: Dictionary = _reuse_slot(card_reuse["next"], deck) if track_cards else {}
	deck.cards.clear()
	deck.clear_deck_knowledge()
	deck.cards.resize(maxi(deck_count, cards_data.size()))
	for entry in cards_data.size():
		var card_data: Dictionary = cards_data[entry]
		var index := int(card_data.get("deck_index", entry))
		if index < 0 or index >= deck.cards.size():
			continue
		# A draw shifts every later deck card up one slot without changing its
		# dict, so named cards are tracked by uid; only unnamed slots by index.
		var reuse_key: Variant = str(card_data.get("uid", ""))
		if reuse_key == "":
			reuse_key = index
		var card := _take_reusable_card(previous, reuse_key, card_data)
		if card == null:
			card = _deserialize_card(card_data)
		if card != null:
			deck.cards[index] = card
			if track_cards:
				kept[reuse_key] = {"card": card, "data": card_data}
			var placement := int(card_data.get("deck_placement", Zone.DeckPlacement.UNKNOWN)) as Zone.DeckPlacement
			deck.set_deck_placement(card, placement)
			if bool(card_data.get("deck_identity_public", false)):
				deck.set_deck_identity_public(card, true)
	for index in deck.cards.size():
		var card := deck.cards[index]
		if card == null:
			card = _take_reusable_card(previous, index, DECK_SLOT_BLANK)
			if card == null:
				card = BaseCard.new()
				card.uid = ""
				card.is_face_down = true
			deck.cards[index] = card
			if track_cards:
				kept[index] = {"card": card, "data": DECK_SLOT_BLANK}
		card.current_zone = deck
		card.card_owner = deck.zone_owner
	_link_equipment_in_zone(deck)

static func _apply_zone_cards(zone: Zone, cards_data: Array, card_reuse: Dictionary = {}) -> void:
	var track_cards := not card_reuse.is_empty()
	var previous: Dictionary = _reuse_slot(card_reuse["previous"], zone) if track_cards else {}
	var kept: Dictionary = _reuse_slot(card_reuse["next"], zone) if track_cards else {}
	zone.cards.clear()
	for cdata in cards_data:
		var uid := str(cdata.get("uid", ""))
		var card: Card = null
		if uid != "":
			card = _take_reusable_card(previous, uid, cdata)
		if card == null:
			card = _deserialize_card(cdata)
		if card != null:
			card.card_owner = zone.zone_owner
			zone.add_card(card)
			if track_cards and uid != "":
				kept[uid] = {"card": card, "data": cdata}
	# Second pass: restore equipment → creature links using stored meta
	_link_equipment_in_zone(zone)

static func _link_equipment_in_zone(zone: Zone) -> void:
	var uid_map := {}
	for card in zone.cards:
		if "uid" in card and card.uid != "":
			uid_map[card.uid] = card
	for card in zone.cards:
		if card.card_type == Card.CardType.EQUIPMENT and card.has_meta("_equipped_on_uid"):
			var target_uid: String = card.get_meta("_equipped_on_uid")
			card.remove_meta("_equipped_on_uid")
			if uid_map.has(target_uid):
				var creature: Card = uid_map[target_uid]
				card.equipped_on = creature
				if card not in creature.equipment:
					creature.equipment.append(card)

static func _restore_card_uid_references(_gm: GameManager, uid_map: Dictionary) -> void:
	for card_value in uid_map.values():
		var card := card_value as Card
		if card == null:
			continue
		_restore_effect_uid_references(card.active_buffs, uid_map)
		_restore_effect_uid_references(card.active_statuses, uid_map)
		if card is PermanentHexCard and card.has_meta("_attached_target_uid"):
			var target_uid := str(card.get_meta("_attached_target_uid")).strip_edges()
			card.remove_meta("_attached_target_uid")
			if uid_map.has(target_uid):
				(card as PermanentHexCard).attached_target = uid_map[target_uid] as Card
		if card.card_type == Card.CardType.EQUIPMENT and card.has_meta("_equipped_on_uid"):
			var equipped_uid := str(card.get_meta("_equipped_on_uid")).strip_edges()
			card.remove_meta("_equipped_on_uid")
			if uid_map.has(equipped_uid):
				var creature := uid_map[equipped_uid] as Card
				card.equipped_on = creature
				if creature != null and card not in creature.equipment:
					creature.equipment.append(card)
		card._sync_status_flags()

static func _restore_attack_restriction_sources(gm: GameManager, uid_map: Dictionary) -> void:
	for player in gm.attack_restrictions:
		var restriction: Dictionary = gm.attack_restrictions[player]
		var source_uid := str(restriction.get("source_uid", "")).strip_edges()
		restriction.erase("source_uid")
		if source_uid != "" and uid_map.has(source_uid):
			restriction.source = uid_map[source_uid]

static func _serialize_temporary_summon_cost_modifiers(gm: GameManager) -> Array:
	var entries := []
	if gm == null:
		return entries
	for modifier in gm._temporary_summon_cost_modifiers:
		if not (modifier is Dictionary):
			continue
		var player := (modifier as Dictionary).get("player", null) as Player
		var player_index := gm.players.find(player)
		if player_index < 0:
			continue
		var source_card := (modifier as Dictionary).get("source", null) as Card
		var excluded_uids := []
		var excluded_cards: Array = (modifier as Dictionary).get("excluded_cards", [])
		for excluded in excluded_cards:
			var excluded_card := excluded as Card
			if excluded_card != null and excluded_card.uid != "":
				excluded_uids.append(excluded_card.uid)
		entries.append({
			"player_index": player_index,
			"amount": int((modifier as Dictionary).get("amount", 0)),
			"source_uid": source_card.uid if source_card != null else "",
			"excluded_uids": excluded_uids,
			"turn_number": int((modifier as Dictionary).get("turn_number", gm.turn_number)),
		})
	return entries

static func _restore_temporary_summon_cost_modifiers(entries: Array, gm: GameManager, uid_map: Dictionary) -> void:
	gm._temporary_summon_cost_modifiers.clear()
	for raw_entry in entries:
		if not (raw_entry is Dictionary):
			continue
		var entry := raw_entry as Dictionary
		var player_index := int(entry.get("player_index", -1))
		if player_index < 0 or player_index >= gm.players.size():
			continue
		var amount := int(entry.get("amount", 0))
		if amount == 0:
			continue
		var excluded_cards: Array[Card] = []
		for raw_uid in entry.get("excluded_uids", []):
			var excluded_uid := str(raw_uid).strip_edges()
			if excluded_uid != "" and uid_map.has(excluded_uid):
				var excluded_card := uid_map[excluded_uid] as Card
				if excluded_card != null:
					excluded_cards.append(excluded_card)
		var source: Card = null
		var source_uid := str(entry.get("source_uid", "")).strip_edges()
		if source_uid != "" and uid_map.has(source_uid):
			source = uid_map[source_uid] as Card
		gm._temporary_summon_cost_modifiers.append({
			"player": gm.players[player_index],
			"amount": amount,
			"source": source,
			"excluded_cards": excluded_cards,
			"turn_number": int(entry.get("turn_number", gm.turn_number)),
		})

static func _restore_effect_uid_references(entries: Array, uid_map: Dictionary) -> void:
	for entry in entries:
		if not (entry is Dictionary):
			continue
		var effect := entry as Dictionary
		for key in effect.keys():
			var key_name := str(key)
			if not key_name.ends_with("_uid"):
				continue
			var uid := str(effect.get(key, "")).strip_edges()
			if uid == "" or not uid_map.has(uid):
				continue
			var ref_key := key_name.substr(0, key_name.length() - 4)
			if not effect.has(ref_key) or effect.get(ref_key, null) == null:
				effect[ref_key] = uid_map[uid]

static func _build_card_uid_map(gm: GameManager) -> Dictionary:
	var uid_map := {}
	for player in gm.players:
		if player == null:
			continue
		for zone in _get_player_card_zones(player):
			if zone == null:
				continue
			for card in zone.cards:
				_collect_card_uid_map_entry(card, uid_map)
	return uid_map

static func _collect_card_uid_map_entry(card: Card, uid_map: Dictionary) -> void:
	if card == null:
		return
	if "uid" in card and card.uid != "":
		uid_map[card.uid] = card
	for nested_value in card.get_hover_stored_cards():
		var nested_card := nested_value as Card
		if nested_card == null:
			continue
		_collect_card_uid_map_entry(nested_card, uid_map)

## Break ownership cycles once a match state can no longer be used.
static func release_manager(gm: GameManager) -> void:
	gm.is_game_over = true
	for action in gm.action_stack + gm.resolving_stack_actions:
		action.resolve_callback = Callable()
	gm.action_stack.clear()
	gm.resolving_stack_actions.clear()
	gm._pending_doorway_continue = Callable()
	gm._queued_doorway_requests.clear()
	gm._pending_return_to_hand_continue = Callable()
	gm._pending_resurrection_choices.clear()
	gm.pending_resurrections.clear()
	gm._deferred_combat_resume = Callable()
	for player in gm.players:
		player.game_manager = null
		player.reserved_active_god = null
		player.current_deck.clear()
		player.card_collection.clear()
		for zone in _get_player_card_zones(player):
			for card in zone.cards:
				card.active_buffs.clear()
				card.active_statuses.clear()
				card.sleeping_from = null
				for equipment in card.equipment:
					equipment.equipped_on = null
				card.equipment.clear()
				card.current_zone = null
			zone.cards.clear()
			zone.clear_deck_knowledge()
			zone.zone_owner = null
	gm.players.clear()

static func _get_player_card_zones(player: Player) -> Array:
	var zones: Array = [
		player.hand_zone,
		player.deck_zone,
		player.god_zone,
		player.graveyard_zone,
		player.abyss_zone,
	]
	zones.append_array(player.power_zones)
	zones.append_array(player.frontline_zones)
	zones.append_array(player.reserve_zones)
	return zones

static func _get_cached_card_script(script_path: String):
	var normalized_path := script_path.strip_edges()
	if normalized_path.is_empty():
		return null
	if _card_script_cache.has(normalized_path):
		return _card_script_cache[normalized_path]
	if not ResourceLoader.exists(normalized_path):
		return null
	var loaded_script = ResourceLoader.load(normalized_path, "GDScript", ResourceLoader.CACHE_MODE_REUSE)
	if loaded_script != null:
		_card_script_cache[normalized_path] = loaded_script
	return loaded_script

static func _deserialize_card(cdata: Dictionary) -> Card:
	if cdata.get("hidden", false):
		var placeholder := BaseCard.new()
		placeholder.uid = cdata.get("uid", "")
		placeholder.card_name = "Hidden card"
		placeholder.card_type = int(cdata.get("card_type", placeholder.card_type)) as Card.CardType
		placeholder.is_face_down = cdata.get("is_face_down", true)
		placeholder.is_stealth = cdata.get("is_stealth", false)
		placeholder.is_prepared = cdata.get("is_prepared", false)
		placeholder.creature_mode = int(cdata.get("creature_mode", placeholder.creature_mode)) as Card.CreatureMode
		placeholder.is_god = cdata.get("is_god", false)
		placeholder.is_power = cdata.get("is_power", false)
		placeholder.is_muted = cdata.get("is_muted", false)
		placeholder.mute_turns_remaining = cdata.get("mute_turns_remaining", 0)
		placeholder.is_token = cdata.get("is_token", false)
		placeholder.culture = str(cdata.get("culture", ""))
		placeholder.mana_cost = cdata.get("mana_cost", 0)
		placeholder.sacrifice_cost = cdata.get("sacrifice_cost", 0)
		placeholder.discard_cost = cdata.get("discard_cost", 0)
		placeholder.banish_cost = cdata.get("banish_cost", 0)
		placeholder.shelve_cost = cdata.get("shelve_cost", 0)
		if cdata.has("combat_resilience"):
			placeholder.resilience = int(cdata["combat_resilience"])
			placeholder.set_meta("combat_resilience_inferable", true)
		return placeholder

	var script_path: String = cdata.get("script_path", "")
	var card: Card
	var script = _get_cached_card_script(script_path)
	if script != null:
		card = script.new()
	else:
		card = BaseCard.new()

	# Server-assigned uid overrides the auto-generated one from _init()
	if "uid" in card:
		card.uid = cdata.get("uid", "")

	card.card_name                 = cdata.get("card_name", card.card_name)
	card.card_type                 = int(cdata.get("card_type", card.card_type)) as Card.CardType
	card.level                     = cdata.get("level", card.level)
	card.strength                  = cdata.get("strength", card.strength)
	card.resilience                = cdata.get("resilience", card.resilience)
	card.speed                     = cdata.get("speed", card.speed)
	card.mana_cost                 = cdata.get("mana_cost", card.mana_cost)
	card.is_face_down              = cdata.get("is_face_down", false)
	card.is_stealth                = cdata.get("is_stealth", false)
	card.creature_mode             = int(cdata.get("creature_mode", card.creature_mode)) as Card.CreatureMode
	card.is_sleeping               = cdata.get("is_sleeping", false)
	card.is_prepared               = cdata.get("is_prepared", false)
	card.summoned_this_turn        = cdata.get("summoned_this_turn", false)
	card.summoned_after_first_attack_this_turn = cdata.get("summoned_after_first_attack_this_turn", false)
	card.creature_major_action_used   = cdata.get("creature_major_action_used", false)
	card.creature_minor_actions_used  = cdata.get("creature_minor_actions_used", 0)
	card.combats_this_game         = cdata.get("combats_this_game", 0)
	card.is_used                   = cdata.get("is_used", false)
	card.is_muted                  = cdata.get("is_muted", false)
	card.mute_turns_remaining      = cdata.get("mute_turns_remaining", 0)
	card.board_entry_order         = cdata.get("board_entry_order", -1)
	card.has_moved_this_turn        = cdata.get("has_moved_this_turn", false)
	card.has_attacked_this_turn     = cdata.get("has_attacked_this_turn", false)
	card.has_acted_this_turn        = cdata.get("has_acted_this_turn", false)
	card.creature_shift_used_this_turn = cdata.get("creature_shift_used_this_turn", false)
	if cdata.has("last_board_zone_type"):
		card.last_board_zone_type  = int(cdata["last_board_zone_type"])
		card.last_board_zone_index = int(cdata.get("last_board_zone_index", card.last_board_zone_index))
	card.is_god                    = cdata.get("is_god", false)
	card.is_power                  = cdata.get("is_power", false)
	if card is PowerCard:
		(card as PowerCard).is_publicly_revealed = cdata.get("is_publicly_revealed", false)
	card.is_legendary              = cdata.get("is_legendary", false)
	card.is_token                  = cdata.get("is_token", false)
	card.art_path                  = cdata.get("art_path", card.art_path)
	card.ability_text              = cdata.get("ability_text", card.ability_text)
	var saved_types = cdata.get("card_types", null)
	if saved_types is Array:
		if not cdata.has("culture") and card.culture.is_empty():
			card.culture = CardSubtypes.legacy_culture(saved_types, card.culture)
		card.card_types = CardSubtypes.without_culture_labels(saved_types)
	card.culture = cdata.get("culture", card.culture)
	card.field_subtypes = CardSubtypes.without_culture_labels(cdata.get("field_subtypes", []))

	# Store equipped_on_uid in meta for the second-pass linking step
	var equipped_uid: String = cdata.get("equipped_on_uid", "")
	if equipped_uid != "":
		card.set_meta("_equipped_on_uid", equipped_uid)
	var attached_target_uid: String = cdata.get("attached_target_uid", "")
	if attached_target_uid != "":
		card.set_meta("_attached_target_uid", attached_target_uid)

	card.active_buffs.clear()
	for bdata in cdata.get("active_buffs", []):
		card.active_buffs.append((bdata as Dictionary).duplicate())

	# Restore status effects (Card/Player refs will be absent on client; name+metadata is enough)
	card.active_statuses.clear()
	for sdata in cdata.get("active_statuses", []):
		var status := (sdata as Dictionary).duplicate()
		if status.has("original_card_types"):
			status["original_card_types"] = CardSubtypes.without_culture_labels(status["original_card_types"])
		card.active_statuses.append(status)
	card._sync_status_flags()
	card.apply_serialized_state(cdata.get("serialized_state", {}))
	if cdata.get("combat_resilience_inferable", false):
		card.set_meta("combat_resilience_inferable", true)

	return card

static func deserialize_embedded_card(cdata: Dictionary) -> Card:
	if cdata.is_empty():
		return null
	return _deserialize_card(cdata)

static func _restore_prepared_cards(entries: Array, target_map: Dictionary, gm: GameManager, uid_map: Dictionary) -> void:
	for entry in entries:
		if not (entry is Dictionary):
			continue
		var uid := str((entry as Dictionary).get("uid", "")).strip_edges()
		if uid.is_empty():
			continue
		var card := uid_map.get(uid, null) as Card
		if card == null:
			continue
		target_map[card] = int((entry as Dictionary).get("prepared_turn", gm.turn_number))

static func _restore_combat_destroy_events(entries: Array, gm: GameManager, uid_map: Dictionary) -> void:
	for entry in entries:
		if not (entry is Dictionary):
			continue
		var event_dict := entry as Dictionary
		var killer_uid := str(event_dict.get("killer_uid", "")).strip_edges()
		var victim_uid := str(event_dict.get("victim_uid", "")).strip_edges()
		var killer: Card = null
		if not killer_uid.is_empty():
			killer = uid_map.get(killer_uid, null) as Card
		var victim: Card = null
		if not victim_uid.is_empty():
			victim = uid_map.get(victim_uid, null) as Card
		var killer_owner_index := int(event_dict.get("killer_owner_index", -1))
		var victim_owner_index := int(event_dict.get("victim_owner_index", -1))
		var killer_owner := gm.players[killer_owner_index] if killer_owner_index >= 0 and killer_owner_index < gm.players.size() else null
		var victim_owner := gm.players[victim_owner_index] if victim_owner_index >= 0 and victim_owner_index < gm.players.size() else null
		gm.combat_destroy_events_this_turn.append({
			"killer": killer,
			"victim": victim,
			"killer_owner": killer_owner,
			"victim_owner": victim_owner,
		})
