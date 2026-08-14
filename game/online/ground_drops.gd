class_name GroundDrops
extends RefCounted

const PICKUP_DISTANCE := 96.0
const RESERVATION_TICKS := 100

var _drops := {}

func spawn(definition: Dictionary) -> Dictionary:
	var drop_id := str(definition.get("drop_id", ""))
	var position = definition.get("position", Vector2.ZERO)
	if drop_id.is_empty() or not (position is Vector2) or _drops.has(drop_id):
		return _rejected("ground_drop_invalid")
	var drop := definition.duplicate(true)
	drop.position = position
	drop.reserved_by_character_id = ""
	drop.reservation_expires_at_tick = 0
	_drops[drop_id] = drop
	return {"accepted": true, "drop": _public_drop(drop)}

func reserve_nearest(character_id: String, position: Vector2, current_tick: int) -> Dictionary:
	expire_reservations(current_tick)
	var nearest := {}
	var nearest_distance := INF
	for drop in _drops.values():
		if not _eligible(drop, character_id) or not str(drop.get("reserved_by_character_id", "")).is_empty():
			continue
		var distance: float = position.distance_to(drop.position)
		if distance <= PICKUP_DISTANCE and distance < nearest_distance:
			nearest = drop
			nearest_distance = distance
	if nearest.is_empty():
		return _rejected("ground_drop_unavailable")
	nearest.reserved_by_character_id = character_id
	nearest.reservation_expires_at_tick = current_tick + RESERVATION_TICKS
	return {"accepted": true, "drop": _public_drop(nearest)}

func confirm_collected(character_id: String, drop_id: String) -> Dictionary:
	if not _drops.has(drop_id):
		return _rejected("ground_drop_unavailable")
	var drop: Dictionary = _drops[drop_id]
	if str(drop.get("reserved_by_character_id", "")) != character_id:
		return _rejected("ground_drop_not_reserved")
	_drops.erase(drop_id)
	return {"accepted": true, "drop": _public_drop(drop)}

func release(character_id: String, drop_id: String) -> void:
	if _drops.has(drop_id) and str(_drops[drop_id].get("reserved_by_character_id", "")) == character_id:
		_drops[drop_id].reserved_by_character_id = ""
		_drops[drop_id].reservation_expires_at_tick = 0

func renew_reservation(character_id: String, drop_id: String, current_tick: int) -> bool:
	if not _drops.has(drop_id) or str(_drops[drop_id].get("reserved_by_character_id", "")) != character_id:
		return false
	_drops[drop_id].reservation_expires_at_tick = current_tick + RESERVATION_TICKS
	return true

func expire_reservations(current_tick: int) -> void:
	for drop in _drops.values():
		if not str(drop.get("reserved_by_character_id", "")).is_empty() and current_tick >= int(drop.get("reservation_expires_at_tick", 0)):
			drop.reserved_by_character_id = ""
			drop.reservation_expires_at_tick = 0

func visible_to(character_id: String, included_labels: Array, current_tick: int) -> Array:
	expire_reservations(current_tick)
	var visible: Array = []
	for drop in _drops.values():
		if _eligible(drop, character_id) and (included_labels.is_empty() or included_labels.has(str(drop.get("kind", "")))):
			visible.append(_public_drop(drop))
	visible.sort_custom(func(left, right): return str(left.drop_id) < str(right.drop_id))
	return visible

func has_uncollected_item(character_id: String, item_id: String) -> bool:
	for drop in _drops.values():
		if _eligible(drop, character_id) and drop.get("kind") == "equipment" and drop.get("item_id") == item_id:
			return true
	return false

func _eligible(drop: Dictionary, character_id: String) -> bool:
	var eligible_character_ids: Array = drop.get("eligible_character_ids", [])
	return eligible_character_ids.is_empty() or eligible_character_ids.has(character_id)

func _public_drop(drop: Dictionary) -> Dictionary:
	var result := drop.duplicate(true)
	result.position = [drop.position.x, drop.position.y]
	return result

func _rejected(reason: String) -> Dictionary:
	return {"accepted": false, "reason": reason}
