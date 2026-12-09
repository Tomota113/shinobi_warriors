class_name TransformState
extends FighterState
## Transformation entre stades : 40 ticks invincibles avec onde de choc à 0 dégât.

var _ticks: int = 0
var _shockwave_done: bool = false


func enter(_prev: StringName) -> void:
	_ticks = 0
	_shockwave_done = false
	fighter.velocity = Vector2.ZERO
	fighter.active_move = null


func physics_update(_delta: float) -> StringName:
	fighter.velocity = Vector2.ZERO
	_ticks += 1

	if not _shockwave_done and _ticks >= Fighter.TRANSFORM_SHOCKWAVE_TICK:
		_shockwave_done = true
		_trigger_shockwave()

	if _ticks >= Fighter.TRANSFORM_TICKS:
		fighter.apply_transformation_advance()
		if fighter.is_on_floor() or fighter.test_move(fighter.global_transform, Vector2(0.0, 2.0)):
			return &"Idle"
		return fighter.air_return_state()

	return &""


func _trigger_shockwave() -> void:
	fighter.transform_shockwave_triggered.emit()
	var opp: Fighter = fighter.opponent
	if opp == null or opp.is_ko() or opp.is_invincible():
		return
	var dist: float = opp.get_center_world().distance_to(fighter.get_center_world())
	if dist <= Fighter.TRANSFORM_SHOCKWAVE_RADIUS:
		var dir: float = 1.0 if opp.global_position.x >= fighter.global_position.x else -1.0
		opp.velocity.x = dir * Fighter.TRANSFORM_SHOCKWAVE_KNOCKBACK
