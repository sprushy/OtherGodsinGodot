extends RefCounted

static func has_visible_stealth_creature(control: Control) -> bool:
	var zone := control.get("zone") as Zone
	if zone == null or zone.cards.is_empty():
		return false
	var card := zone.cards[0] as Card
	return card != null and card.is_stealth and card.card_type == Card.CardType.CREATURE

static func get_variant_seed(control: Control) -> int:
	var seed_parts: Array[String] = []
	var zone := control.get("zone") as Zone
	if zone != null:
		seed_parts.append(str(zone.zone_type))
		seed_parts.append(str(zone.zone_index))
		if not zone.cards.is_empty():
			var card := zone.cards[0] as Card
			if card != null:
				if "uid" in card and str(card.uid).strip_edges() != "":
					seed_parts.append(str(card.uid))
				else:
					seed_parts.append(card.card_name)
					seed_parts.append(card.art_path)
	if seed_parts.is_empty():
		seed_parts.append(str(control.get_instance_id()))
	return posmod("|".join(seed_parts).hash(), 1000000)
