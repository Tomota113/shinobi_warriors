class_name BattleCamera
extends Camera2D
## Caméra dynamique de combat : cadrage sur le milieu, zoom lissé et tremblement d'impact.

const MIN_ZOOM: float = 1.0
const MAX_ZOOM: float = 1.75
const CINEMATIC_ZOOM: float = 2.2
const FOLLOW_SMOOTH: float = 8.0
const ZOOM_SMOOTH: float = 6.0

const ARENA_LEFT: int = 0
const ARENA_RIGHT: int = 1280
const ARENA_TOP: int = -640
const ARENA_BOTTOM: int = 360

var targets: Array[Fighter] = []
## Pendant une ultime : la caméra se colle sur ce combattant.
var cinematic_target: Fighter = null

var _punch: float = 0.0

var _shake_intensity: float = 0.0
var _shake_ticks: int = 0
var _shake_phase: float = 0.0


func _ready() -> void:
	process_physics_priority = 20
	enabled = true
	set_bounds(Rect2(float(ARENA_LEFT), float(ARENA_TOP), float(ARENA_RIGHT - ARENA_LEFT), float(ARENA_BOTTOM - ARENA_TOP)))


func set_bounds(bounds: Rect2) -> void:
	limit_left = int(floor(bounds.position.x))
	limit_top = int(floor(bounds.position.y))
	limit_right = int(ceil(bounds.position.x + bounds.size.x))
	limit_bottom = int(ceil(bounds.position.y + bounds.size.y))


func shake(intensity: float, ticks: int) -> void:
	if intensity <= 0.0 or ticks <= 0:
		return
	if ticks >= _shake_ticks or intensity >= _shake_intensity:
		_shake_intensity = intensity
		_shake_ticks = ticks


## Petit coup de zoom sur les gros impacts.
func punch(amount: float) -> void:
	_punch = maxf(_punch, amount)


func _physics_process(delta: float) -> void:
	var active_targets: Array[Fighter] = []
	for f: Fighter in targets:
		if f != null:
			active_targets.append(f)

	if not active_targets.is_empty():
		var sum_pos: Vector2 = Vector2.ZERO
		var min_x: float = active_targets[0].global_position.x
		var max_x: float = min_x
		var transforming_fighter: Fighter = null
		for f: Fighter in active_targets:
			var center: Vector2 = f.get_center_world()
			sum_pos += center
			min_x = minf(min_x, f.global_position.x)
			max_x = maxf(max_x, f.global_position.x)
			if f.current_state_name() == &"Transform":
				transforming_fighter = f

		var midpoint: Vector2 = sum_pos / float(active_targets.size())
		var distance_x: float = max_x - min_x
		var target_zoom_val: float = clampf(760.0 / maxf(distance_x + 260.0, 1.0), MIN_ZOOM, MAX_ZOOM)

		if transforming_fighter != null:
			midpoint = midpoint.lerp(transforming_fighter.get_center_world(), 0.65)
			target_zoom_val = clampf(target_zoom_val + 0.16, MIN_ZOOM, MAX_ZOOM)
			shake(3.0, 2)

		if cinematic_target != null and is_instance_valid(cinematic_target):
			midpoint = cinematic_target.get_center_world()
			target_zoom_val = CINEMATIC_ZOOM

		_punch = maxf(0.0, _punch - 2.0 * delta)
		target_zoom_val += _punch
		global_position = global_position.lerp(midpoint, clampf(FOLLOW_SMOOTH * delta, 0.0, 1.0))
		var smoothed_zoom: float = lerpf(zoom.x, target_zoom_val, clampf(ZOOM_SMOOTH * delta, 0.0, 1.0))
		zoom = Vector2(smoothed_zoom, smoothed_zoom)

	if _shake_ticks > 0:
		_shake_ticks -= 1
		_shake_phase += 1.7
		offset = Vector2(
			cos(_shake_phase * 2.3) * _shake_intensity,
			sin(_shake_phase * 3.1) * _shake_intensity
		)
	else:
		offset = Vector2.ZERO
		_shake_intensity = 0.0
