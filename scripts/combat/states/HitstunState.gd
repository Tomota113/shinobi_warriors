class_name HitstunState
extends FighterState
## État d'étourdissement après avoir encaissé un coup non bloqué.


func physics_update(delta: float) -> StringName:
	var fi: FighterInput = fighter.input
	if fi != null and fi.buffered(&"guard_kawarimi") and fighter.can_kawarimi():
		fi.consume(&"guard_kawarimi")
		return &"Kawarimi"

	if fighter.is_on_floor():
		fighter.velocity.x = move_toward(fighter.velocity.x, 0.0, Fighter.GROUND_FRICTION * delta)
	else:
		fighter.velocity.x = move_toward(fighter.velocity.x, 0.0, Fighter.AIR_DRAG * delta)
	fighter.apply_gravity(delta)
	fighter.move_and_slide()

	fighter.stun_ticks -= 1
	if fighter.stun_ticks <= 0:
		return &"Idle" if fighter.is_on_floor() else fighter.air_return_state()
	return &""
