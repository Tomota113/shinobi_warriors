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
	var visual: StringName = data.visual if data != null else &""
	if visual == &"kunai":
		return  # dessiné dans _draw()
	if visual == &"clone":
		_setup_clone_visual()
		return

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


## Clone d'ombre : copie animée du lanceur (animation de dash), teintée et semi-transparente.
func _setup_clone_visual() -> void:
	var src: FighterVisual = owner_fighter.get_visual() if owner_fighter != null else null
	if src == null or src.body_sprite == null or src.body_sprite.sprite_frames == null:
		return
	var frames: SpriteFrames = src.body_sprite.sprite_frames
	var anim: StringName = &"dash_attack" if frames.has_animation(&"dash_attack") else &"dash"
	if not frames.has_animation(anim):
		return
	_sprite = AnimatedSprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.sprite_frames = frames
	_sprite.flip_h = velocity.x < 0.0
	_sprite.scale = src.body_sprite.scale
	# le projectile est au centre du corps : on recale le sprite pour poser ses pieds au sol
	_sprite.offset = src.body_sprite.offset + Vector2(0.0, Fighter.BODY_HEIGHT * 0.5 / maxf(0.01, _sprite.scale.y))
	_sprite.modulate = Color(data.color.r, data.color.g, data.color.b, 0.78)
	add_child(_sprite)
	_sprite.play(anim)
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
	if data != null and data.visual == &"clone" and get_parent() != null:
		var smoke: EffectBurst = EffectBurst.new()
		smoke.global_position = global_position
		get_parent().add_child(smoke)
		smoke.setup("res://assets/sprites/fx/kawarimi_log.png", 14, Color(1, 1, 1, 0.9), 16.0, 1.0)
		var am: Node = get_node_or_null("/root/AudioManager")
		if am != null:
			am.call("play_sfx", &"poof")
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
	if data != null and data.visual == &"kunai":
		_draw_kunai()
		return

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


## Kunai en pixel art : lame acier, poignée bandée, anneau, traînée de vitesse.
func _draw_kunai() -> void:
	var d: float = 1.0 if velocity.x >= 0.0 else -1.0
	for i: int in range(3):
		var y: float = -2.0 + float(i) * 2.0
		draw_line(Vector2(-d * (10.0 + float(i) * 3.0), y), Vector2(-d * 26.0, y), Color(1, 1, 1, 0.35 - 0.1 * float(i)), 1.0)
	var blade: PackedVector2Array = PackedVector2Array([
		Vector2(d * 9.0, 0.0), Vector2(d * 1.0, -3.0), Vector2(d * -1.0, 0.0), Vector2(d * 1.0, 3.0)
	])
	draw_colored_polygon(blade, Color(0.78, 0.84, 0.92))
	draw_line(Vector2(d * 9.0, 0.0), Vector2(d * 1.0, -3.0), Color(1, 1, 1), 1.0)
	draw_polyline(PackedVector2Array([blade[0], blade[1], blade[2], blade[3], blade[0]]), Color(0.1, 0.1, 0.16), 1.0)
	draw_rect(Rect2(Vector2(d * -1.0 - (6.0 if d > 0.0 else 0.0), -1.0), Vector2(6.0, 2.0)), Color(0.35, 0.18, 0.12))
	draw_arc(Vector2(d * -9.0, 0.0), 2.0, 0.0, TAU, 8, Color(0.6, 0.62, 0.68), 1.0)
