class_name ChargeState
extends FighterState
## Charge de chakra : immobile et vulnérable, +36 chakra/s au sol ou en lévitation (stade 3).

var _accum: float = 0.0
var _levitating: bool = false


func enter(prev: StringName) -> void:
	_accum = 0.0
	_levitating = (prev == &"Levitate") or (not fighter.is_on_floor() and fighter.can_levitate())
	fighter.velocity = Vector2.ZERO


func physics_update(delta: float) -> StringName:
	var fi: FighterInput = fighter.input
	if fi == null or not fi.is_pressed(&"chakra_charge"):
		if fighter.is_on_floor():
			return &"Idle"
		if _levitating or fighter.can_levitate():
			return &"Levitate"
		return &"Air"

	if not fighter.is_chakra_full():
		_accum += Fighter.CHAKRA_CHARGE_PER_SEC * delta
		var whole: int = int(floor(_accum + 0.000001))
		if whole > 0:
			fighter.add_chakra(whole)
			_accum = maxf(0.0, _accum - float(whole))
		if fighter.is_chakra_full():
			_accum = 0.0

	if _levitating:
		fighter.velocity = Vector2.ZERO
		fighter.move_and_slide()
	else:
		fighter.velocity.x = 0.0
		fighter.apply_gravity(delta)
		fighter.move_and_slide()
		if not fighter.is_on_floor():
			return &"Air"

	return &""
