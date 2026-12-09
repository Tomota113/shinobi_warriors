class_name LevitateState
extends FighterState
## Lévitation libre 2D (stade 3 uniquement).
## Entrée : depuis Air, tout appui sur jump lorsque can_levitate est vrai passe en Levitate.


func physics_update(delta: float) -> StringName:
	if not fighter.can_levitate():
		return &"Air"

	fighter.update_facing_towards_opponent()
	var fi: FighterInput = fighter.input
	var form: FormData = fighter.current_form()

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
		if fi.is_pressed(&"guard_kawarimi"):
			return &"Guard"
		if fi.is_pressed(&"chakra_charge"):
			return &"Charge"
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
		if fi.is_pressed(&"fast_drop") or fi.buffered(&"fast_drop"):
			fi.consume(&"fast_drop")
			fighter.velocity.y = maxf(fighter.velocity.y, 260.0)
			return &"Air"

		var lev_speed: float = form.levitate_speed if form != null else 260.0
		if fi.move.length() > 0.1:
			fighter.velocity = fighter.velocity.move_toward(fi.move * lev_speed, Fighter.LEVITATE_ACCEL * delta)
		else:
			fighter.velocity = fighter.velocity.move_toward(Vector2.ZERO, Fighter.LEVITATE_DECEL * delta)
	else:
		fighter.velocity = fighter.velocity.move_toward(Vector2.ZERO, Fighter.LEVITATE_DECEL * delta)

	fighter.move_and_slide()

	if fighter.is_on_floor() and fighter.velocity.y >= 0.0:
		fighter.recharge_air_jumps()
		return &"Idle"
	return &""
