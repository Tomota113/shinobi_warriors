class_name Projectile
extends Node2D
## Projectile de combat : déplacement déterministe, sprite FX (ou traînée de repli) et hitbox carrée.

const BOUNDS_LEFT: float = -120.0
const BOUNDS_RIGHT: float = 1400.0
const BOUNDS_TOP: float = -700.0
const BOUNDS_BOTTOM: float = 320.0
const MAX_TRAIL_POINTS: int = 6
const FX_RAFALE_ORB_PATH: String = "res://assets/sprites/fx/rafale_orb.png"
const FX_MAJOR_WAVE_PATH: String = "res://assets/sprites/fx/major_wave.png"

var data: ProjectileData
var owner_fighter: Fighter
var team: int = 0
var facing: int = 1
var velocity: Vector2 = Vector2.ZERO
var ticks_left: int = 0
var is_destroyed: bool = false
var hit_target_ids: Array[int] = []
var _trail: Array[Vector2] = []
var _sprite: AnimatedSprite2D
var _has_sprite: bool = false


func setup(p_data: ProjectileData, p_owner: Fighter, p_team: int, p_facing: int, p_velocity: Vector2) -> void:
	data = p_data
	owner_fighter = p_owner
	team = p_team
	facing = p_facing
	velocity = p_velocity
	ticks_left = p_data.lifetime_ticks if p_data != null else 90
	is_destroyed = false
	hit_target_ids.clear()
	_trail.clear()
	_setup_visual()


func _setup_visual() -> void:
	if _sprite != null and is_instance_valid(_sprite):
		_sprite.queue_free()
		_sprite = null
	_has_sprite = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var fx_path: String = FX_MAJOR_WAVE_PATH if is_major() else FX_RAFALE_ORB_PATH
	var atlas: Dictionary = SpriteAtlasLoader.load_atlas(fx_path)
	if not bool(atlas.get("valid", false)):
		return

	var frames: SpriteFrames = atlas["frames"] as SpriteFrames
	if frames == null or not frames.has_animation(&"play"):
		return

	var frame_size: Vector2i = atlas["frame_size"] as Vector2i
	var anchor: Vector2i = atlas["anchor"] as Vector2i
	var r: float = data.radius if data != null else 6.0
	var base_px: float = 34.0 if is_major() else 19.0
	var sc: float = maxf(0.55, (r * 2.0) / base_px)

	_sprite = AnimatedSprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.sprite_frames = frames
	_sprite.modulate = data.color if data != null else Color(0.4, 0.85, 1.0, 1.0)
	_sprite.scale = Vector2(sc, sc)
	_sprite.rotation = velocity.angle() if velocity.length_squared() > 0.01 else (0.0 if facing >= 0 else PI)
	_sprite.offset = Vector2(
		float(frame_size.x) * 0.5 - float(anchor.x),
		float(frame_size.y) * 0.5 - float(anchor.y)
	)
	add_child(_sprite)
	_sprite.play(&"play")
	_has_sprite = true


func get_hitbox_world() -> Rect2:
	var r: float = data.radius if data != null else 6.0
	return Rect2(global_position - Vector2(r, r), Vector2(r * 2.0, r * 2.0))


func is_major() -> bool:
	return data != null and data.is_major


func is_piercing() -> bool:
	return data != null and data.pierce


func get_hit_direction() -> int:
	if absf(velocity.x) > 0.01:
		return 1 if velocity.x > 0.0 else -1
	return facing


func destroy() -> void:
	if is_destroyed:
		return
	is_destroyed = true
	queue_free()


func _physics_process(delta: float) -> void:
	if is_destroyed:
		return

	_trail.append(global_position)
	if _trail.size() > MAX_TRAIL_POINTS:
		_trail.remove_at(0)

	global_position += velocity * delta
	ticks_left -= 1

	if (
		ticks_left <= 0
		or global_position.x < BOUNDS_LEFT
		or global_position.x > BOUNDS_RIGHT
		or global_position.y < BOUNDS_TOP
		or global_position.y > BOUNDS_BOTTOM
	):
		destroy()
		return

	if not _has_sprite:
		queue_redraw()


func _draw() -> void:
	if is_destroyed or _has_sprite:
		return

	var r: float = data.radius if data != null else 6.0
	var base_color: Color = data.color if data != null else Color(0.4, 0.85, 1.0, 1.0)

	var trail_count: int = _trail.size()
	for i: int in range(trail_count):
		var t: float = float(i + 1) / float(trail_count + 1)
		var local_pt: Vector2 = _trail[i] - global_position
		var trail_color: Color = Color(base_color.r, base_color.g, base_color.b, 0.45 * t)
		draw_circle(local_pt, r * (0.35 + 0.5 * t), trail_color)

	if is_major():
		var halo_color: Color = Color(base_color.r, base_color.g, base_color.b, 0.3)
		draw_circle(Vector2.ZERO, r * 1.45, halo_color)

	draw_circle(Vector2.ZERO, r, base_color)
	draw_circle(Vector2.ZERO, r * 0.45, Color(1.0, 1.0, 1.0, 0.9))
