class_name LaunchedState
extends FighterState
## État de projection : impossible d'agir avant l'atterrissage + 10 ticks de relevé (ou fin hitstun en l'air).

var _grounded_wakeup_ticks: int = -1


func enter(_prev: StringName) -> void:
	_grounded_wakeup_ticks = -1


func physics_update(delta: float) -> StringName:
	var fi: FighterInput = fighter.input
	if fi != null and fi.buffered(&"guard_kawarimi") and fighter.can_kawarimi():
		fi.consume(&"guard_kawarimi")
		return &"Kawarimi"

	if _grounded_wakeup_ticks >= 0:
		fighter.velocity.x = move_toward(fighter.velocity.x, 0.0, Fighter.GROUND_FRICTION * delta)
		fighter.apply_gravity(delta)
		fighter.move_and_slide()
		_grounded_wakeup_ticks -= 1
		if _grounded_wakeup_ticks <= 0:
			return &"Idle"
		return &""

	fighter.velocity.x = move_toward(fighter.velocity.x, 0.0, Fighter.AIR_DRAG * delta)
	fighter.apply_gravity(delta)
	fighter.move_and_slide()

	if fighter.is_on_floor() and fighter.velocity.y >= 0.0:
		fighter.velocity.x *= 0.4
		_grounded_wakeup_ticks = Fighter.LAUNCHED_WAKEUP_TICKS
		return &""

	fighter.stun_ticks -= 1
	if fighter.stun_ticks <= 0:
		return fighter.air_return_state()
	return &""
