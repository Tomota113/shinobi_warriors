class_name AirState
extends FighterState
## État aérien : sauts supplémentaires selon air_jumps, piqué rapide et attaque aérienne.


func physics_update(delta: float) -> StringName:
	var fi: FighterInput = fighter.input
	var form: FormData = fighter.current_form()
	var speed: float = form.speed if form != null else 230.0

	if fi != null:
		if fi.buffered(&"awaken_ultimate"):
			fi.consume(&"awaken_ultimate")
			var next_awaken: StringName = fighter.try_awaken_or_ultimate()
			if next_awaken != &"":
				return next_awaken
		if fi.buffered(&"jutsu_sp1"):
			fi.consume(&"jutsu_sp1")
			if form != null and fighter.try_start_move(form.sp1, -1):
				return &"Attack"
		if fi.buffered(&"jutsu_sp2"):
			fi.consume(&"jutsu_sp2")
			if form != null and fighter.try_start_move(form.sp2, -1):
				return &"Attack"
		if fi.buffered(&"chakra_dash"):
			fi.consume(&"chakra_dash")
			if fighter.can_dash():
				return &"Dash"
		if fi.buffered(&"attack_projectile"):
			fi.consume(&"attack_projectile")
			if form != null and fighter.try_start_move(form.projectile, -1):
				return &"Attack"
		if fi.buffered(&"attack_melee"):
			fi.consume(&"attack_melee")
			if form != null and form.air_attack != null:
				fighter.queue_move(form.air_attack, -1)
				return &"Attack"
		if fi.buffered(&"jump"):
			fi.consume(&"jump")
			if fighter.can_levitate():
				fighter.velocity.y = 0.0
				return &"Levitate"
			if fighter.air_jumps_left > 0:
				fighter.air_jumps_left -= 1
				fighter.velocity.y = Fighter.AIR_JUMP_VELOCITY

		if absf(fi.move.x) > 0.1:
			fighter.velocity.x = move_toward(fighter.velocity.x, fi.move.x * speed, Fighter.AIR_ACCEL * delta)
		else:
			fighter.velocity.x = move_toward(fighter.velocity.x, 0.0, Fighter.AIR_DRAG * delta)

		if fi.is_pressed(&"fast_drop"):
			fighter.apply_gravity(delta, 2.8, Fighter.FAST_DROP_SPEED)
		else:
			fighter.apply_gravity(delta)
	else:
		fighter.velocity.x = move_toward(fighter.velocity.x, 0.0, Fighter.AIR_DRAG * delta)
		fighter.apply_gravity(delta)

	fighter.move_and_slide()

	if fighter.is_on_floor():
		fighter.recharge_air_jumps()
		if fi != null and absf(fi.move.x) > 0.1:
			return &"Run"
		return &"Idle"
	return &""
