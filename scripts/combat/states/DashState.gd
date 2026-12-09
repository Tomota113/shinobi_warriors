class_name DashState
extends FighterState
## Chakra Dash : 8 directions avec légère tête chercheuse (±30°) et coût de 10 chakra.

var _ticks_left: int = 0
var _dir: Vector2 = Vector2.RIGHT
var _from_levitate: bool = false


func enter(prev: StringName) -> void:
	_from_levitate = (prev == &"Levitate")
	fighter.spend_chakra(Fighter.DASH_COST)
	_ticks_left = Fighter.DASH_TICKS

	var fi: FighterInput = fighter.input
	var raw_dir: Vector2 = Vector2(float(fighter.facing), 0.0)
	if fi != null and fi.move.length() > 0.2:
		raw_dir = _quantize_8way(fi.move)

	_dir = _apply_homing(raw_dir)
	if absf(_dir.x) > 0.1:
		fighter.facing = 1 if _dir.x > 0.0 else -1
	fighter.velocity = _dir * Fighter.DASH_SPEED


func physics_update(_delta: float) -> StringName:
	var fi: FighterInput = fighter.input
	var form: FormData = fighter.current_form()
	if fi != null and fi.buffered(&"attack_melee"):
		fi.consume(&"attack_melee")
		if form != null and form.dash_attack != null:
			fighter.queue_move(form.dash_attack, -1)
			return &"Attack"

	fighter.velocity = _dir * Fighter.DASH_SPEED
	fighter.move_and_slide()
	_ticks_left -= 1

	if _ticks_left <= 0:
		fighter.velocity *= 0.45
		if fighter.is_on_floor():
			return &"Idle"
		if _from_levitate and fighter.can_levitate():
			return &"Levitate"
		return &"Air"
	return &""


func _quantize_8way(v: Vector2) -> Vector2:
	var angle: float = atan2(v.y, v.x)
	var snapped: float = round(angle / (PI * 0.25)) * (PI * 0.25)
	return Vector2(cos(snapped), sin(snapped)).normalized()


func _apply_homing(base_dir: Vector2) -> Vector2:
	if fighter.opponent == null or fighter.opponent.is_ko():
		return base_dir
	var to_opp: Vector2 = fighter.opponent.get_center_world() - fighter.get_center_world()
	if to_opp.length_squared() < 1.0:
		return base_dir
	var opp_dir: Vector2 = to_opp.normalized()
	var angle_diff: float = absf(base_dir.angle_to(opp_dir))
	if angle_diff <= deg_to_rad(Fighter.DASH_HOMING_HALF_ANGLE_DEG):
		return opp_dir
	return base_dir
