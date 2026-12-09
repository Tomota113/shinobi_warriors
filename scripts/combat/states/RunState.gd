class_name RunState
extends FighterState
## Déplacement au sol piloté par move.x (analogique).


func enter(_prev: StringName) -> void:
	fighter.recharge_air_jumps()
	fighter.update_facing_towards_opponent()


func physics_update(delta: float) -> StringName:
	fighter.recharge_air_jumps()
	fighter.update_facing_towards_opponent()

	var fi: FighterInput = fighter.input
	if fi == null:
		return &"Idle"

	if fi.is_pressed(&"guard_kawarimi"):
		return &"Guard"
	if fi.buffered(&"chakra_dash"):
		fi.consume(&"chakra_dash")
		if fighter.can_dash():
			return &"Dash"
	if fi.buffered(&"attack_melee"):
		fi.consume(&"attack_melee")
		if fighter.queue_combo_start():
			return &"Attack"
	if fi.buffered(&"jump"):
		fi.consume(&"jump")
		fighter.velocity.y = Fighter.JUMP_VELOCITY
		fighter.move_and_slide()
		return &"Air"

	if absf(fi.move.x) <= 0.1:
		return &"Idle"

	var form: FormData = fighter.current_form()
	var speed: float = form.speed if form != null else 230.0
	fighter.velocity.x = fi.move.x * speed
	fighter.apply_gravity(delta)
	fighter.move_and_slide()

	if not fighter.is_on_floor():
		return &"Air"
	return &""
